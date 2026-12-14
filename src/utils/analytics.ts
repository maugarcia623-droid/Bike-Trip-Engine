import { track } from '@vercel/analytics';
import { isSupabaseConfigured, supabase } from '../services/supabase';
import {
  captureAttributionFromLocation,
  getOrCreateAnonymousSessionId,
  getStoredAttribution,
} from './attribution';

type AnalyticsValue = string | number | boolean | null | undefined;

const SESSION_STARTED_KEY = 'cadence_session_logged_v1';

function detectLocale(): 'en' | 'fr' {
  if (typeof document !== 'undefined' && document.documentElement?.lang === 'fr') {
    return 'fr';
  }
  if (typeof window !== 'undefined') {
    try {
      if (window.localStorage.getItem('velotaf_lang') === 'fr') return 'fr';
    } catch {
      // Ignore storage access errors
    }
  }
  return 'en';
}

function sanitizeEventName(raw: string): string | null {
  const normalized = raw.trim().toLowerCase();
  return /^[a-z0-9_]{2,64}$/.test(normalized) ? normalized : null;
}

export function trackCadenceEvent(
  name: string,
  properties?: Record<string, AnalyticsValue>
): void {
  if (typeof window === 'undefined') return;
  try {
    const cleanProps: Record<string, string | number | boolean> = {};
    if (properties) {
      for (const [k, v] of Object.entries(properties)) {
        if (typeof v === 'string' || typeof v === 'number' || typeof v === 'boolean') {
          cleanProps[k] = v;
        }
      }
    }

    track(name, Object.keys(cleanProps).length > 0 ? cleanProps : undefined);

    if (!isSupabaseConfigured) return;
    const safeEventName = sanitizeEventName(name);
    if (!safeEventName) return;

    const attr = getStoredAttribution();
    const sessionId = getOrCreateAnonymousSessionId();
    const path =
      typeof window.location?.pathname === 'string'
        ? window.location.pathname.slice(0, 200)
        : null;

    void supabase
      .rpc('log_app_event', {
        p_session_id: sessionId,
        p_platform: 'web',
        p_event_name: safeEventName,
        p_locale: detectLocale(),
        p_path: path,
        p_ref_code: attr?.refCode ?? null,
        p_utm_source: attr?.utmSource ?? null,
        p_utm_campaign: attr?.utmCampaign ?? null,
        p_props: cleanProps,
      })
      .then(
        () => undefined,
        () => undefined
      );
  } catch {
    // Analytics must never interrupt user actions
  }
}

/**
 * Captures `?ref=` / UTM attribution before React SPA routing strips query params,
 * and logs `session_started` once per browser tab session.
 */
export function initWebTelemetry(): void {
  if (typeof window === 'undefined') return;
  try {
    const attr = captureAttributionFromLocation();
    const alreadyLogged = window.sessionStorage.getItem(SESSION_STARTED_KEY) === '1';
    if (!alreadyLogged) {
      window.sessionStorage.setItem(SESSION_STARTED_KEY, '1');
      trackCadenceEvent('session_started', {
        ...(attr?.refCode ? { ref: attr.refCode } : {}),
        ...(attr?.utmSource ? { utm_source: attr.utmSource } : {}),
      });
    }
  } catch {
    // Telemetry initialization must never block app startup
  }
}
