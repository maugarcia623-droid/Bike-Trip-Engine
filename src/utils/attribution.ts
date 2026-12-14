export interface AttributionState {
  refCode?: string;
  utmSource?: string;
  utmCampaign?: string;
  capturedAtMs: number;
}

export interface StorageLike {
  getItem(key: string): string | null;
  setItem(key: string, value: string): void;
}

export const ATTRIBUTION_STORAGE_KEY = 'cadence_attr_v1';
export const SESSION_STORAGE_KEY = 'cadence_sid_v1';
export const ATTRIBUTION_TTL_MS = 30 * 24 * 60 * 60 * 1000;

/**
 * Normalizes a creator/referral slug (`?ref=...` or `?via=...`) to match
 * `^[a-z0-9_-]{1,64}$` enforced by Supabase `app_events` and `launch_waitlist`.
 */
export function sanitizeRefSlug(raw?: string | null): string | undefined {
  if (!raw || typeof raw !== 'string') return undefined;
  const cleaned = raw
    .trim()
    .toLowerCase()
    .replace(/[^a-z0-9_-]/g, '')
    .slice(0, 64);
  return cleaned.length > 0 ? cleaned : undefined;
}

function sanitizeUtmField(raw?: string | null): string | undefined {
  if (!raw || typeof raw !== 'string') return undefined;
  const cleaned = raw.trim().slice(0, 64);
  return cleaned.length > 0 ? cleaned : undefined;
}

export function parseAttributionFromSearch(search: string): {
  refCode?: string;
  utmSource?: string;
  utmCampaign?: string;
} {
  if (!search || typeof search !== 'string') return {};
  const query = search.startsWith('?') ? search.slice(1) : search;
  const params = new URLSearchParams(query);
  const refCode = sanitizeRefSlug(params.get('ref') ?? params.get('via'));
  const utmSource = sanitizeUtmField(params.get('utm_source'));
  const utmCampaign = sanitizeUtmField(params.get('utm_campaign'));
  return {
    ...(refCode ? { refCode } : {}),
    ...(utmSource ? { utmSource } : {}),
    ...(utmCampaign ? { utmCampaign } : {}),
  };
}

function readRawAttribution(
  storage: StorageLike | null | undefined,
  nowMs: number
): AttributionState | null {
  if (!storage) return null;
  try {
    const raw = storage.getItem(ATTRIBUTION_STORAGE_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as Partial<AttributionState>;
    if (!parsed || typeof parsed.capturedAtMs !== 'number') return null;
    if (nowMs - parsed.capturedAtMs > ATTRIBUTION_TTL_MS) return null;
    const refCode = sanitizeRefSlug(parsed.refCode);
    const utmSource = sanitizeUtmField(parsed.utmSource);
    const utmCampaign = sanitizeUtmField(parsed.utmCampaign);
    if (!refCode && !utmSource && !utmCampaign) return null;
    return {
      ...(refCode ? { refCode } : {}),
      ...(utmSource ? { utmSource } : {}),
      ...(utmCampaign ? { utmCampaign } : {}),
      capturedAtMs: parsed.capturedAtMs,
    };
  } catch {
    return null;
  }
}

/**
 * Captures `?ref=` / UTM params into localStorage (30-day TTL).
 * Preserves first-touch attribution unless a fresh explicit `?ref=` / `?via=` arrives.
 */
export function captureAttributionFromLocation(
  storage: StorageLike | null | undefined =
    typeof window !== 'undefined' ? window.localStorage : null,
  search: string = typeof window !== 'undefined' ? window.location.search : '',
  nowMs: number = Date.now()
): AttributionState | null {
  const existing = readRawAttribution(storage, nowMs);
  const incoming = parseAttributionFromSearch(search);

  if (!incoming.refCode && !incoming.utmSource && !incoming.utmCampaign) {
    return existing;
  }

  // Keep first-touch attribution if already set and no fresh explicit ref code arrived
  if (existing && !incoming.refCode) {
    return existing;
  }

  const next: AttributionState = {
    ...(incoming.refCode ? { refCode: incoming.refCode } : {}),
    ...(incoming.utmSource ? { utmSource: incoming.utmSource } : {}),
    ...(incoming.utmCampaign ? { utmCampaign: incoming.utmCampaign } : {}),
    capturedAtMs: nowMs,
  };

  if (storage) {
    try {
      storage.setItem(ATTRIBUTION_STORAGE_KEY, JSON.stringify(next));
    } catch {
      // Storage quota/privacy mode must never interrupt navigation
    }
  }
  return next;
}

export function getStoredAttribution(
  storage: StorageLike | null | undefined =
    typeof window !== 'undefined' ? window.localStorage : null,
  nowMs: number = Date.now()
): AttributionState | null {
  return readRawAttribution(storage, nowMs);
}

function generateEphemeralId(): string {
  if (typeof crypto !== 'undefined' && typeof crypto.randomUUID === 'function') {
    return crypto.randomUUID();
  }
  const rand = Math.random().toString(36).slice(2, 10);
  const ts = Date.now().toString(36);
  return `cad_${ts}_${rand}`;
}

/**
 * Returns a tab-scoped ephemeral session ID (stored only in sessionStorage).
 */
export function getOrCreateAnonymousSessionId(
  sessionStorageRef: StorageLike | null | undefined =
    typeof window !== 'undefined' ? window.sessionStorage : null
): string {
  if (!sessionStorageRef) {
    return generateEphemeralId();
  }
  try {
    const existing = sessionStorageRef.getItem(SESSION_STORAGE_KEY);
    if (existing && existing.length >= 8 && existing.length <= 64) {
      return existing;
    }
    const created = generateEphemeralId().slice(0, 64);
    sessionStorageRef.setItem(SESSION_STORAGE_KEY, created);
    return created;
  } catch {
    return generateEphemeralId().slice(0, 64);
  }
}
