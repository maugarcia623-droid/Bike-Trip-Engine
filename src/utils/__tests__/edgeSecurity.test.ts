import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import {
  assertSafePublicUrl,
  buildOAuthRedirectUrl,
  decryptPkceVerifier,
  encryptPkceVerifier,
  generatePkcePair,
  isAllowedRedirectOrigin,
  isPrivateOrReservedIp,
  parseStrictFitBase64,
  safeFetchWithManualRedirects,
  signOAuthState,
  verifyOAuthState,
} from '../../../supabase/functions/_shared/security';
import {
  buildGarminCoursePayload,
  buildWahooRouteParams,
  downsampleGarminTrackPoints,
  extractCourseFromFitBytes,
} from '../../../supabase/functions/_shared/courseFormat';
import { exportTripToFit } from '../fitExporter';
import type { TripProfile } from '../../types/trip';

describe('supabase/functions/_shared/security.ts', () => {
  it('enforces explicit ALLOWED_REDIRECT_ORIGINS and rejects arbitrary https origins', () => {
    assert.equal(isAllowedRedirectOrigin('http://localhost:5173'), 'http://localhost:5173');
    assert.equal(isAllowedRedirectOrigin('https://cadence.app'), 'https://cadence.app');
    assert.equal(isAllowedRedirectOrigin('https://ridecadence.cc'), 'https://ridecadence.cc');
    assert.equal(isAllowedRedirectOrigin('https://www.ridecadence.cc'), 'https://www.ridecadence.cc');
    assert.equal(
      isAllowedRedirectOrigin('https://preview.cadence.app', 'https://preview.cadence.app'),
      'https://preview.cadence.app'
    );

    assert.equal(isAllowedRedirectOrigin('https://evil.example'), null);
    assert.equal(isAllowedRedirectOrigin('https://cadence.app.attacker.com'), null);
    assert.equal(isAllowedRedirectOrigin('javascript:alert(1)'), null);
  });

  it('permits exact iOS Universal Link /oauth/callback and cadence://oauth-callback while rejecting forged schemes/paths', () => {
    assert.equal(
      isAllowedRedirectOrigin('https://ridecadence.cc/oauth/callback'),
      'https://ridecadence.cc/oauth/callback'
    );
    assert.equal(
      isAllowedRedirectOrigin('https://www.ridecadence.cc/oauth/callback'),
      'https://www.ridecadence.cc/oauth/callback'
    );
    assert.equal(
      isAllowedRedirectOrigin('cadence://oauth-callback'),
      'cadence://oauth-callback'
    );
    assert.equal(
      isAllowedRedirectOrigin('cadence://oauth-callback/'),
      'cadence://oauth-callback'
    );

    // Reject forged schemes, hosts, paths, credentials, query, and fragments
    assert.equal(isAllowedRedirectOrigin('cadence://evil'), null);
    assert.equal(isAllowedRedirectOrigin('cadence://oauth-callback.evil.com'), null);
    assert.equal(isAllowedRedirectOrigin('cadence://oauth-callback/evil'), null);
    assert.equal(isAllowedRedirectOrigin('cadence://user@oauth-callback'), null);
    assert.equal(isAllowedRedirectOrigin('cadence://oauth-callback?next=https://evil.example'), null);
    assert.equal(isAllowedRedirectOrigin('https://ridecadence.cc/evil'), null);
    assert.equal(isAllowedRedirectOrigin('https://ridecadence.cc/oauth/callback/evil'), null);
    assert.equal(isAllowedRedirectOrigin('https://ridecadence.cc/oauth/callback?next=https://evil.example'), null);
    assert.equal(isAllowedRedirectOrigin('https://ridecadence.cc/oauth/callback#frag'), null);
    assert.equal(isAllowedRedirectOrigin('https://evil.example/oauth/callback'), null);
    assert.equal(isAllowedRedirectOrigin('https://ridecadence.cc.attacker.com/oauth/callback'), null);
  });

  it('builds OAuth redirect URLs cleanly for web origins, Universal Link callbacks, and custom schemes', () => {
    assert.equal(
      buildOAuthRedirectUrl('https://cadence.app', {
        strava_connected: 1,
        strava_athlete: 'Jean Luc',
      }),
      'https://cadence.app/?strava_connected=1&strava_athlete=Jean%20Luc'
    );
    assert.equal(
      buildOAuthRedirectUrl('https://ridecadence.cc/oauth/callback', {
        strava_connected: 1,
        strava_athlete: 'Jean Luc',
      }),
      'https://ridecadence.cc/oauth/callback?strava_connected=1&strava_athlete=Jean%20Luc'
    );
    assert.equal(
      buildOAuthRedirectUrl('cadence://oauth-callback', {
        headunit_connected: 'wahoo',
        unused: undefined,
      }),
      'cadence://oauth-callback?headunit_connected=wahoo'
    );
  });

  it('signs and verifies HMAC-SHA256 OAuth state with nonce, TTL, and ownership checks', async () => {
    const secret = 'test-hmac-secret-for-unit-tests';
    const connectionKey = '11111111-1111-4111-8111-111111111111';
    const userId = '22222222-2222-4222-8222-222222222222';

    const signed = await signOAuthState(
      {
        provider: 'strava',
        connectionKey,
        redirectOrigin: 'https://cadence.app',
        userId,
        iat: 1_700_000_000_000,
      },
      secret
    );
    assert.ok(signed && signed.includes('.'));

    const verified = await verifyOAuthState(signed!, {
      explicitSecret: secret,
      nowMs: 1_700_000_060_000,
    });
    assert.ok(verified);
    assert.equal(verified?.connectionKey, connectionKey);
    assert.equal(verified?.userId, userId);
    assert.equal(verified?.redirectOrigin, 'https://cadence.app');

    // Unsigned state is rejected
    const unsigned = signed!.split('.')[0];
    assert.equal(await verifyOAuthState(unsigned, { explicitSecret: secret }), null);

    // Tampered payload is rejected
    const [p, s] = signed!.split('.');
    const tampered = `${p.slice(0, -2)}AA.${s}`;
    assert.equal(await verifyOAuthState(tampered, { explicitSecret: secret }), null);

    // Wrong secret is rejected
    assert.equal(await verifyOAuthState(signed!, { explicitSecret: 'wrong-secret' }), null);

    // Expired state (> 15 min) is rejected
    assert.equal(
      await verifyOAuthState(signed!, {
        explicitSecret: secret,
        nowMs: 1_700_000_000_000 + 20 * 60 * 1000,
      }),
      null
    );

    // Round-trips preserve Universal Link /oauth/callback and cadence://oauth-callback targets
    for (const target of [
      'https://ridecadence.cc/oauth/callback',
      'cadence://oauth-callback',
    ]) {
      const signedNative = await signOAuthState(
        {
          provider: 'wahoo',
          connectionKey,
          redirectOrigin: target,
          userId,
          iat: 1_700_000_000_000,
        },
        secret
      );
      const verifiedNative = await verifyOAuthState(signedNative!, {
        explicitSecret: secret,
        nowMs: 1_700_000_060_000,
      });
      assert.equal(verifiedNative?.redirectOrigin, target);
    }
  });

  it('blocks private/metadata IPs, nip.io rebinding, and unsafe redirects (SSRF defense)', async () => {
    assert.equal(isPrivateOrReservedIp('127.0.0.1'), true);
    assert.equal(isPrivateOrReservedIp('169.254.169.254'), true);
    assert.equal(isPrivateOrReservedIp('10.24.1.5'), true);
    assert.equal(isPrivateOrReservedIp('172.16.0.1'), true);
    assert.equal(isPrivateOrReservedIp('192.168.1.10'), true);
    assert.equal(isPrivateOrReservedIp('::1'), true);
    assert.equal(isPrivateOrReservedIp('::ffff:127.0.0.1'), true);
    assert.equal(isPrivateOrReservedIp('fe80::1'), true);
    assert.equal(isPrivateOrReservedIp('104.18.2.10'), false);

    assert.equal(await assertSafePublicUrl('https://127.0.0.1/route.gpx'), null);
    assert.equal(await assertSafePublicUrl('https://127.0.0.1.nip.io/route.gpx'), null);
    assert.equal(await assertSafePublicUrl('http://example.com/route.gpx'), null);
    assert.equal(
      await assertSafePublicUrl('https://rebind.example.com/route.gpx', {
        resolveDns: async () => ['169.254.169.254'],
      }),
      null
    );

    // Blocks 302 redirect targeting internal metadata IP
    const ssrfBlocked = await safeFetchWithManualRedirects('https://files.example.com/a.gpx', {
      resolveDns: async () => ['93.184.216.34'],
      fetchImpl: (async () =>
        new Response(null, {
          status: 302,
          headers: { location: 'http://169.254.169.254/latest/meta-data/' },
        })) as typeof fetch,
    });
    assert.equal(ssrfBlocked, null);

    // Follows safe HTTPS redirect (e.g. strava.app.link -> strava.com/routes/123)
    const allowedRedirect = await safeFetchWithManualRedirects('https://strava.app.link/xyz', {
      resolveDns: async () => ['151.101.1.1'],
      fetchImpl: (async (input: RequestInfo | URL) => {
        const u = String(input);
        if (u.includes('strava.app.link')) {
          return new Response(null, {
            status: 302,
            headers: { location: 'https://www.strava.com/routes/987654321' },
          });
        }
        return new Response('<html>ok route payload here</html>', { status: 200 });
      }) as typeof fetch,
    });
    assert.ok(allowedRedirect);
    assert.equal(allowedRedirect?.finalUrl.toString(), 'https://www.strava.com/routes/987654321');
  });

  it('validates Base64 payloads and .FIT magic header strictly for push-course', () => {
    const invalidB64 = parseStrictFitBase64('not!valid!base64===');
    assert.equal(invalidB64.ok, false);

    const nonFit = parseStrictFitBase64(btoa('hello world 1234567890'));
    assert.equal(nonFit.ok, false);

    // Minimal 16-byte valid .FIT header signature (magic '.FIT' at offset 8..11)
    const fitBytes = new Uint8Array(16);
    fitBytes[0] = 14;
    fitBytes[8] = '.'.charCodeAt(0);
    fitBytes[9] = 'F'.charCodeAt(0);
    fitBytes[10] = 'I'.charCodeAt(0);
    fitBytes[11] = 'T'.charCodeAt(0);
    let binary = '';
    for (const b of fitBytes) binary += String.fromCharCode(b);
    const validFit = parseStrictFitBase64(btoa(binary));
    assert.equal(validFit.ok, true);
  });

  it('generates RFC 7636 PKCE pairs and seals/unseals code_verifier inside OAuth state', async () => {
    const secret = 'test-pkce-secret-key';
    const pair = await generatePkcePair();
    assert.equal(pair.codeChallengeMethod, 'S256');
    assert.ok(pair.codeVerifier.length >= 43 && pair.codeVerifier.length <= 128);
    assert.ok(/^[A-Za-z0-9._~-]+$/.test(pair.codeVerifier));
    assert.ok(/^[A-Za-z0-9_-]{43}$/.test(pair.codeChallenge));

    const sealed = await encryptPkceVerifier(pair.codeVerifier, secret);
    assert.ok(sealed && sealed.includes('.'));
    assert.notEqual(sealed, pair.codeVerifier);

    const decrypted = await decryptPkceVerifier(sealed!, secret);
    assert.equal(decrypted, pair.codeVerifier);

    // Wrong secret or tampered ciphertext fails cleanly
    assert.equal(await decryptPkceVerifier(sealed!, 'wrong-secret'), null);
    assert.equal(await decryptPkceVerifier(`${sealed!.slice(0, -2)}AA`, secret), null);

    // Round-trips cleanly inside HMAC-signed OAuth state
    const signed = await signOAuthState(
      {
        provider: 'garmin',
        connectionKey: '11111111-1111-4111-8111-111111111111',
        redirectOrigin: 'https://ridecadence.cc',
        pkce: sealed!,
        iat: 1_700_000_000_000,
      },
      secret
    );
    const verified = await verifyOAuthState(signed!, {
      explicitSecret: secret,
      nowMs: 1_700_000_060_000,
    });
    assert.equal(verified?.pkce, sealed);
    assert.equal(await decryptPkceVerifier(verified!.pkce!, secret), pair.codeVerifier);
  });

  it('decodes Cadence .FIT courses and builds compliant Garmin Courses API 2.0 & Wahoo payloads', () => {
    const trip: TripProfile = {
      id: 'trip-nantes',
      name: 'Nantes Estuary Loop',
      tag: 'Sport',
      description: 'Test estuary route',
      createdAt: '2026-12-12T00:00:00Z',
      updatedAt: '2026-12-12T00:00:00Z',
      physics: {
        riderWeightKg: 70,
        bikeWeightKg: 9,
        gearWeightKg: 2,
        cda: 0.32,
        crr: 0.0045,
        rho: 1.225,
        drivetrainEfficiency: 0.97,
        grossMechanicalEfficiency: 0.22,
        gradientPercent: 0,
      },
      route: {
        distanceKm: 62.4,
        targetSpeedKmH: 26,
        urbanTrafficDelayMinutes: 0,
        gateSecurityDelayMinutes: 0,
        elevationGainM: 480,
        elevationLossM: 475,
        coordinates: [
          [47.2184, -1.5536],
          [47.235, -1.72],
          [47.26, -1.95],
          [47.2734, -2.2139],
        ],
        elevationProfile: [
          { distKm: 0, eleM: 12, gradePct: 0 },
          { distKm: 20, eleM: 185, gradePct: 3.5 },
          { distKm: 40, eleM: 90, gradePct: -2.0 },
          { distKm: 62.4, eleM: 210, gradePct: 1.8 },
        ],
        cueSheet: [
          {
            lat: 47.235,
            lng: -1.72,
            distKm: 20,
            instruction: 'Turn left onto D17',
            direction: 'left',
            streetName: 'D17',
          },
        ],
      },
      office: {
        shiftStartTime: '09:00',
        targetGateArrivalTime: '08:45',
        gateName: 'Main',
        lockerRefuelMinutes: 5,
        showerChangeMinutes: 10,
        breakRoomBreakfastMinutes: 10,
        strictNoFoodInOpenSpace: false,
        badgeRequiredForGate: false,
        notes: '',
      },
      weather: {
        isHeadwindActive: false,
        baseWindSpeedKmH: 0,
        windDirection: 'calm',
        windDirectionDegrees: 0,
        temperatureC: 18,
        precipitationRiskPercent: 0,
        estuaryGustKmH: 0,
        visibilityKm: 20,
      },
      checklist: [],
      pinnedAmenities: [
        {
          id: 'water-1',
          name: 'Fountain Indre',
          category: 'water',
          subType: 'drinking_water',
          lat: 47.235,
          lon: -1.72,
          detourMeters: 20,
          routeKm: 20,
        },
      ],
    };

    const fitBytes = exportTripToFit(trip, {
      includeFuelingCues: true,
      includeClimbCues: true,
      lang: 'en',
      exportTimestampMs: 1_796_000_000_000,
    });

    let binary = '';
    for (const b of fitBytes) binary += String.fromCharCode(b);
    const fitBase64 = btoa(binary);
    assert.equal(parseStrictFitBase64(fitBase64).ok, true);

    const extracted = extractCourseFromFitBytes(fitBytes);
    assert.equal(extracted.trackPoints.length, 4);
    assert.ok(Math.abs((extracted.startLat ?? 0) - 47.2184) < 0.001);
    assert.ok(Math.abs((extracted.startLng ?? 0) - -1.5536) < 0.001);
    assert.ok(extracted.distanceMeters > 60000);
    assert.ok(extracted.elevationGainMeters > 0);
    // Water stop is mapped to WATER, while left turn cue is omitted (Garmin computes turns natively)
    assert.ok(extracted.infoPoints.some((p) => p.information?.coursePointType === 'WATER'));
    assert.ok(!extracted.infoPoints.some((p) => p.information?.name === 'D17'));

    const garminBuilt = buildGarminCoursePayload({
      courseName: trip.name,
      fitBytes,
      routeMeta: {
        description: 'Planned in Cadence',
        distanceMeters: 62400,
        ascentMeters: 480,
        descentMeters: 475,
        activityType: 'GRAVEL_CYCLING',
      },
    });
    assert.equal(garminBuilt.ok, true);
    if (garminBuilt.ok) {
      assert.equal(garminBuilt.payload.courseName, 'Nantes Estuary Loop');
      assert.equal(garminBuilt.payload.distance, 62400);
      assert.equal(garminBuilt.payload.elevationGain, 480);
      assert.equal(garminBuilt.payload.elevationLoss, 475);
      assert.equal(garminBuilt.payload.activityType, 'GRAVEL_CYCLING');
      assert.equal(garminBuilt.payload.coordinateSystem, 'WGS84');
      assert.equal('courseId' in garminBuilt.payload, false);
      assert.ok(garminBuilt.payload.geoPoints.length >= 4);
    }

    const wahooBuilt = buildWahooRouteParams({
      courseName: trip.name,
      fileName: 'nantes-estuary-loop-62km.fit',
      fitBase64,
      fitBytes,
      routeMeta: {
        externalId: 'trip-nantes',
        distanceMeters: 62400,
        ascentMeters: 480,
        descentMeters: 475,
      },
      nowIso: '2026-12-12T14:00:00.000Z',
    });
    assert.equal(wahooBuilt.ok, true);
    if (wahooBuilt.ok) {
      assert.ok(
        wahooBuilt.body.get('route[file]')?.startsWith('data:application/vnd.fit;base64,')
      );
      assert.equal(wahooBuilt.body.get('route[filename]'), 'nantes-estuary-loop-62km.fit');
      assert.equal(wahooBuilt.body.get('route[workout_type_family_id]'), '0');
      assert.equal(wahooBuilt.body.get('route[provider_updated_at]'), '2026-12-12T14:00:00.000Z');
      assert.equal(wahooBuilt.body.get('route[distance]'), '62400.0');
      assert.equal(wahooBuilt.body.get('route[ascent]'), '480.0');
      assert.ok(wahooBuilt.body.get('route[external_id]')?.startsWith('cadence-trip-nantes-'));
    }

    // Downsampling keeps endpoints and caps track length for Garmin's 10,000 geoPoint limit
    const hugeTrack = Array.from({ length: 12000 }, (_, i) => ({
      latitude: 47 + i * 0.0001,
      longitude: -1.5,
    }));
    const sampled = downsampleGarminTrackPoints(hugeTrack, 9000);
    assert.equal(sampled.length, 9000);
    assert.deepEqual(sampled[0], hugeTrack[0]);
    assert.deepEqual(sampled[sampled.length - 1], hugeTrack[hugeTrack.length - 1]);
  });
});
