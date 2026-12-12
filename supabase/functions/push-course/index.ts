import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
import {
  CORS_HEADERS,
  UUID_REGEX,
  findOwnedIntegrationRow,
  parseStrictFitBase64,
  resolveRequestUser,
} from "../_shared/security.ts";
import {
  CourseRouteMeta,
  buildGarminCoursePayload,
  buildWahooRouteParams,
} from "../_shared/courseFormat.ts";

type HeadUnitProvider = 'wahoo' | 'hammerhead' | 'garmin';

const PROVIDER_REFRESH_CONFIG: Record<
  HeadUnitProvider,
  {
    tokenUrl: string;
    tokenAuthMode: 'basic' | 'body' | 'body_with_public_fallback';
    clientIdEnv: string;
    clientSecretEnv: string;
  }
> = {
  wahoo: {
    tokenUrl: 'https://api.wahooligan.com/oauth/token',
    tokenAuthMode: 'body_with_public_fallback',
    clientIdEnv: 'WAHOO_CLIENT_ID',
    clientSecretEnv: 'WAHOO_CLIENT_SECRET',
  },
  hammerhead: {
    tokenUrl: 'https://api.hammerhead.io/v1/auth/oauth/token',
    tokenAuthMode: 'body',
    clientIdEnv: 'HAMMERHEAD_CLIENT_ID',
    clientSecretEnv: 'HAMMERHEAD_CLIENT_SECRET',
  },
  garmin: {
    tokenUrl: 'https://diauth.garmin.com/di-oauth2-service/oauth/token',
    tokenAuthMode: 'basic',
    clientIdEnv: 'GARMIN_CLIENT_ID',
    clientSecretEnv: 'GARMIN_CLIENT_SECRET',
  },
};

function isProvider(raw: unknown): raw is HeadUnitProvider {
  return raw === 'wahoo' || raw === 'hammerhead' || raw === 'garmin';
}

function jsonResponse(body: Record<string, unknown>, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...CORS_HEADERS, 'Content-Type': 'application/json' },
  });
}

function sanitizeFileName(raw: string): string {
  const cleaned = raw
    .replace(/[\r\n\t\\/]+/g, '-')
    .replace(/[^a-zA-Z0-9._-]+/g, '-')
    .replace(/^-+|-+$/g, '')
    .slice(0, 115);
  if (!cleaned) return 'cadence-route.fit';
  return cleaned.toLowerCase().endsWith('.fit') ? cleaned : `${cleaned}.fit`;
}

async function refreshHeadUnitAccessToken(
  // deno-lint-ignore no-explicit-any
  admin: any,
  row: { id: number; refresh_token?: string | null },
  provider: HeadUnitProvider
): Promise<{ accessToken?: string; reason?: string }> {
  const refreshToken = String(row.refresh_token || '').trim();
  if (!refreshToken) {
    return { reason: `${provider}_token_refresh_failed` };
  }

  const cfg = PROVIDER_REFRESH_CONFIG[provider];
  const clientId = Deno.env.get(cfg.clientIdEnv) || '';
  const clientSecret = Deno.env.get(cfg.clientSecretEnv) || '';
  if (!clientId || !clientSecret) {
    return { reason: `missing_${provider}_secrets` };
  }

  try {
    let res: Response;
    if (cfg.tokenAuthMode === 'basic') {
      const bodyParams = new URLSearchParams({
        grant_type: 'refresh_token',
        refresh_token: refreshToken,
      });
      res = await fetch(cfg.tokenUrl, {
        method: 'POST',
        headers: {
          Authorization: `Basic ${btoa(`${clientId}:${clientSecret}`)}`,
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        signal: AbortSignal.timeout(10000),
        body: bodyParams.toString(),
      });
    } else {
      const bodyParams = new URLSearchParams({
        client_id: clientId,
        client_secret: clientSecret,
        grant_type: 'refresh_token',
        refresh_token: refreshToken,
      });
      res = await fetch(cfg.tokenUrl, {
        method: 'POST',
        headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
        signal: AbortSignal.timeout(10000),
        body: bodyParams.toString(),
      });

      if (
        !res.ok &&
        (res.status === 400 || res.status === 401) &&
        cfg.tokenAuthMode === 'body_with_public_fallback'
      ) {
        const publicParams = new URLSearchParams({
          client_id: clientId,
          grant_type: 'refresh_token',
          refresh_token: refreshToken,
        });
        res = await fetch(cfg.tokenUrl, {
          method: 'POST',
          headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
          signal: AbortSignal.timeout(10000),
          body: publicParams.toString(),
        });
      }
    }

    if (!res.ok) {
      const errSnippet = (await res.text().catch(() => '')).slice(0, 200);
      console.error(`[push-course] ${provider} refresh failed: HTTP ${res.status} ${errSnippet}`);
      return { reason: `${provider}_token_refresh_failed` };
    }

    const refreshed = await res.json();
    const nextAccessToken = String(refreshed?.access_token || '');
    if (!nextAccessToken) {
      return { reason: `${provider}_token_refresh_failed` };
    }

    const nextRefreshToken = String(refreshed?.refresh_token || refreshToken);
    const expiresInSec = Number(refreshed?.expires_in || 7200);
    await admin
      .from('user_integrations')
      .update({
        access_token: nextAccessToken,
        refresh_token: nextRefreshToken,
        expires_at: new Date(Date.now() + expiresInSec * 1000).toISOString(),
        updated_at: new Date().toISOString(),
      })
      .eq('id', row.id);

    return { accessToken: nextAccessToken };
  } catch (err) {
    console.error(`[push-course] ${provider} refresh exception:`, err);
    return { reason: `${provider}_token_refresh_failed` };
  }
}

async function uploadCourseToProvider(params: {
  provider: HeadUnitProvider;
  accessToken: string;
  fitBytes: Uint8Array;
  fitBase64: string;
  fileName: string;
  courseName: string;
  routeMeta?: CourseRouteMeta;
  garminCourse?: Record<string, unknown> | null;
}): Promise<{ ok: true; res: Response } | { ok: false; reason: string }> {
  const { provider, accessToken, fitBytes, fitBase64, fileName, courseName, routeMeta, garminCourse } =
    params;

  if (provider === 'wahoo') {
    const built = buildWahooRouteParams({
      courseName,
      fileName,
      fitBase64,
      fitBytes,
      routeMeta,
    });
    if (!built.ok) {
      return { ok: false, reason: built.reason };
    }
    const res = await fetch('https://api.wahooligan.com/v1/routes', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${accessToken}`,
        'Content-Type': 'application/x-www-form-urlencoded',
      },
      signal: AbortSignal.timeout(15000),
      body: built.body.toString(),
    });
    return { ok: true, res };
  }

  if (provider === 'hammerhead') {
    const form = new FormData();
    form.append(
      'file',
      new Blob([fitBytes], { type: 'application/octet-stream' }),
      fileName
    );
    const res = await fetch('https://api.hammerhead.io/v1/routes', {
      method: 'POST',
      headers: { Authorization: `Bearer ${accessToken}` },
      signal: AbortSignal.timeout(15000),
      body: form,
    });
    return { ok: true, res };
  }

  // Garmin Courses API 2.0 (JSON payload)
  const built = buildGarminCoursePayload({
    courseName,
    fitBytes,
    routeMeta,
    clientCourse: garminCourse,
  });
  if (!built.ok) {
    return { ok: false, reason: built.reason };
  }
  const res = await fetch('https://apis.garmin.com/training-api/courses/v1/course', {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${accessToken}`,
      'Content-Type': 'application/json',
    },
    signal: AbortSignal.timeout(15000),
    body: JSON.stringify(built.payload),
  });
  return { ok: true, res };
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { status: 200, headers: CORS_HEADERS });
  }

  if (req.method !== 'POST') {
    return jsonResponse({ ok: false, reason: 'Method not allowed; use POST.' }, 405);
  }

  let body: {
    provider?: string;
    connectionKey?: string;
    fileName?: string;
    courseName?: string;
    contentBase64?: string;
    routeMeta?: CourseRouteMeta;
    garminCourse?: Record<string, unknown>;
  };
  try {
    body = await req.json();
  } catch {
    return jsonResponse({ ok: false, reason: 'Invalid JSON body.' }, 400);
  }

  const provider = body?.provider;
  const connectionKey = typeof body?.connectionKey === 'string' ? body.connectionKey.trim() : '';
  const fileName = sanitizeFileName(String(body?.fileName || 'cadence-route.fit'));
  const courseName = String(body?.courseName || 'Cadence Route').trim().slice(0, 80) || 'Cadence Route';

  if (!isProvider(provider)) {
    return jsonResponse({ ok: false, reason: 'Unsupported head-unit provider.' }, 400);
  }

  const parsedPayload = parseStrictFitBase64(body?.contentBase64);
  if (!parsedPayload.ok) {
    return jsonResponse({ ok: false, reason: parsedPayload.reason }, 400);
  }
  const fitBytes = parsedPayload.bytes;
  const fitBase64 = String(body?.contentBase64 || '').replace(/\s+/g, '');

  const supabaseUrl = Deno.env.get('SUPABASE_URL') || '';
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') || '';
  if (!supabaseUrl || !serviceRoleKey) {
    return jsonResponse({ ok: false, reason: 'Missing Supabase server config.' }, 500);
  }

  const admin = createClient(supabaseUrl, serviceRoleKey);
  const auth = await resolveRequestUser(req, admin);
  if (auth.invalidToken) {
    return jsonResponse({ ok: false, reason: 'invalid_auth_token' }, 401);
  }

  if (!auth.userId && !UUID_REGEX.test(connectionKey)) {
    return jsonResponse({ ok: false, reason: 'not_connected' });
  }

  const rows = await findOwnedIntegrationRow(
    admin,
    { userId: auth.userId, connectionKey },
    provider,
    'id, access_token, refresh_token, expires_at'
  );
  const row = rows[0];

  if (!row?.access_token) {
    return jsonResponse({ ok: false, reason: 'not_connected' });
  }

  let accessToken = String(row.access_token);
  let didRefresh = false;
  const expiresAtMs = new Date(row.expires_at).getTime();

  // Refresh 10 minutes before expiry (per Garmin OAuth2 PKCE spec §2 recommendation: >= 600s)
  if (!Number.isFinite(expiresAtMs) || expiresAtMs <= Date.now() + 600_000) {
    const refreshed = await refreshHeadUnitAccessToken(admin, row, provider);
    if (!refreshed.accessToken) {
      return jsonResponse({ ok: false, reason: refreshed.reason || `${provider}_token_refresh_failed` });
    }
    accessToken = refreshed.accessToken;
    didRefresh = true;
  }

  try {
    let attempt = await uploadCourseToProvider({
      provider,
      accessToken,
      fitBytes,
      fitBase64,
      fileName,
      courseName,
      routeMeta: body?.routeMeta,
      garminCourse: body?.garminCourse ?? null,
    });

    if (!attempt.ok) {
      return jsonResponse({ ok: false, reason: attempt.reason }, 400);
    }

    let res = attempt.res;
    if (res.status === 401 && !didRefresh) {
      const refreshed = await refreshHeadUnitAccessToken(admin, row, provider);
      if (refreshed.accessToken) {
        accessToken = refreshed.accessToken;
        attempt = await uploadCourseToProvider({
          provider,
          accessToken,
          fitBytes,
          fitBase64,
          fileName,
          courseName,
          routeMeta: body?.routeMeta,
          garminCourse: body?.garminCourse ?? null,
        });
        if (!attempt.ok) {
          return jsonResponse({ ok: false, reason: attempt.reason }, 400);
        }
        res = attempt.res;
      }
    }

    if (!res.ok) {
      const errSnippet = (await res.text().catch(() => '')).slice(0, 300);
      console.error(`[push-course] ${provider} upload failed: HTTP ${res.status} ${errSnippet}`);
      if (provider === 'garmin' && res.status === 412) {
        return jsonResponse({ ok: false, reason: 'garmin_permission_denied' });
      }
      if (res.status === 429) {
        return jsonResponse({ ok: false, reason: `${provider}_rate_limited` });
      }
      return jsonResponse({ ok: false, reason: `${provider}_upload_failed_${res.status}` });
    }

    const json = await res.json().catch(() => ({}));
    const externalId =
      provider === 'garmin' ? String(json?.courseId ?? '') : String(json?.id ?? '');
    return jsonResponse({ ok: true, provider, externalId });
  } catch (err) {
    console.error(`[push-course] ${provider} network error:`, err);
    return jsonResponse({ ok: false, reason: `${provider}_network_error` });
  }
});
