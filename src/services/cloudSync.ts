import { AppDataPayload } from '../types/auth';
import { BikeSpec, RiderBikeSpecs } from '../types/specs';
import { TripProfile } from '../types/trip';
import { UserProfile } from '../utils/userProfileStorage';

export interface CloudSyncQueryResult<T = any> {
  data: T | null;
  error: any;
}

export interface CloudSyncQueryBuilder extends PromiseLike<CloudSyncQueryResult<any>> {
  select(columns?: string): CloudSyncQueryBuilder;
  eq(column: string, value: any): CloudSyncQueryBuilder;
  is(column: string, value: null | boolean): CloudSyncQueryBuilder;
  in(column: string, values: any[]): CloudSyncQueryBuilder;
  order(column: string, options?: { ascending?: boolean }): CloudSyncQueryBuilder;
  maybeSingle(): PromiseLike<CloudSyncQueryResult<any>>;
  upsert(values: any, options?: { onConflict?: string }): PromiseLike<CloudSyncQueryResult<any>>;
  update(values: any): CloudSyncQueryBuilder;
}

export interface CloudSyncSupabaseClient {
  from(table: string): CloudSyncQueryBuilder;
  rpc(fn: string, args?: Record<string, any>): PromiseLike<CloudSyncQueryResult<any>>;
}

export interface CloudUserStateResult {
  data: { app_data: AppDataPayload | null; updated_at: string | null } | null;
  error: any;
}

export interface SyncTombstones {
  trips: Record<string, string>;
  bikes: Record<string, string>;
}

export interface SyncLocalSnapshot {
  trips: TripProfile[];
  riderSpecs: RiderBikeSpecs;
  activeTripId: string;
  userProfile?: UserProfile;
  profileUpdatedAt?: string | null;
  bikeUpdatedAt?: Record<string, string>;
  tombstones?: SyncTombstones;
  hasSavedLocalSpecs?: boolean;
  hasLocalProfileChanges?: boolean;
}

export interface SyncReconciliationStats {
  tripsPushed: number;
  tripsPulled: number;
  tripsDeletedLocally: number;
  tripsDeletedRemotely: number;
  bikesPushed: number;
  bikesPulled: number;
  bikesDeletedLocally: number;
  bikesDeletedRemotely: number;
  profileDirection: 'none' | 'pushed' | 'pulled';
}

export interface CloudSyncReconcileResult {
  data: {
    app_data: AppDataPayload;
    updated_at: string | null;
    profileUpdatedAt: string | null;
    bikeUpdatedAt: Record<string, string>;
    resolvedTripTombstones: string[];
    resolvedBikeTombstones: string[];
    stats: SyncReconciliationStats;
  } | null;
  error: any;
}

export interface CloudSyncClient {
  isCloudDataEmpty(appData: any): boolean;
  fetchCloudUserState(userId: string): Promise<CloudUserStateResult>;
  saveCloudUserState(userId: string, payload: AppDataPayload): Promise<{ error: any }>;
  syncCloudUserState(userId: string, localState: SyncLocalSnapshot): Promise<CloudSyncReconcileResult>;
}

const MISSING_SCHEMA_CODES = new Set([
  '42P01', // undefined_table
  '42883', // undefined_function
  '42703', // undefined_column
  'PGRST205', // table not found in PostgREST schema cache
  'PGRST202', // function not found in PostgREST schema cache
  'PGRST204', // column not found in PostgREST schema cache
]);

function isPlainObject(value: unknown): value is Record<string, any> {
  return Boolean(value) && typeof value === 'object' && !Array.isArray(value);
}

export function isMissingSchemaObjectError(error: any): boolean {
  if (!error) return false;
  const code = typeof error.code === 'string' ? error.code : '';
  if (MISSING_SCHEMA_CODES.has(code)) return true;
  if (error.status === 404) return true;

  const message = typeof error.message === 'string' ? error.message.toLowerCase() : '';
  return (
    message.includes('does not exist') ||
    message.includes('could not find the table') ||
    message.includes('could not find the function') ||
    message.includes('schema cache')
  );
}

function validIsoTimestamp(value: unknown): string | null {
  if (typeof value !== 'string') return null;
  const trimmed = value.trim();
  if (!trimmed) return null;
  const ms = Date.parse(trimmed);
  if (!Number.isFinite(ms)) return null;
  return new Date(ms).toISOString();
}

function normalizeDepartureDate(value: unknown): string | null {
  if (typeof value !== 'string') return null;
  const trimmed = value.trim();
  const match = /^(\d{4})-(\d{2})-(\d{2})(?:$|T)/.exec(trimmed);
  if (!match) return null;

  const year = Number(match[1]);
  const month = Number(match[2]);
  const day = Number(match[3]);
  const dt = new Date(Date.UTC(year, month - 1, day));
  if (
    dt.getUTCFullYear() !== year ||
    dt.getUTCMonth() !== month - 1 ||
    dt.getUTCDate() !== day
  ) {
    return null;
  }
  return `${match[1]}-${match[2]}-${match[3]}`;
}

function dedupeByClientId<T extends { id?: string }>(items: T[] | undefined | null): Array<T & { id: string }> {
  if (!Array.isArray(items) || items.length === 0) return [];
  const byId = new Map<string, T & { id: string }>();
  for (const item of items) {
    if (!isPlainObject(item) || typeof item.id !== 'string') continue;
    const cleanId = item.id.trim();
    if (!cleanId) continue;
    byId.set(cleanId, { ...item, id: cleanId });
  }
  return Array.from(byId.values());
}

function pickLatestIso(candidates: Array<unknown>): string | null {
  let bestMs = -Infinity;
  let bestIso: string | null = null;
  for (const candidate of candidates) {
    if (typeof candidate !== 'string') continue;
    const trimmed = candidate.trim();
    if (!trimmed) continue;
    const ms = Date.parse(trimmed);
    if (Number.isFinite(ms) && ms >= bestMs) {
      bestMs = ms;
      bestIso = trimmed;
    }
  }
  return bestIso;
}

/**
 * Compares two ISO timestamps with a 1ms tolerance (matching Swift `SyncTimestamp.compare`).
 * Missing/invalid timestamps sort earlier than any valid timestamp so un-timestamped local data
 * never clobbers newer remote records.
 */
export function compareIsoTimestamps(lhs: string | null | undefined, rhs: string | null | undefined): -1 | 0 | 1 {
  const lhsMs = typeof lhs === 'string' ? Date.parse(lhs) : NaN;
  const rhsMs = typeof rhs === 'string' ? Date.parse(rhs) : NaN;
  const lhsValid = Number.isFinite(lhsMs);
  const rhsValid = Number.isFinite(rhsMs);
  if (!lhsValid && !rhsValid) return 0;
  if (!lhsValid) return -1;
  if (!rhsValid) return 1;
  const delta = lhsMs - rhsMs;
  if (Math.abs(delta) <= 1) return 0;
  return delta > 0 ? 1 : -1;
}

function resolveRemoteTimestamp(
  clientUpdatedAt: unknown,
  updatedAt: unknown,
  deletedAt?: unknown
): string | null {
  return (
    validIsoTimestamp(clientUpdatedAt) ??
    validIsoTimestamp(deletedAt) ??
    validIsoTimestamp(updatedAt)
  );
}

function hydrateRemoteTrip(row: any): TripProfile | null {
  if (!row) return null;
  const rawPayload = isPlainObject(row.payload) ? row.payload : null;
  if (!rawPayload) return null;
  const clientId =
    typeof row.client_id === 'string' && row.client_id.trim()
      ? row.client_id.trim()
      : typeof rawPayload.id === 'string'
        ? rawPayload.id.trim()
        : '';
  if (!clientId) return null;

  const resolvedTs = resolveRemoteTimestamp(row.client_updated_at, row.updated_at);
  return {
    ...rawPayload,
    id: clientId,
    name: typeof rawPayload.name === 'string' ? rawPayload.name : typeof row.name === 'string' ? row.name : '',
    tag: typeof rawPayload.tag === 'string' ? rawPayload.tag : typeof row.tag === 'string' ? row.tag : '',
    ...(resolvedTs ? { updatedAt: resolvedTs } : {}),
    ...(row.departure_date && !rawPayload.departureDate
      ? { departureDate: row.departure_date }
      : {}),
  } as TripProfile;
}

function hydrateRemoteBike(row: any): BikeSpec | null {
  if (!row) return null;
  const rawPayload = isPlainObject(row.payload)
    ? row.payload
    : isPlainObject(row.spec)
      ? row.spec
      : null;
  if (!rawPayload) return null;
  const clientId =
    typeof row.client_id === 'string' && row.client_id.trim()
      ? row.client_id.trim()
      : typeof rawPayload.id === 'string'
        ? rawPayload.id.trim()
        : '';
  if (!clientId) return null;

  return {
    ...rawPayload,
    id: clientId,
    name: typeof rawPayload.name === 'string' ? rawPayload.name : typeof row.name === 'string' ? row.name : '',
    ...(rawPayload.bikeCategory === undefined && typeof row.category === 'string' && row.category
      ? { bikeCategory: row.category }
      : {}),
  } as BikeSpec;
}

function getCleanTombstoneMap(raw: Record<string, string> | undefined): Map<string, string> {
  const map = new Map<string, string>();
  if (!isPlainObject(raw)) return map;
  for (const [id, ts] of Object.entries(raw)) {
    const cleanId = id.trim();
    const validTs = validIsoTimestamp(ts);
    if (cleanId && validTs) {
      map.set(cleanId, validTs);
    }
  }
  return map;
}

/**
 * Determines whether cloud-stored app_data is empty or missing content.
 */
export function isCloudDataEmpty(appData: any): boolean {
  if (!isPlainObject(appData)) return true;
  if (Object.keys(appData).length === 0) return true;

  const hasTrips = Array.isArray(appData.trips) && appData.trips.length > 0;
  const hasSpecs =
    isPlainObject(appData.riderSpecs) &&
    Object.values(appData.riderSpecs).some((value) => {
      if (Array.isArray(value)) {
        return value.length > 0;
      }
      if (isPlainObject(value)) {
        return Object.keys(value).length > 0;
      }
      if (value === null || value === undefined) {
        return false;
      }
      if (typeof value === 'string') {
        return value.trim().length > 0;
      }
      return true;
    });
  const hasProfile =
    isPlainObject(appData.userProfile) &&
    typeof appData.userProfile.name === 'string' &&
    appData.userProfile.name.trim().length > 0;

  return !hasTrips && !hasSpecs && !hasProfile;
}

async function readLegacyUserState(
  client: CloudSyncSupabaseClient,
  userId: string
): Promise<CloudUserStateResult> {
  const { data, error } = await client
    .from('user_state')
    .select('app_data, updated_at')
    .eq('user_id', userId)
    .maybeSingle();

  if (error) {
    if (isMissingSchemaObjectError(error)) {
      return { data: null, error: null };
    }
    return { data: null, error };
  }

  if (!data) {
    return { data: null, error: null };
  }

  return {
    data: {
      app_data: (data.app_data ?? null) as AppDataPayload | null,
      updated_at: typeof data.updated_at === 'string' ? data.updated_at : null,
    },
    error: null,
  };
}

async function saveLegacyUserState(
  client: CloudSyncSupabaseClient,
  userId: string,
  payload: AppDataPayload,
  now: string
): Promise<{ error: any }> {
  const { error } = await client.from('user_state').upsert(
    {
      user_id: userId,
      app_data: {
        ...payload,
        updatedAt: now,
      },
      updated_at: now,
    },
    { onConflict: 'user_id' }
  );

  return { error: error ?? null };
}

async function queryV2State(client: CloudSyncSupabaseClient, userId: string) {
  const [profileRes, bikesRes, tripsRes] = await Promise.all([
    client
      .from('rider_profiles')
      .select(
        'user_id, schema_version, rider_name, active_trip_client_id, active_bike_client_id, specs, profile, client_updated_at, updated_at'
      )
      .eq('user_id', userId)
      .maybeSingle(),
    client
      .from('rider_bikes')
      .select(
        'client_id, schema_version, name, category, payload, sort_order, client_updated_at, updated_at, deleted_at'
      )
      .eq('user_id', userId)
      .is('deleted_at', null)
      .order('sort_order', { ascending: true }),
    client
      .from('user_trips')
      .select(
        'client_id, schema_version, name, tag, departure_date, payload, client_updated_at, updated_at, deleted_at'
      )
      .eq('user_id', userId)
      .is('deleted_at', null)
      .order('updated_at', { ascending: false }),
  ]);

  return { profileRes, bikesRes, tripsRes };
}

/**
 * Fetches all v2 sync rows INCLUDING soft-deleted tombstones (`deleted_at IS NOT NULL`)
 * so bidirectional LWW reconciliation matches Swift `CloudSyncCoordinator` semantics.
 */
async function queryV2StateAll(client: CloudSyncSupabaseClient, userId: string) {
  const [profileRes, bikesRes, tripsRes] = await Promise.all([
    client
      .from('rider_profiles')
      .select(
        'user_id, schema_version, rider_name, active_trip_client_id, active_bike_client_id, specs, profile, client_updated_at, updated_at'
      )
      .eq('user_id', userId)
      .maybeSingle(),
    client
      .from('rider_bikes')
      .select(
        'client_id, schema_version, name, category, payload, sort_order, client_updated_at, updated_at, deleted_at'
      )
      .eq('user_id', userId)
      .order('sort_order', { ascending: true }),
    client
      .from('user_trips')
      .select(
        'client_id, schema_version, name, tag, departure_date, payload, client_updated_at, updated_at, deleted_at'
      )
      .eq('user_id', userId)
      .order('updated_at', { ascending: false }),
  ]);

  return { profileRes, bikesRes, tripsRes };
}

function assembleV2Payload(
  profileRow: any,
  bikeRows: any[],
  tripRows: any[]
): { appData: AppDataPayload | null; updatedAt: string | null } {
  const trips: TripProfile[] = [];
  for (const row of tripRows) {
    if (!row || row.deleted_at) continue;
    const rawPayload = isPlainObject(row.payload) ? row.payload : null;
    if (!rawPayload) continue;
    const clientId =
      typeof row.client_id === 'string' && row.client_id.trim()
        ? row.client_id.trim()
        : typeof rawPayload.id === 'string'
          ? rawPayload.id.trim()
          : '';
    if (!clientId) continue;

    trips.push({
      ...rawPayload,
      id: clientId,
      name: typeof rawPayload.name === 'string' ? rawPayload.name : typeof row.name === 'string' ? row.name : '',
      tag: typeof rawPayload.tag === 'string' ? rawPayload.tag : typeof row.tag === 'string' ? row.tag : '',
      ...(row.departure_date && !rawPayload.departureDate
        ? { departureDate: row.departure_date }
        : {}),
    } as TripProfile);
  }

  const bikes: BikeSpec[] = [];
  for (const row of bikeRows) {
    if (!row || row.deleted_at) continue;
    const rawPayload = isPlainObject(row.payload)
      ? row.payload
      : isPlainObject(row.spec)
        ? row.spec
        : null;
    if (!rawPayload) continue;
    const clientId =
      typeof row.client_id === 'string' && row.client_id.trim()
        ? row.client_id.trim()
        : typeof rawPayload.id === 'string'
          ? rawPayload.id.trim()
          : '';
    if (!clientId) continue;

    bikes.push({
      ...rawPayload,
      id: clientId,
      name: typeof rawPayload.name === 'string' ? rawPayload.name : typeof row.name === 'string' ? row.name : '',
      ...(rawPayload.bikeCategory === undefined && typeof row.category === 'string' && row.category
        ? { bikeCategory: row.category }
        : {}),
    } as BikeSpec);
  }

  const rawSpecs: Record<string, any> = isPlainObject(profileRow?.specs)
    ? { ...profileRow.specs }
    : {};
  delete rawSpecs.bikes;

  const riderName =
    typeof profileRow?.rider_name === 'string' && profileRow.rider_name.trim().length > 0
      ? profileRow.rider_name.trim()
      : typeof rawSpecs.riderName === 'string' && rawSpecs.riderName.trim().length > 0
        ? rawSpecs.riderName.trim()
        : undefined;

  const rawActiveBikeId =
    typeof profileRow?.active_bike_client_id === 'string' &&
    profileRow.active_bike_client_id.trim().length > 0
      ? profileRow.active_bike_client_id.trim()
      : typeof rawSpecs.activeBikeId === 'string' && rawSpecs.activeBikeId.trim().length > 0
        ? rawSpecs.activeBikeId.trim()
        : '';

  const activeBikeId =
    rawActiveBikeId && bikes.some((b) => b.id === rawActiveBikeId)
      ? rawActiveBikeId
      : bikes[0]?.id ?? '';

  const hasSpecsContent =
    Object.keys(rawSpecs).length > 0 ||
    bikes.length > 0 ||
    riderName !== undefined ||
    activeBikeId.length > 0;

  const riderSpecs: RiderBikeSpecs = hasSpecsContent
    ? ({
        ...rawSpecs,
        ...(riderName !== undefined ? { riderName } : {}),
        activeBikeId,
        bikes,
      } as RiderBikeSpecs)
    : ({} as RiderBikeSpecs);

  const rawActiveTripId =
    typeof profileRow?.active_trip_client_id === 'string' &&
    profileRow.active_trip_client_id.trim().length > 0
      ? profileRow.active_trip_client_id.trim()
      : '';

  const activeTripId =
    rawActiveTripId && trips.some((t) => t.id === rawActiveTripId)
      ? rawActiveTripId
      : trips[0]?.id ?? '';

  const userProfile =
    isPlainObject(profileRow?.profile) && Object.keys(profileRow.profile).length > 0
      ? (profileRow.profile as UserProfile)
      : undefined;

  const updatedAt = pickLatestIso([
    profileRow?.updated_at,
    profileRow?.client_updated_at,
    ...bikeRows.map((r) => r?.updated_at),
    ...tripRows.map((r) => r?.updated_at),
  ]);

  const assembled: AppDataPayload = {
    trips,
    riderSpecs,
    activeTripId,
    ...(updatedAt ? { updatedAt } : {}),
    ...(userProfile ? { userProfile } : {}),
  };

  if (isCloudDataEmpty(assembled)) {
    return { appData: null, updatedAt };
  }

  return { appData: assembled, updatedAt };
}

export function createCloudSyncClient(
  clientOrProvider: CloudSyncSupabaseClient | (() => Promise<CloudSyncSupabaseClient>)
): CloudSyncClient {
  const resolveClient = async (): Promise<CloudSyncSupabaseClient> =>
    typeof clientOrProvider === 'function' ? clientOrProvider() : clientOrProvider;

  return {
    isCloudDataEmpty,

    async fetchCloudUserState(userId: string): Promise<CloudUserStateResult> {
      if (!userId) {
        return { data: null, error: null };
      }

      try {
        const client = await resolveClient();

        const initial = await queryV2State(client, userId);
        const initialError =
          initial.profileRes.error || initial.bikesRes.error || initial.tripsRes.error;

        if (initialError) {
          if (isMissingSchemaObjectError(initialError)) {
            return await readLegacyUserState(client, userId);
          }
          return { data: null, error: initialError };
        }

        let profileRow =
          initial.profileRes.data && !initial.profileRes.data.deleted_at
            ? initial.profileRes.data
            : null;
        let bikeRows = Array.isArray(initial.bikesRes.data)
          ? initial.bikesRes.data.filter((r: any) => r && !r.deleted_at)
          : [];
        let tripRows = Array.isArray(initial.tripsRes.data)
          ? initial.tripsRes.data.filter((r: any) => r && !r.deleted_at)
          : [];

        let hasV2Rows = Boolean(profileRow || bikeRows.length > 0 || tripRows.length > 0);

        if (!hasV2Rows) {
          const rpcRes = await client.rpc('backfill_user_state_to_v2');
          if (rpcRes.error) {
            if (isMissingSchemaObjectError(rpcRes.error)) {
              return await readLegacyUserState(client, userId);
            }
            return { data: null, error: rpcRes.error };
          }

          const afterBackfill = await queryV2State(client, userId);
          const afterError =
            afterBackfill.profileRes.error ||
            afterBackfill.bikesRes.error ||
            afterBackfill.tripsRes.error;

          if (afterError) {
            if (isMissingSchemaObjectError(afterError)) {
              return await readLegacyUserState(client, userId);
            }
            return { data: null, error: afterError };
          }

          profileRow =
            afterBackfill.profileRes.data && !afterBackfill.profileRes.data.deleted_at
              ? afterBackfill.profileRes.data
              : null;
          bikeRows = Array.isArray(afterBackfill.bikesRes.data)
            ? afterBackfill.bikesRes.data.filter((r: any) => r && !r.deleted_at)
            : [];
          tripRows = Array.isArray(afterBackfill.tripsRes.data)
            ? afterBackfill.tripsRes.data.filter((r: any) => r && !r.deleted_at)
            : [];

          hasV2Rows = Boolean(profileRow || bikeRows.length > 0 || tripRows.length > 0);
          if (!hasV2Rows) {
            return await readLegacyUserState(client, userId);
          }
        }

        const { appData, updatedAt } = assembleV2Payload(profileRow, bikeRows, tripRows);
        if (!appData) {
          return { data: null, error: null };
        }

        return {
          data: {
            app_data: appData,
            updated_at: updatedAt,
          },
          error: null,
        };
      } catch (err) {
        return { data: null, error: err };
      }
    },

    async saveCloudUserState(
      userId: string,
      payload: AppDataPayload
    ): Promise<{ error: any }> {
      if (!userId) {
        return { error: new Error('User ID is required for cloud sync') };
      }

      try {
        const client = await resolveClient();
        const now = new Date().toISOString();
        const clientUpdatedAt = validIsoTimestamp(payload?.updatedAt) ?? now;

        const rawSpecs: Record<string, any> = isPlainObject(payload?.riderSpecs)
          ? payload.riderSpecs
          : {};
        const { bikes: rawBikes, ...specsWithoutBikes } = rawSpecs;

        const bikes = dedupeByClientId(rawBikes as BikeSpec[] | undefined);
        const trips = dedupeByClientId(payload?.trips);

        const userProfile: Record<string, any> = isPlainObject(payload?.userProfile)
          ? payload.userProfile
          : {};
        const riderName =
          typeof userProfile.name === 'string' && userProfile.name.trim().length > 0
            ? userProfile.name.trim()
            : typeof rawSpecs.riderName === 'string' && rawSpecs.riderName.trim().length > 0
              ? rawSpecs.riderName.trim()
              : null;

        const activeTripClientId =
          typeof payload?.activeTripId === 'string' && payload.activeTripId.trim().length > 0
            ? payload.activeTripId.trim()
            : null;
        const activeBikeClientId =
          typeof rawSpecs.activeBikeId === 'string' && rawSpecs.activeBikeId.trim().length > 0
            ? rawSpecs.activeBikeId.trim()
            : null;

        // 1. Upsert rider_profiles (also acts as probe for whether v2 migration is applied)
        const { error: profileError } = await client.from('rider_profiles').upsert(
          {
            user_id: userId,
            schema_version: 2,
            rider_name: riderName,
            active_trip_client_id: activeTripClientId,
            active_bike_client_id: activeBikeClientId,
            specs: specsWithoutBikes,
            profile: userProfile,
            client_updated_at: clientUpdatedAt,
            updated_at: now,
          },
          { onConflict: 'user_id' }
        );

        if (profileError) {
          if (isMissingSchemaObjectError(profileError)) {
            return await saveLegacyUserState(client, userId, payload, now);
          }
          return { error: profileError };
        }

        // 2. Sync rider_bikes (read active IDs -> upsert active -> soft-delete removed)
        const { data: existingBikeRows, error: existingBikesError } = await client
          .from('rider_bikes')
          .select('client_id')
          .eq('user_id', userId)
          .is('deleted_at', null);

        if (existingBikesError) {
          if (isMissingSchemaObjectError(existingBikesError)) {
            return await saveLegacyUserState(client, userId, payload, now);
          }
          return { error: existingBikesError };
        }

        if (bikes.length > 0) {
          const bikeUpsertRows = bikes.map((bike, index) => ({
            user_id: userId,
            client_id: bike.id,
            schema_version: 2,
            name: typeof bike.name === 'string' ? bike.name : '',
            category:
              typeof bike.bikeCategory === 'string' && bike.bikeCategory.trim().length > 0
                ? bike.bikeCategory.trim()
                : 'gravel',
            payload: bike,
            sort_order: index,
            client_updated_at: clientUpdatedAt,
            updated_at: now,
            deleted_at: null,
          }));

          const { error: bikesUpsertError } = await client
            .from('rider_bikes')
            .upsert(bikeUpsertRows, { onConflict: 'user_id,client_id' });

          if (bikesUpsertError) {
            if (isMissingSchemaObjectError(bikesUpsertError)) {
              return await saveLegacyUserState(client, userId, payload, now);
            }
            return { error: bikesUpsertError };
          }
        }

        const activeBikeIds = new Set(bikes.map((b) => b.id));
        const removedBikeIds = Array.isArray(existingBikeRows)
          ? existingBikeRows
              .map((r: any) => (typeof r?.client_id === 'string' ? r.client_id : ''))
              .filter((id: string) => id.length > 0 && !activeBikeIds.has(id))
          : [];

        if (removedBikeIds.length > 0) {
          const { error: bikesDeleteError } = await client
            .from('rider_bikes')
            .update({
              deleted_at: now,
              updated_at: now,
              client_updated_at: now,
            })
            .eq('user_id', userId)
            .in('client_id', removedBikeIds)
            .is('deleted_at', null);

          if (bikesDeleteError) {
            return { error: bikesDeleteError };
          }
        }

        // 3. Sync user_trips (read active IDs -> upsert active -> soft-delete removed)
        const { data: existingTripRows, error: existingTripsError } = await client
          .from('user_trips')
          .select('client_id')
          .eq('user_id', userId)
          .is('deleted_at', null);

        if (existingTripsError) {
          if (isMissingSchemaObjectError(existingTripsError)) {
            return await saveLegacyUserState(client, userId, payload, now);
          }
          return { error: existingTripsError };
        }

        if (trips.length > 0) {
          const tripUpsertRows = trips.map((trip) => ({
            user_id: userId,
            client_id: trip.id,
            schema_version: 2,
            name: typeof trip.name === 'string' ? trip.name : '',
            tag: typeof trip.tag === 'string' ? trip.tag : '',
            departure_date: normalizeDepartureDate(trip.departureDate),
            payload: trip,
            client_updated_at: validIsoTimestamp(trip.updatedAt) ?? clientUpdatedAt,
            updated_at: now,
            deleted_at: null,
          }));

          const { error: tripsUpsertError } = await client
            .from('user_trips')
            .upsert(tripUpsertRows, { onConflict: 'user_id,client_id' });

          if (tripsUpsertError) {
            if (isMissingSchemaObjectError(tripsUpsertError)) {
              return await saveLegacyUserState(client, userId, payload, now);
            }
            return { error: tripsUpsertError };
          }
        }

        const activeTripIds = new Set(trips.map((t) => t.id));
        const removedTripIds = Array.isArray(existingTripRows)
          ? existingTripRows
              .map((r: any) => (typeof r?.client_id === 'string' ? r.client_id : ''))
              .filter((id: string) => id.length > 0 && !activeTripIds.has(id))
          : [];

        if (removedTripIds.length > 0) {
          const { error: tripsDeleteError } = await client
            .from('user_trips')
            .update({
              deleted_at: now,
              updated_at: now,
              client_updated_at: now,
            })
            .eq('user_id', userId)
            .in('client_id', removedTripIds)
            .is('deleted_at', null);

          if (tripsDeleteError) {
            return { error: tripsDeleteError };
          }
        }

        return { error: null };
      } catch (err) {
        return { error: err };
      }
    },

    async syncCloudUserState(
      userId: string,
      localState: SyncLocalSnapshot
    ): Promise<CloudSyncReconcileResult> {
      if (!userId) {
        return { data: null, error: new Error('User ID is required for cloud sync') };
      }

      try {
        const client = await resolveClient();
        const now = new Date().toISOString();

        const stats: SyncReconciliationStats = {
          tripsPushed: 0,
          tripsPulled: 0,
          tripsDeletedLocally: 0,
          tripsDeletedRemotely: 0,
          bikesPushed: 0,
          bikesPulled: 0,
          bikesDeletedLocally: 0,
          bikesDeletedRemotely: 0,
          profileDirection: 'none',
        };

        const reconcileLegacyFallback = async (): Promise<CloudSyncReconcileResult> => {
          const legacyRes = await readLegacyUserState(client, userId);
          if (legacyRes.error) {
            return { data: null, error: legacyRes.error };
          }
          const remoteApp = legacyRes.data?.app_data;
          const tripTombstones = getCleanTombstoneMap(localState.tombstones?.trips);
          const localTrips = dedupeByClientId(localState.trips);
          const remoteTrips = dedupeByClientId(remoteApp?.trips);

          const mergedTripMap = new Map<string, TripProfile>();
          for (const rt of remoteTrips) {
            const delTs = tripTombstones.get(rt.id);
            const rtTs = validIsoTimestamp(rt.updatedAt) ?? validIsoTimestamp(legacyRes.data?.updated_at);
            if (delTs && compareIsoTimestamps(delTs, rtTs) === 1) {
              stats.tripsDeletedRemotely += 1;
              continue;
            }
            mergedTripMap.set(rt.id, rt);
          }
          for (const lt of localTrips) {
            const existing = mergedTripMap.get(lt.id);
            if (!existing) {
              mergedTripMap.set(lt.id, lt);
              stats.tripsPushed += 1;
            } else {
              const ltTs = validIsoTimestamp(lt.updatedAt) ?? validIsoTimestamp(lt.createdAt);
              const rtTs = validIsoTimestamp(existing.updatedAt) ?? validIsoTimestamp(legacyRes.data?.updated_at);
              if (compareIsoTimestamps(ltTs, rtTs) === 1) {
                mergedTripMap.set(lt.id, lt);
                stats.tripsPushed += 1;
              } else {
                stats.tripsPulled += 1;
              }
            }
          }
          const mergedTrips = Array.from(mergedTripMap.values());
          const resolvedSpecs =
            remoteApp?.riderSpecs && !localState.hasLocalProfileChanges
              ? remoteApp.riderSpecs
              : localState.riderSpecs;
          const resolvedProfile =
            remoteApp?.userProfile && !localState.hasLocalProfileChanges
              ? remoteApp.userProfile
              : localState.userProfile;
          const resolvedActiveTripId =
            localState.activeTripId && mergedTrips.some((t) => t.id === localState.activeTripId)
              ? localState.activeTripId
              : remoteApp?.activeTripId && mergedTrips.some((t) => t.id === remoteApp.activeTripId)
                ? remoteApp.activeTripId
                : mergedTrips[0]?.id ?? '';

          const nextPayload: AppDataPayload = {
            trips: mergedTrips,
            riderSpecs: resolvedSpecs,
            activeTripId: resolvedActiveTripId,
            updatedAt: now,
            ...(resolvedProfile ? { userProfile: resolvedProfile } : {}),
          };

          if (
            stats.tripsPushed > 0 ||
            stats.tripsDeletedRemotely > 0 ||
            localState.hasLocalProfileChanges ||
            (!remoteApp && mergedTrips.length > 0)
          ) {
            const { error: saveErr } = await saveLegacyUserState(client, userId, nextPayload, now);
            if (saveErr) {
              return { data: null, error: saveErr };
            }
          }

          return {
            data: {
              app_data: nextPayload,
              updated_at: now,
              profileUpdatedAt: validIsoTimestamp(localState.profileUpdatedAt) ?? now,
              bikeUpdatedAt: { ...(localState.bikeUpdatedAt ?? {}) },
              resolvedTripTombstones: Array.from(tripTombstones.keys()),
              resolvedBikeTombstones: Array.from(getCleanTombstoneMap(localState.tombstones?.bikes).keys()),
              stats,
            },
            error: null,
          };
        };

        // 1. Pull ALL v2 rows (including soft-deleted tombstones)
        const initial = await queryV2StateAll(client, userId);
        const initialError =
          initial.profileRes.error || initial.bikesRes.error || initial.tripsRes.error;

        if (initialError) {
          if (isMissingSchemaObjectError(initialError)) {
            return await reconcileLegacyFallback();
          }
          return { data: null, error: initialError };
        }

        let profileRow = initial.profileRes.data ?? null;
        let allRemoteBikeRows: any[] = Array.isArray(initial.bikesRes.data)
          ? initial.bikesRes.data.filter(Boolean)
          : [];
        let allRemoteTripRows: any[] = Array.isArray(initial.tripsRes.data)
          ? initial.tripsRes.data.filter(Boolean)
          : [];

        // 2. Run one-time legacy backfill RPC only when all 3 v2 tables have zero rows (even tombstones)
        if (!profileRow && allRemoteBikeRows.length === 0 && allRemoteTripRows.length === 0) {
          const rpcRes = await client.rpc('backfill_user_state_to_v2');
          if (rpcRes.error) {
            if (isMissingSchemaObjectError(rpcRes.error)) {
              return await reconcileLegacyFallback();
            }
            return { data: null, error: rpcRes.error };
          }

          const afterBackfill = await queryV2StateAll(client, userId);
          const afterError =
            afterBackfill.profileRes.error ||
            afterBackfill.bikesRes.error ||
            afterBackfill.tripsRes.error;

          if (afterError) {
            if (isMissingSchemaObjectError(afterError)) {
              return await reconcileLegacyFallback();
            }
            return { data: null, error: afterError };
          }

          profileRow = afterBackfill.profileRes.data ?? null;
          allRemoteBikeRows = Array.isArray(afterBackfill.bikesRes.data)
            ? afterBackfill.bikesRes.data.filter(Boolean)
            : [];
          allRemoteTripRows = Array.isArray(afterBackfill.tripsRes.data)
            ? afterBackfill.tripsRes.data.filter(Boolean)
            : [];
        }

        // 3. Reconcile user_trips (per-row LWW + explicit tombstones; NEVER infer deletes from absence!)
        const localTrips = dedupeByClientId(localState.trips);
        const localTripById = new Map<string, TripProfile>(localTrips.map((t) => [t.id, t]));
        const localTripOrder = new Map<string, number>(localTrips.map((t, idx) => [t.id, idx]));
        const tripTombstones = getCleanTombstoneMap(localState.tombstones?.trips);

        const remoteTripById = new Map<string, any>();
        for (const row of allRemoteTripRows) {
          const cid =
            typeof row?.client_id === 'string' && row.client_id.trim()
              ? row.client_id.trim()
              : typeof row?.payload?.id === 'string'
                ? row.payload.id.trim()
                : '';
          if (cid) remoteTripById.set(cid, row);
        }

        const allTripIds = new Set<string>([
          ...localTripById.keys(),
          ...remoteTripById.keys(),
          ...tripTombstones.keys(),
        ]);

        const tripsToUpsert: any[] = [];
        const tripsToSoftDelete: Array<{ clientId: string; deletedAt: string }> = [];
        const resolvedTripTombstones: string[] = [];
        const pulledNewTrips: TripProfile[] = [];
        const keptLocalTrips: TripProfile[] = [];

        for (const clientId of allTripIds) {
          const localTrip = localTripById.get(clientId);
          const remoteRow = remoteTripById.get(clientId);
          const localDeletedAt = tripTombstones.get(clientId);

          if (localTrip) {
            // Active local trip takes precedence over any stale local tombstone for the same ID
            if (localDeletedAt) {
              resolvedTripTombstones.push(clientId);
            }
            const localTs = validIsoTimestamp(localTrip.updatedAt) ?? validIsoTimestamp(localTrip.createdAt);

            if (!remoteRow) {
              // Brand-new local trip not yet in cloud -> push
              const pushTs = localTs ?? now;
              const stampedTrip: TripProfile = { ...localTrip, id: clientId, updatedAt: pushTs };
              tripsToUpsert.push({
                user_id: userId,
                client_id: clientId,
                schema_version: 2,
                name: typeof stampedTrip.name === 'string' ? stampedTrip.name : '',
                tag: typeof stampedTrip.tag === 'string' ? stampedTrip.tag : '',
                departure_date: normalizeDepartureDate(stampedTrip.departureDate),
                payload: stampedTrip,
                client_updated_at: pushTs,
                updated_at: now,
                deleted_at: null,
              });
              keptLocalTrips.push(stampedTrip);
              stats.tripsPushed += 1;
            } else {
              const remoteDeletedAt = validIsoTimestamp(remoteRow.deleted_at);
              const remoteTs = resolveRemoteTimestamp(
                remoteRow.client_updated_at,
                remoteRow.updated_at,
                remoteRow.deleted_at
              );
              const cmp = compareIsoTimestamps(localTs, remoteTs);

              if (remoteDeletedAt) {
                if (cmp === 1 && localTs) {
                  // Edited/recreated locally AFTER remote delete -> resurrect
                  const stampedTrip: TripProfile = { ...localTrip, id: clientId, updatedAt: localTs };
                  tripsToUpsert.push({
                    user_id: userId,
                    client_id: clientId,
                    schema_version: 2,
                    name: typeof stampedTrip.name === 'string' ? stampedTrip.name : '',
                    tag: typeof stampedTrip.tag === 'string' ? stampedTrip.tag : '',
                    departure_date: normalizeDepartureDate(stampedTrip.departureDate),
                    payload: stampedTrip,
                    client_updated_at: localTs,
                    updated_at: now,
                    deleted_at: null,
                  });
                  keptLocalTrips.push(stampedTrip);
                  stats.tripsPushed += 1;
                } else {
                  // Remote deletion wins -> remove locally
                  stats.tripsDeletedLocally += 1;
                }
              } else if (cmp === 1 && localTs) {
                // Local edit is newer -> push
                const stampedTrip: TripProfile = { ...localTrip, id: clientId, updatedAt: localTs };
                tripsToUpsert.push({
                  user_id: userId,
                  client_id: clientId,
                  schema_version: 2,
                  name: typeof stampedTrip.name === 'string' ? stampedTrip.name : '',
                  tag: typeof stampedTrip.tag === 'string' ? stampedTrip.tag : '',
                  departure_date: normalizeDepartureDate(stampedTrip.departureDate),
                  payload: stampedTrip,
                  client_updated_at: localTs,
                  updated_at: now,
                  deleted_at: null,
                });
                keptLocalTrips.push(stampedTrip);
                stats.tripsPushed += 1;
              } else if (cmp === -1) {
                // Remote edit is newer -> pull
                const hydrated = hydrateRemoteTrip(remoteRow);
                if (hydrated) {
                  keptLocalTrips.push(hydrated);
                  stats.tripsPulled += 1;
                }
              } else {
                // Within 1ms tie -> remote wins deterministically (matches Swift)
                const hydrated = hydrateRemoteTrip(remoteRow);
                keptLocalTrips.push(hydrated ?? localTrip);
              }
            }
          } else if (localDeletedAt) {
            // Explicitly deleted on this browser
            if (!remoteRow) {
              resolvedTripTombstones.push(clientId);
            } else {
              const remoteDeletedAt = validIsoTimestamp(remoteRow.deleted_at);
              if (remoteDeletedAt) {
                resolvedTripTombstones.push(clientId);
              } else {
                const remoteTs = resolveRemoteTimestamp(
                  remoteRow.client_updated_at,
                  remoteRow.updated_at
                );
                if (compareIsoTimestamps(localDeletedAt, remoteTs) === 1) {
                  // Local explicit deletion is newer than remote active row -> soft-delete remotely
                  tripsToSoftDelete.push({ clientId, deletedAt: localDeletedAt });
                  resolvedTripTombstones.push(clientId);
                  stats.tripsDeletedRemotely += 1;
                } else {
                  // Remote was edited AFTER local delete -> pull remote & drop stale tombstone
                  const hydrated = hydrateRemoteTrip(remoteRow);
                  if (hydrated) {
                    pulledNewTrips.push(hydrated);
                    stats.tripsPulled += 1;
                  }
                  resolvedTripTombstones.push(clientId);
                }
              }
            }
          } else if (remoteRow) {
            // Exists ONLY in cloud (created on another device / Swift app) -> NEVER delete! Pull if active.
            if (!validIsoTimestamp(remoteRow.deleted_at)) {
              const hydrated = hydrateRemoteTrip(remoteRow);
              if (hydrated) {
                pulledNewTrips.push(hydrated);
                stats.tripsPulled += 1;
              }
            }
          }
        }

        // Preserve existing local order, with newly pulled trips from other devices placed at the top (newest first)
        keptLocalTrips.sort(
          (a, b) => (localTripOrder.get(a.id) ?? Number.MAX_SAFE_INTEGER) - (localTripOrder.get(b.id) ?? Number.MAX_SAFE_INTEGER)
        );
        pulledNewTrips.sort((a, b) => compareIsoTimestamps(b.updatedAt, a.updatedAt));
        const mergedTrips = [...pulledNewTrips, ...keptLocalTrips];

        // 4. Reconcile rider_bikes (per-row LWW + explicit tombstones)
        const remoteHasGarageState = allRemoteBikeRows.length > 0 || profileRow !== null;
        const rawLocalBikes =
          localState.hasSavedLocalSpecs === false && remoteHasGarageState
            ? []
            : dedupeByClientId(localState.riderSpecs?.bikes);

        const localBikeById = new Map<string, { bike: BikeSpec; sortOrder: number }>(
          rawLocalBikes.map((b, idx) => [b.id, { bike: b, sortOrder: idx }])
        );
        const bikeTombstones = getCleanTombstoneMap(localState.tombstones?.bikes);
        const localBikeUpdatedAt = isPlainObject(localState.bikeUpdatedAt)
          ? localState.bikeUpdatedAt
          : {};

        const remoteBikeById = new Map<string, any>();
        for (const row of allRemoteBikeRows) {
          const cid =
            typeof row?.client_id === 'string' && row.client_id.trim()
              ? row.client_id.trim()
              : typeof row?.payload?.id === 'string'
                ? row.payload.id.trim()
                : '';
          if (cid) remoteBikeById.set(cid, row);
        }

        const allBikeIds = new Set<string>([
          ...localBikeById.keys(),
          ...remoteBikeById.keys(),
          ...bikeTombstones.keys(),
        ]);

        const bikesToUpsert: any[] = [];
        const bikesToSoftDelete: Array<{ clientId: string; deletedAt: string }> = [];
        const resolvedBikeTombstones: string[] = [];
        const mergedBikeEntries: Array<{ bike: BikeSpec; sortOrder: number; updatedAt: string }> = [];
        const nextBikeUpdatedAt: Record<string, string> = {};

        for (const clientId of allBikeIds) {
          const localEntry = localBikeById.get(clientId);
          const remoteRow = remoteBikeById.get(clientId);
          const localDeletedAt = bikeTombstones.get(clientId);

          if (localEntry) {
            if (localDeletedAt) {
              resolvedBikeTombstones.push(clientId);
            }
            const localTs = validIsoTimestamp(localBikeUpdatedAt[clientId]);

            if (!remoteRow) {
              const pushTs = localTs ?? validIsoTimestamp(localState.profileUpdatedAt) ?? now;
              const bikeObj: BikeSpec = { ...localEntry.bike, id: clientId };
              bikesToUpsert.push({
                user_id: userId,
                client_id: clientId,
                schema_version: 2,
                name: typeof bikeObj.name === 'string' ? bikeObj.name : '',
                category:
                  typeof bikeObj.bikeCategory === 'string' && bikeObj.bikeCategory.trim().length > 0
                    ? bikeObj.bikeCategory.trim()
                    : 'gravel',
                payload: bikeObj,
                sort_order: localEntry.sortOrder,
                client_updated_at: pushTs,
                updated_at: now,
                deleted_at: null,
              });
              mergedBikeEntries.push({ bike: bikeObj, sortOrder: localEntry.sortOrder, updatedAt: pushTs });
              nextBikeUpdatedAt[clientId] = pushTs;
              stats.bikesPushed += 1;
            } else {
              const remoteDeletedAt = validIsoTimestamp(remoteRow.deleted_at);
              const remoteTs = resolveRemoteTimestamp(
                remoteRow.client_updated_at,
                remoteRow.updated_at,
                remoteRow.deleted_at
              );
              const cmp = compareIsoTimestamps(localTs, remoteTs);

              if (remoteDeletedAt) {
                if (cmp === 1 && localTs) {
                  const bikeObj: BikeSpec = { ...localEntry.bike, id: clientId };
                  bikesToUpsert.push({
                    user_id: userId,
                    client_id: clientId,
                    schema_version: 2,
                    name: typeof bikeObj.name === 'string' ? bikeObj.name : '',
                    category:
                      typeof bikeObj.bikeCategory === 'string' && bikeObj.bikeCategory.trim().length > 0
                        ? bikeObj.bikeCategory.trim()
                        : 'gravel',
                    payload: bikeObj,
                    sort_order: localEntry.sortOrder,
                    client_updated_at: localTs,
                    updated_at: now,
                    deleted_at: null,
                  });
                  mergedBikeEntries.push({ bike: bikeObj, sortOrder: localEntry.sortOrder, updatedAt: localTs });
                  nextBikeUpdatedAt[clientId] = localTs;
                  stats.bikesPushed += 1;
                } else {
                  stats.bikesDeletedLocally += 1;
                }
              } else if (cmp === 1 && localTs) {
                const bikeObj: BikeSpec = { ...localEntry.bike, id: clientId };
                bikesToUpsert.push({
                  user_id: userId,
                  client_id: clientId,
                  schema_version: 2,
                  name: typeof bikeObj.name === 'string' ? bikeObj.name : '',
                  category:
                    typeof bikeObj.bikeCategory === 'string' && bikeObj.bikeCategory.trim().length > 0
                      ? bikeObj.bikeCategory.trim()
                      : 'gravel',
                  payload: bikeObj,
                  sort_order: localEntry.sortOrder,
                  client_updated_at: localTs,
                  updated_at: now,
                  deleted_at: null,
                });
                mergedBikeEntries.push({ bike: bikeObj, sortOrder: localEntry.sortOrder, updatedAt: localTs });
                nextBikeUpdatedAt[clientId] = localTs;
                stats.bikesPushed += 1;
              } else {
                const hydrated = hydrateRemoteBike(remoteRow);
                const resolvedBike = hydrated ?? localEntry.bike;
                const resolvedOrder =
                  typeof remoteRow.sort_order === 'number' ? remoteRow.sort_order : localEntry.sortOrder;
                const resolvedTs = remoteTs ?? localTs ?? now;
                mergedBikeEntries.push({ bike: resolvedBike, sortOrder: resolvedOrder, updatedAt: resolvedTs });
                nextBikeUpdatedAt[clientId] = resolvedTs;
                if (cmp === -1) {
                  stats.bikesPulled += 1;
                }
              }
            }
          } else if (localDeletedAt) {
            if (!remoteRow || validIsoTimestamp(remoteRow.deleted_at)) {
              resolvedBikeTombstones.push(clientId);
            } else {
              const remoteTs = resolveRemoteTimestamp(remoteRow.client_updated_at, remoteRow.updated_at);
              if (compareIsoTimestamps(localDeletedAt, remoteTs) === 1) {
                bikesToSoftDelete.push({ clientId, deletedAt: localDeletedAt });
                resolvedBikeTombstones.push(clientId);
                stats.bikesDeletedRemotely += 1;
              } else {
                const hydrated = hydrateRemoteBike(remoteRow);
                if (hydrated) {
                  const resolvedTs = remoteTs ?? now;
                  mergedBikeEntries.push({
                    bike: hydrated,
                    sortOrder: typeof remoteRow.sort_order === 'number' ? remoteRow.sort_order : mergedBikeEntries.length,
                    updatedAt: resolvedTs,
                  });
                  nextBikeUpdatedAt[clientId] = resolvedTs;
                  stats.bikesPulled += 1;
                }
                resolvedBikeTombstones.push(clientId);
              }
            }
          } else if (remoteRow && !validIsoTimestamp(remoteRow.deleted_at)) {
            const hydrated = hydrateRemoteBike(remoteRow);
            if (hydrated) {
              const resolvedTs = resolveRemoteTimestamp(remoteRow.client_updated_at, remoteRow.updated_at) ?? now;
              mergedBikeEntries.push({
                bike: hydrated,
                sortOrder: typeof remoteRow.sort_order === 'number' ? remoteRow.sort_order : mergedBikeEntries.length,
                updatedAt: resolvedTs,
              });
              nextBikeUpdatedAt[clientId] = resolvedTs;
              stats.bikesPulled += 1;
            }
          }
        }

        mergedBikeEntries.sort((a, b) => a.sortOrder - b.sortOrder);
        const mergedBikes = mergedBikeEntries.map((entry) => entry.bike);

        // 5. Reconcile rider_profiles (1 row per user)
        const remoteProfileTs = profileRow
          ? resolveRemoteTimestamp(profileRow.client_updated_at, profileRow.updated_at)
          : null;
        const localProfileTs = validIsoTimestamp(localState.profileUpdatedAt);

        const rawLocalSpecs: Record<string, any> = isPlainObject(localState.riderSpecs)
          ? { ...localState.riderSpecs }
          : {};
        delete rawLocalSpecs.bikes;

        const localUserProfile: Record<string, any> = isPlainObject(localState.userProfile)
          ? localState.userProfile
          : {};
        const localHasMeaningfulProfile =
          Boolean(localState.hasSavedLocalSpecs) ||
          Boolean(localState.hasLocalProfileChanges) ||
          (typeof localUserProfile.name === 'string' && localUserProfile.name.trim().length > 0) ||
          mergedTrips.length > 0;

        let shouldPushProfile = false;
        let resolvedSpecsWithoutBikes: Record<string, any>;
        let resolvedUserProfile: UserProfile | undefined;
        let resolvedRiderName: string | undefined;
        let resolvedActiveTripId = '';
        let resolvedActiveBikeId = '';
        let resolvedProfileUpdatedAt: string | null = remoteProfileTs ?? localProfileTs;

        if (!profileRow) {
          resolvedSpecsWithoutBikes = rawLocalSpecs;
          resolvedUserProfile =
            Object.keys(localUserProfile).length > 0 ? (localUserProfile as UserProfile) : undefined;
          resolvedRiderName =
            typeof localUserProfile.name === 'string' && localUserProfile.name.trim().length > 0
              ? localUserProfile.name.trim()
              : typeof rawLocalSpecs.riderName === 'string' && rawLocalSpecs.riderName.trim().length > 0
                ? rawLocalSpecs.riderName.trim()
                : undefined;
          resolvedActiveTripId =
            localState.activeTripId && mergedTrips.some((t) => t.id === localState.activeTripId)
              ? localState.activeTripId
              : mergedTrips[0]?.id ?? '';
          resolvedActiveBikeId =
            typeof rawLocalSpecs.activeBikeId === 'string' &&
            mergedBikes.some((b) => b.id === rawLocalSpecs.activeBikeId)
              ? rawLocalSpecs.activeBikeId
              : mergedBikes[0]?.id ?? '';

          if (localHasMeaningfulProfile) {
            shouldPushProfile = true;
            resolvedProfileUpdatedAt = localProfileTs ?? now;
            stats.profileDirection = 'pushed';
          }
        } else {
          const profileCmp = compareIsoTimestamps(localProfileTs, remoteProfileTs);
          const localProfileWins =
            profileCmp === 1 &&
            Boolean(localProfileTs) &&
            (Boolean(localState.hasLocalProfileChanges) || Boolean(localState.hasSavedLocalSpecs));

          if (localProfileWins) {
            resolvedSpecsWithoutBikes = rawLocalSpecs;
            resolvedUserProfile =
              Object.keys(localUserProfile).length > 0
                ? (localUserProfile as UserProfile)
                : isPlainObject(profileRow.profile) && Object.keys(profileRow.profile).length > 0
                  ? (profileRow.profile as UserProfile)
                  : undefined;
            resolvedRiderName =
              typeof resolvedUserProfile?.name === 'string' && resolvedUserProfile.name.trim().length > 0
                ? resolvedUserProfile.name.trim()
                : typeof rawLocalSpecs.riderName === 'string' && rawLocalSpecs.riderName.trim().length > 0
                  ? rawLocalSpecs.riderName.trim()
                  : typeof profileRow.rider_name === 'string' && profileRow.rider_name.trim().length > 0
                    ? profileRow.rider_name.trim()
                    : undefined;
            resolvedActiveTripId =
              localState.activeTripId && mergedTrips.some((t) => t.id === localState.activeTripId)
                ? localState.activeTripId
                : mergedTrips[0]?.id ?? '';
            resolvedActiveBikeId =
              typeof rawLocalSpecs.activeBikeId === 'string' &&
              mergedBikes.some((b) => b.id === rawLocalSpecs.activeBikeId)
                ? rawLocalSpecs.activeBikeId
                : mergedBikes[0]?.id ?? '';
            shouldPushProfile = true;
            resolvedProfileUpdatedAt = localProfileTs;
            stats.profileDirection = 'pushed';
          } else {
            const remoteSpecs: Record<string, any> = isPlainObject(profileRow.specs)
              ? { ...profileRow.specs }
              : {};
            delete remoteSpecs.bikes;
            resolvedSpecsWithoutBikes = remoteSpecs;
            resolvedUserProfile =
              isPlainObject(profileRow.profile) && Object.keys(profileRow.profile).length > 0
                ? (profileRow.profile as UserProfile)
                : undefined;
            resolvedRiderName =
              typeof profileRow.rider_name === 'string' && profileRow.rider_name.trim().length > 0
                ? profileRow.rider_name.trim()
                : typeof remoteSpecs.riderName === 'string' && remoteSpecs.riderName.trim().length > 0
                  ? remoteSpecs.riderName.trim()
                  : undefined;

            const remoteActiveTrip =
              typeof profileRow.active_trip_client_id === 'string'
                ? profileRow.active_trip_client_id.trim()
                : '';
            const localActiveTrip =
              typeof localState.activeTripId === 'string' ? localState.activeTripId.trim() : '';
            resolvedActiveTripId =
              remoteActiveTrip && mergedTrips.some((t) => t.id === remoteActiveTrip)
                ? remoteActiveTrip
                : localActiveTrip && mergedTrips.some((t) => t.id === localActiveTrip)
                  ? localActiveTrip
                  : mergedTrips[0]?.id ?? '';

            const remoteActiveBike =
              typeof profileRow.active_bike_client_id === 'string' &&
              profileRow.active_bike_client_id.trim().length > 0
                ? profileRow.active_bike_client_id.trim()
                : typeof remoteSpecs.activeBikeId === 'string'
                  ? remoteSpecs.activeBikeId.trim()
                  : '';
            resolvedActiveBikeId =
              remoteActiveBike && mergedBikes.some((b) => b.id === remoteActiveBike)
                ? remoteActiveBike
                : mergedBikes[0]?.id ?? '';

            resolvedProfileUpdatedAt = remoteProfileTs ?? localProfileTs;
            if (profileCmp === -1 || !localProfileTs) {
              stats.profileDirection = 'pulled';
            }
          }
        }

        const mergedRiderSpecs: RiderBikeSpecs = {
          ...resolvedSpecsWithoutBikes,
          ...(resolvedRiderName !== undefined ? { riderName: resolvedRiderName } : {}),
          activeBikeId: resolvedActiveBikeId,
          bikes: mergedBikes,
        } as RiderBikeSpecs;

        // 6. Commit ONLY local wins and explicit tombstones to Supabase
        if (shouldPushProfile) {
          const { error: profileUpsertErr } = await client.from('rider_profiles').upsert(
            {
              user_id: userId,
              schema_version: 2,
              rider_name: resolvedRiderName ?? null,
              active_trip_client_id: resolvedActiveTripId || null,
              active_bike_client_id: resolvedActiveBikeId || null,
              specs: {
                ...resolvedSpecsWithoutBikes,
                ...(resolvedRiderName !== undefined ? { riderName: resolvedRiderName } : {}),
                activeBikeId: resolvedActiveBikeId,
              },
              profile: resolvedUserProfile ?? {},
              client_updated_at: resolvedProfileUpdatedAt ?? now,
              updated_at: now,
            },
            { onConflict: 'user_id' }
          );
          if (profileUpsertErr) {
            if (isMissingSchemaObjectError(profileUpsertErr)) {
              return await reconcileLegacyFallback();
            }
            return { data: null, error: profileUpsertErr };
          }
        }

        if (bikesToUpsert.length > 0) {
          const { error: bikesUpsertErr } = await client
            .from('rider_bikes')
            .upsert(bikesToUpsert, { onConflict: 'user_id,client_id' });
          if (bikesUpsertErr) {
            if (isMissingSchemaObjectError(bikesUpsertErr)) {
              return await reconcileLegacyFallback();
            }
            return { data: null, error: bikesUpsertErr };
          }
        }

        if (bikesToSoftDelete.length > 0) {
          const results = await Promise.all(
            bikesToSoftDelete.map((item) =>
              client
                .from('rider_bikes')
                .update({
                  deleted_at: item.deletedAt,
                  client_updated_at: item.deletedAt,
                  updated_at: now,
                })
                .eq('user_id', userId)
                .eq('client_id', item.clientId)
            )
          );
          const delErr = results.find((r) => r.error)?.error;
          if (delErr) {
            return { data: null, error: delErr };
          }
        }

        if (tripsToUpsert.length > 0) {
          const { error: tripsUpsertErr } = await client
            .from('user_trips')
            .upsert(tripsToUpsert, { onConflict: 'user_id,client_id' });
          if (tripsUpsertErr) {
            if (isMissingSchemaObjectError(tripsUpsertErr)) {
              return await reconcileLegacyFallback();
            }
            return { data: null, error: tripsUpsertErr };
          }
        }

        if (tripsToSoftDelete.length > 0) {
          const results = await Promise.all(
            tripsToSoftDelete.map((item) =>
              client
                .from('user_trips')
                .update({
                  deleted_at: item.deletedAt,
                  client_updated_at: item.deletedAt,
                  updated_at: now,
                })
                .eq('user_id', userId)
                .eq('client_id', item.clientId)
            )
          );
          const delErr = results.find((r) => r.error)?.error;
          if (delErr) {
            return { data: null, error: delErr };
          }
        }

        const latestUpdatedAt = pickLatestIso([
          resolvedProfileUpdatedAt,
          profileRow?.updated_at,
          ...allRemoteBikeRows.map((r) => r?.updated_at),
          ...allRemoteTripRows.map((r) => r?.updated_at),
          ...(shouldPushProfile ||
          bikesToUpsert.length > 0 ||
          bikesToSoftDelete.length > 0 ||
          tripsToUpsert.length > 0 ||
          tripsToSoftDelete.length > 0
            ? [now]
            : []),
        ]);

        const appData: AppDataPayload = {
          trips: mergedTrips,
          riderSpecs: mergedRiderSpecs,
          activeTripId: resolvedActiveTripId,
          ...(latestUpdatedAt ? { updatedAt: latestUpdatedAt } : {}),
          ...(resolvedUserProfile ? { userProfile: resolvedUserProfile } : {}),
        };

        return {
          data: {
            app_data: appData,
            updated_at: latestUpdatedAt,
            profileUpdatedAt: resolvedProfileUpdatedAt,
            bikeUpdatedAt: nextBikeUpdatedAt,
            resolvedTripTombstones,
            resolvedBikeTombstones,
            stats,
          },
          error: null,
        };
      } catch (err) {
        return { data: null, error: err };
      }
    },
  };
}

const defaultClient = createCloudSyncClient(async () => {
  const { supabase } = await import('./supabase');
  return supabase as unknown as CloudSyncSupabaseClient;
});

/**
 * Loads user_state record from Supabase for the given user ID (v2 normalized tables with legacy fallback).
 */
export async function fetchCloudUserState(userId: string): Promise<CloudUserStateResult> {
  return defaultClient.fetchCloudUserState(userId);
}

/**
 * Saves or updates user state in Supabase (v2 normalized tables with legacy fallback).
 */
export async function saveCloudUserState(
  userId: string,
  payload: AppDataPayload
): Promise<{ error: any }> {
  return defaultClient.saveCloudUserState(userId, payload);
}

/**
 * Performs safe bidirectional per-row LWW + explicit-tombstone sync with Supabase.
 * Never infers remote deletions from trips/bikes absent in a stale browser tab.
 */
export async function syncCloudUserState(
  userId: string,
  localState: SyncLocalSnapshot
): Promise<CloudSyncReconcileResult> {
  return defaultClient.syncCloudUserState(userId, localState);
}
