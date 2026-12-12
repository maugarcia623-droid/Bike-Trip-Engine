import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
import {
  CORS_HEADERS,
  UUID_REGEX,
  buildOAuthRedirectUrl,
  decryptPkceVerifier,
  deleteOwnedIntegrationRow,
  encryptPkceVerifier,
  findOwnedIntegrationRow,
  generatePkcePair,
  getFallbackRedirectOrigin,
  isAllowedRedirectOrigin,
  resolveRequestUser,
  signOAuthState,
  verifyOAuthState,
} from "../_shared/security.ts";

type HeadUnitProvider = 'wahoo' | 'hammerhead' | 'garmin';

interface ProviderConfig {
  authorizeUrl: string;
  tokenUrl: string;
  scope: string;
  sendScopeInAuthorize: boolean;
  usesPkce: boolean;
  tokenAuthMode: 'basic' | 'body' | 'body_with_public_fallback';
  clientIdEnv: string;
  clientSecretEnv: string;
}

const PROVIDER_CONFIG: Record<HeadUnitProvider, ProviderConfig> = {
  wahoo: {
    authorizeUrl: 'https://api.wahooligan.com/oauth/authorize',
    tokenUrl: 'https://api.wahooligan.com/oauth/token',
    scope: 'routes_write user_read',
    sendScopeInAuthorize: true,
    usesPkce: true,
    tokenAuthMode: 'body_with_public_fallback',
    clientIdEnv: 'WAHOO_CLIENT_ID',
    clientSecretEnv: 'WAHOO_CLIENT_SECRET',
  },
  hammerhead: {
    authorizeUrl: 'https://api.hammerhead.io/v1/auth/oauth/authorize',
    tokenUrl: 'https://api.hammerhead.io/v1/auth/oauth/token',
    scope: 'routes:write',
    sendScopeInAuthorize: true,
    usesPkce: false,
    tokenAuthMode: 'body',
    clientIdEnv: 'HAMMERHEAD_CLIENT_ID',
    clientSecretEnv: 'HAMMERHEAD_CLIENT_SECRET',
  },
  garmin: {
    authorizeUrl: 'https://connect.garmin.com/oauth2Confirm',
    tokenUrl: 'https://diauth.garmin.com/di-oauth2-service/oauth/token',
    scope: 'COURSE_IMPORT',
    sendScopeInAuthorize: false,
    usesPkce: true,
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

function encodeBasicAuth(clientId: string, clientSecret: string): string {
  return `Basic ${btoa(`${clientId}:${clientSecret}`)}`;
}

async function exchangeAuthorizationCode(params: {
  provider: HeadUnitProvider;
  cfg: ProviderConfig;
  clientId: string;
  clientSecret: string;
  code: string;
  callbackUrl: string;
  codeVerifier?: string;
}): Promise<Response> {
  const { cfg, clientId, clientSecret, code, callbackUrl, codeVerifier } = params;

  if (cfg.tokenAuthMode === 'basic') {
    const bodyParams = new URLSearchParams({
      grant_type: 'authorization_code',
      code,
      redirect_uri: callbackUrl,
    });
    if (codeVerifier) {
      bodyParams.set('code_verifier', codeVerifier);
    }
    return fetch(cfg.tokenUrl, {
      method: 'POST',
      headers: {
        Authorization: encodeBasicAuth(clientId, clientSecret),
        'Content-Type': 'application/x-www-form-urlencoded',
      },
      signal: AbortSignal.timeout(10000),
      body: bodyParams.toString(),
    });
  }

  const bodyParams = new URLSearchParams({
    client_id: clientId,
    client_secret: clientSecret,
    code,
    grant_type: 'authorization_code',
    redirect_uri: callbackUrl,
  });
  if (codeVerifier) {
    bodyParams.set('code_verifier', codeVerifier);
  }

  const firstRes = await fetch(cfg.tokenUrl, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    signal: AbortSignal.timeout(10000),
    body: bodyParams.toString(),
  });

  // Public PKCE Wahoo apps (Confidential: false) may reject client_secret in token exchange.
  if (
    !firstRes.ok &&
    (firstRes.status === 400 || firstRes.status === 401) &&
    cfg.tokenAuthMode === 'body_with_public_fallback' &&
    codeVerifier
  ) {
    const publicParams = new URLSearchParams({
      client_id: clientId,
      code,
      grant_type: 'authorization_code',
      redirect_uri: callbackUrl,
      code_verifier: codeVerifier,
    });
    return fetch(cfg.tokenUrl, {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      signal: AbortSignal.timeout(10000),
      body: publicParams.toString(),
    });
  }

  return firstRes;
}

async function fetchGarminProfileMetadata(
  accessToken: string
): Promise<{ athleteId?: string; scopes?: string }> {
  const out: { athleteId?: string; scopes?: string } = {};
  try {
    const [idRes, permRes] = await Promise.all([
      fetch('https://apis.garmin.com/partner-gateway/rest/user/id', {
        method: 'GET',
        headers: { Authorization: `Bearer ${accessToken}` },
        signal: AbortSignal.timeout(5000),
      }).catch(() => null),
      fetch('https://apis.garmin.com/partner-gateway/rest/user/permissions', {
        method: 'GET',
        headers: { Authorization: `Bearer ${accessToken}` },
        signal: AbortSignal.timeout(5000),
      }).catch(() => null),
    ]);

    if (idRes?.ok) {
      const idJson = await idRes.json().catch(() => null);
      if (idJson?.userId) {
        out.athleteId = String(idJson.userId);
      }
    }
    if (permRes?.ok) {
      const permJson = await permRes.json().catch(() => null);
      if (Array.isArray(permJson?.permissions) && permJson.permissions.length > 0) {
        out.scopes = permJson.permissions.map((p: unknown) => String(p)).join(' ');
      }
    }
  } catch {
    // Non-fatal metadata enrichment
  }
  return out;
}

async function deregisterGarminUserBestEffort(accessToken: string): Promise<void> {
  if (!accessToken) return;
  try {
    await fetch('https://apis.garmin.com/partner-gateway/rest/user/registration', {
      method: 'DELETE',
      headers: { Authorization: `Bearer ${accessToken}` },
      signal: AbortSignal.timeout(5000),
    });
  } catch {
    // Best-effort cleanup per Garmin OAuth2 PKCE Spec §6
  }
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { status: 200, headers: CORS_HEADERS });
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL') || '';
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') || '';

  // GET is strictly reserved for provider OAuth callbacks (never accepts connection_key or arbitrary redirect_origin).
  if (req.method === 'GET') {
    const reqUrl = new URL(req.url);
    const action = reqUrl.searchParams.get('action');
    if (action === 'authorize') {
      return jsonResponse({ ok: false, reason: 'use_post_authorize_url' }, 405);
    }

    const rawState = reqUrl.searchParams.get('state') || '';
    const state = await verifyOAuthState(rawState);
    const redirectOrigin = state?.redirectOrigin || getFallbackRedirectOrigin();
    const provider: HeadUnitProvider = isProvider(state?.provider) ? state.provider : 'wahoo';

    const oauthError = reqUrl.searchParams.get('error');
    if (oauthError) {
      return Response.redirect(
        buildOAuthRedirectUrl(redirectOrigin, {
          headunit_error: oauthError,
          headunit_provider: provider,
        }),
        302
      );
    }

    const code = reqUrl.searchParams.get('code') || '';
    if (!code || !state || !isProvider(state.provider)) {
      return Response.redirect(
        buildOAuthRedirectUrl(redirectOrigin, {
          headunit_error: 'invalid_callback_state',
          headunit_provider: provider,
        }),
        302
      );
    }

    const cfg = PROVIDER_CONFIG[state.provider];
    const clientId = Deno.env.get(cfg.clientIdEnv) || '';
    const clientSecret = Deno.env.get(cfg.clientSecretEnv) || '';
    if (!clientId || !clientSecret || !supabaseUrl || !serviceRoleKey) {
      return Response.redirect(
        buildOAuthRedirectUrl(redirectOrigin, {
          headunit_error: 'missing_secrets',
          headunit_provider: state.provider,
        }),
        302
      );
    }

    let codeVerifier: string | undefined;
    if (cfg.usesPkce) {
      const decrypted = state.pkce ? await decryptPkceVerifier(state.pkce) : null;
      if (!decrypted) {
        return Response.redirect(
          buildOAuthRedirectUrl(redirectOrigin, {
            headunit_error: 'missing_pkce_verifier',
            headunit_provider: state.provider,
          }),
          302
        );
      }
      codeVerifier = decrypted;
    }

    try {
      const callbackUrl = `${supabaseUrl}/functions/v1/headunit-auth`;
      const tokenRes = await exchangeAuthorizationCode({
        provider: state.provider,
        cfg,
        clientId,
        clientSecret,
        code,
        callbackUrl,
        codeVerifier,
      });

      if (!tokenRes.ok) {
        const errSnippet = (await tokenRes.text().catch(() => '')).slice(0, 200);
        console.error(
          `[headunit-auth] ${state.provider} token exchange failed: HTTP ${tokenRes.status} ${errSnippet}`
        );
        return Response.redirect(
          buildOAuthRedirectUrl(redirectOrigin, {
            headunit_error: `token_exchange_failed_${tokenRes.status}`,
            headunit_provider: state.provider,
          }),
          302
        );
      }

      const tokenJson = await tokenRes.json();
      const accessToken = String(tokenJson?.access_token || '');
      const refreshToken = String(tokenJson?.refresh_token || '');
      const expiresInSec = Number(tokenJson?.expires_in || 7200);
      if (!accessToken) {
        return Response.redirect(
          buildOAuthRedirectUrl(redirectOrigin, {
            headunit_error: 'invalid_token_payload',
            headunit_provider: state.provider,
          }),
          302
        );
      }

      const garminMeta =
        state.provider === 'garmin' ? await fetchGarminProfileMetadata(accessToken) : {};
      const grantedScopes =
        garminMeta.scopes ||
        (typeof tokenJson?.scope === 'string' && tokenJson.scope.trim()
          ? tokenJson.scope.trim()
          : cfg.scope);

      const admin = createClient(supabaseUrl, serviceRoleKey);

      const { data: existing } = await admin
        .from('user_integrations')
        .select('user_id')
        .eq('connection_key', state.connectionKey)
        .eq('provider', state.provider)
        .maybeSingle();

      if (existing?.user_id && existing.user_id !== state.userId) {
        return Response.redirect(
          buildOAuthRedirectUrl(redirectOrigin, {
            headunit_error: 'state_ownership_mismatch',
            headunit_provider: state.provider,
          }),
          302
        );
      }

      const { error: dbErr } = await admin.from('user_integrations').upsert(
        {
          connection_key: state.connectionKey,
          user_id: state.userId ?? existing?.user_id ?? null,
          provider: state.provider,
          athlete_id: garminMeta.athleteId ?? null,
          athlete_name: state.provider.toUpperCase(),
          access_token: accessToken,
          refresh_token: refreshToken,
          expires_at: new Date(Date.now() + expiresInSec * 1000).toISOString(),
          scopes: grantedScopes,
          updated_at: new Date().toISOString(),
        },
        { onConflict: 'connection_key,provider' }
      );

      if (dbErr) {
        console.error(`[headunit-auth] DB upsert error for ${state.provider}:`, dbErr.message);
        return Response.redirect(
          buildOAuthRedirectUrl(redirectOrigin, {
            headunit_error: 'storage_failed',
            headunit_provider: state.provider,
          }),
          302
        );
      }

      return Response.redirect(
        buildOAuthRedirectUrl(redirectOrigin, {
          headunit_connected: state.provider,
        }),
        302
      );
    } catch (err) {
      console.error(`[headunit-auth] unexpected OAuth error for ${state.provider}:`, err);
      return Response.redirect(
        buildOAuthRedirectUrl(redirectOrigin, {
          headunit_error: 'unexpected_oauth_error',
          headunit_provider: state.provider,
        }),
        302
      );
    }
  }

  if (req.method === 'POST') {
    let body: {
      action?: string;
      connectionKey?: string;
      provider?: string;
      redirectOrigin?: string;
    };
    try {
      body = await req.json();
    } catch {
      return jsonResponse({ ok: false, reason: 'Invalid JSON body.' }, 400);
    }

    if (!supabaseUrl || !serviceRoleKey) {
      return jsonResponse({
        ok: true,
        statuses: { wahoo: false, hammerhead: false, garmin: false },
      });
    }

    const admin = createClient(supabaseUrl, serviceRoleKey);
    const auth = await resolveRequestUser(req, admin);
    if (auth.invalidToken) {
      return jsonResponse({ ok: false, reason: 'invalid_auth_token' }, 401);
    }

    const action = body?.action || 'status';
    const connectionKey = typeof body?.connectionKey === 'string' ? body.connectionKey.trim() : '';

    if (action === 'authorize_url') {
      const safeOrigin = isAllowedRedirectOrigin(String(body?.redirectOrigin || ''));
      if (!safeOrigin) {
        return jsonResponse({ ok: false, reason: 'disallowed_redirect_origin' }, 400);
      }

      if (!isProvider(body?.provider)) {
        return jsonResponse({ ok: false, reason: 'unsupported_provider' }, 400);
      }

      const resolvedKey = UUID_REGEX.test(connectionKey)
        ? connectionKey
        : auth.userId
        ? crypto.randomUUID()
        : '';

      if (!resolvedKey) {
        return jsonResponse({ ok: false, reason: 'invalid_connection_key' }, 400);
      }

      const cfg = PROVIDER_CONFIG[body.provider];
      const clientId = Deno.env.get(cfg.clientIdEnv) || '';
      const clientSecret = Deno.env.get(cfg.clientSecretEnv) || '';
      if (!clientId || !clientSecret) {
        return jsonResponse({
          ok: false,
          reason: 'missing_secrets',
          provider: body.provider,
        });
      }

      let sealedPkce: string | undefined;
      let codeChallenge: string | undefined;
      if (cfg.usesPkce) {
        const pkcePair = await generatePkcePair();
        const sealed = await encryptPkceVerifier(pkcePair.codeVerifier);
        if (!sealed) {
          return jsonResponse({ ok: false, reason: 'missing_oauth_state_secret' }, 500);
        }
        sealedPkce = sealed;
        codeChallenge = pkcePair.codeChallenge;
      }

      const state = await signOAuthState({
        provider: body.provider,
        connectionKey: resolvedKey,
        redirectOrigin: safeOrigin,
        userId: auth.userId ?? undefined,
        pkce: sealedPkce,
      });

      if (!state) {
        return jsonResponse({ ok: false, reason: 'missing_oauth_state_secret' }, 500);
      }

      const callbackUrl = `${supabaseUrl}/functions/v1/headunit-auth`;
      const query = new URLSearchParams({
        client_id: clientId,
        redirect_uri: callbackUrl,
        response_type: 'code',
        state,
      });
      if (cfg.sendScopeInAuthorize && cfg.scope) {
        query.set('scope', cfg.scope);
      }
      if (cfg.usesPkce && codeChallenge) {
        query.set('code_challenge', codeChallenge);
        query.set('code_challenge_method', 'S256');
      }

      const authorizeUrl = `${cfg.authorizeUrl}?${query.toString()}`;
      return jsonResponse({ ok: true, authorizeUrl, provider: body.provider });
    }

    if (action === 'disconnect' && isProvider(body?.provider)) {
      if (body.provider === 'garmin') {
        const rows = await findOwnedIntegrationRow(
          admin,
          { userId: auth.userId, connectionKey },
          'garmin',
          'access_token'
        );
        if (rows[0]?.access_token) {
          await deregisterGarminUserBestEffort(String(rows[0].access_token));
        }
      }
      await deleteOwnedIntegrationRow(admin, { userId: auth.userId, connectionKey }, body.provider);
      return jsonResponse({ ok: true, disconnected: body.provider });
    }

    const rows = await findOwnedIntegrationRow(
      admin,
      { userId: auth.userId, connectionKey },
      ['wahoo', 'hammerhead', 'garmin'],
      'provider'
    );

    const connectedSet = new Set(rows.map((r: { provider: string }) => r.provider));
    return jsonResponse({
      ok: true,
      statuses: {
        wahoo: connectedSet.has('wahoo'),
        hammerhead: connectedSet.has('hammerhead'),
        garmin: connectedSet.has('garmin'),
      },
    });
  }

  return jsonResponse({ ok: false, reason: 'Method not allowed.' }, 405);
});
