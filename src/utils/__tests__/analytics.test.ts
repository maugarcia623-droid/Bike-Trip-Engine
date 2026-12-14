import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import {
  ATTRIBUTION_STORAGE_KEY,
  ATTRIBUTION_TTL_MS,
  captureAttributionFromLocation,
  getOrCreateAnonymousSessionId,
  getStoredAttribution,
  parseAttributionFromSearch,
  sanitizeRefSlug,
  type StorageLike,
} from '../attribution';

function createMemoryStorage(): StorageLike {
  const store = new Map<string, string>();
  return {
    getItem: (key) => store.get(key) ?? null,
    setItem: (key, value) => {
      store.set(key, value);
    },
  };
}

describe('attribution & telemetry helpers', () => {
  it('sanitizes creator ref slugs to safe lowercase characters', () => {
    assert.equal(sanitizeRefSlug('  FR-Norman_Gravel! '), 'fr-norman_gravel');
    assert.equal(sanitizeRefSlug(''), undefined);
    assert.equal(sanitizeRefSlug('???'), undefined);
    assert.equal(sanitizeRefSlug('a'.repeat(80))?.length, 64);
  });

  it('parses ref, via, utm_source and utm_campaign from query string', () => {
    const parsed = parseAttributionFromSearch('?ref=Camille_Gravel&utm_source=youtube&utm_campaign=beta');
    assert.deepEqual(parsed, {
      refCode: 'camille_gravel',
      utmSource: 'youtube',
      utmCampaign: 'beta',
    });

    const viaParsed = parseAttributionFromSearch('?via=cycling-weekly');
    assert.deepEqual(viaParsed, { refCode: 'cycling-weekly' });
  });

  it('preserves first-touch attribution unless a fresh explicit ?ref= arrives', () => {
    const storage = createMemoryStorage();
    const t0 = 1_700_000_000_000;

    const first = captureAttributionFromLocation(storage, '?ref=creator-one&utm_source=yt', t0);
    assert.equal(first?.refCode, 'creator-one');

    // A later visit with only utm_source should keep first-touch creator ref
    const utmOnly = captureAttributionFromLocation(storage, '?utm_source=newsletter', t0 + 10_000);
    assert.equal(utmOnly?.refCode, 'creator-one');

    // A fresh explicit ?ref= overrides
    const override = captureAttributionFromLocation(storage, '?ref=creator-two', t0 + 20_000);
    assert.equal(override?.refCode, 'creator-two');
  });

  it('expires stored attribution after 30 days', () => {
    const storage = createMemoryStorage();
    const t0 = 1_700_000_000_000;

    captureAttributionFromLocation(storage, '?ref=founding-rider', t0);
    assert.equal(getStoredAttribution(storage, t0 + ATTRIBUTION_TTL_MS - 1)?.refCode, 'founding-rider');
    assert.equal(getStoredAttribution(storage, t0 + ATTRIBUTION_TTL_MS + 1), null);
    assert.ok(storage.getItem(ATTRIBUTION_STORAGE_KEY));
  });

  it('generates and reuses an anonymous tab session id', () => {
    const sessionStorage = createMemoryStorage();
    const first = getOrCreateAnonymousSessionId(sessionStorage);
    const second = getOrCreateAnonymousSessionId(sessionStorage);
    assert.equal(first, second);
    assert.ok(first.length >= 8 && first.length <= 64);
  });
});
