// Shared FIT binary course extractor & Garmin Courses API 2.0 / Wahoo Routes API formatters.

const SEMICIRCLES_TO_DEG = 180 / 2147483648;
const INVALID_SINT32 = 0x7fffffff;
const INVALID_UINT32 = 0xffffffff;
const INVALID_UINT16 = 0xffff;

export const GARMIN_ACTIVITY_TYPES = new Set([
  'ROAD_CYCLING',
  'GRAVEL_CYCLING',
  'MOUNTAIN_BIKING',
  'RUNNING',
  'HIKING',
  'TRAIL_RUNNING',
  'OTHER',
] as const);

export type GarminActivityType =
  | 'ROAD_CYCLING'
  | 'GRAVEL_CYCLING'
  | 'MOUNTAIN_BIKING'
  | 'RUNNING'
  | 'HIKING'
  | 'TRAIL_RUNNING'
  | 'OTHER';

export const GARMIN_COURSE_POINT_TYPES = new Set([
  'GENERIC',
  'SUMMIT',
  'VALLEY',
  'WATER',
  'FOOD',
  'DANGER',
  'FIRST_AID',
  'HORS_CATEGORIE',
  'FOURTH_CATEGORY',
  'THIRD_CATEGORY',
  'SECOND_CATEGORY',
  'FIRST_CATEGORY',
  'SPRINT',
  'SEGMENT_START',
  'SEGMENT_END',
  'SHAPING',
  'CAMPSITE',
  'AID_STATION',
  'REST_AREA',
  'GENERAL_DISTANCE',
  'SERVICE',
  'ENERGY_GEL',
  'SPORTS_DRINK',
  'MILE_MARKER',
  'CHECKPOINT',
  'SHELTER',
  'MEETING_SPOT',
  'OVERLOOK',
  'TOILET',
  'SHOWER',
  'GEAR',
  'SHARP_CURVE',
  'STEEP_INCLINE',
  'TUNNEL',
  'BRIDGE',
  'OBSTACLE',
  'CROSSING',
  'STORE',
  'TRANSITION',
  'NAVAID',
  'TRANSPORT',
  'ALERT',
  'INFO',
] as const);

export interface GarminGeoPoint {
  latitude: number;
  longitude: number;
  elevation?: number;
  distance?: number;
  information?: {
    name: string;
    coursePointType: string;
    segmentUuid?: string;
  };
}

export interface GarminCoursePayload {
  courseName: string;
  description?: string;
  distance: number;
  elevationGain: number;
  elevationLoss: number;
  geoPoints: GarminGeoPoint[];
  activityType: GarminActivityType;
  speedMetersPerSecond?: number;
  coordinateSystem: 'WGS84';
}

export interface CourseRouteMeta {
  externalId?: string;
  description?: string;
  startLat?: number;
  startLng?: number;
  distanceMeters?: number;
  ascentMeters?: number;
  descentMeters?: number;
  speedMetersPerSecond?: number;
  activityType?: string;
}

export interface ExtractedFitCourse {
  courseName?: string;
  startLat?: number;
  startLng?: number;
  distanceMeters: number;
  elevationGainMeters: number;
  elevationLossMeters: number;
  speedMetersPerSecond?: number;
  trackPoints: Array<{
    latitude: number;
    longitude: number;
    elevation?: number;
    distance?: number;
  }>;
  infoPoints: GarminGeoPoint[];
}

function isValidLatLon(lat: number, lon: number): boolean {
  return (
    Number.isFinite(lat) &&
    Number.isFinite(lon) &&
    lat >= -90 &&
    lat <= 90 &&
    lon >= -180 &&
    lon <= 180
  );
}

function readUint16(view: DataView, offset: number, littleEndian: boolean): number {
  return view.getUint16(offset, littleEndian);
}

function readUint32(view: DataView, offset: number, littleEndian: boolean): number {
  return view.getUint32(offset, littleEndian);
}

function readSint32(view: DataView, offset: number, littleEndian: boolean): number {
  return view.getInt32(offset, littleEndian);
}

function readFixedUtf8(bytes: Uint8Array, start: number, size: number): string {
  let end = start + size;
  for (let i = start; i < start + size; i++) {
    if (bytes[i] === 0) {
      end = i;
      break;
    }
  }
  return new TextDecoder('utf-8', { fatal: false }).decode(bytes.subarray(start, end)).trim();
}

/**
 * Maps Garmin FIT course_point enum values to Garmin Courses API 2.0 CoursePointType strings.
 * Returns null for turn navigation types (left/right/straight), because Garmin Connect
 * calculates turn navigations automatically and does not accept them via Courses API.
 */
export function mapFitCoursePointEnumToGarminType(fitType: number): string | null {
  switch (fitType) {
    case 0:
      return 'GENERIC';
    case 1:
      return 'SUMMIT';
    case 2:
      return 'VALLEY';
    case 3:
      return 'WATER';
    case 4:
      return 'FOOD';
    case 5:
      return 'DANGER';
    case 8:
      return 'FIRST_AID';
    case 9:
      return 'FOURTH_CATEGORY';
    case 10:
      return 'FOOD'; // Cadence fitExporter uses 10 for food/fueling
    case 11:
      return 'WATER'; // Cadence fitExporter uses 11 for water/hydration
    case 12:
      return 'THIRD_CATEGORY';
    case 13:
      return 'SECOND_CATEGORY';
    case 14:
      return 'SERVICE';
    case 15:
      return 'FIRST_CATEGORY';
    case 16:
      return 'HORS_CATEGORIE';
    case 17:
      return 'SPRINT';
    case 27:
      return 'FOURTH_CATEGORY';
    case 28:
      return 'THIRD_CATEGORY';
    case 29:
      return 'SECOND_CATEGORY';
    case 30:
      return 'FIRST_CATEGORY';
    case 31:
      return 'HORS_CATEGORIE';
    // Turn cues (6=left, 7=right, 19..23=slight/sharp/straight) are skipped for Garmin Courses API
    default:
      return null;
  }
}

interface FitFieldDef {
  num: number;
  size: number;
  baseType: number;
}

interface FitLocalDef {
  globalMsgNum: number;
  littleEndian: boolean;
  fields: FitFieldDef[];
  devBytes: number;
}

/**
 * Parses a binary `.FIT` course file (like the ones produced by Cadence's web & iOS fitExporter)
 * into track geo-points, informational course points, and summary metrics.
 */
export function extractCourseFromFitBytes(bytes: Uint8Array): ExtractedFitCourse {
  const result: ExtractedFitCourse = {
    distanceMeters: 0,
    elevationGainMeters: 0,
    elevationLossMeters: 0,
    trackPoints: [],
    infoPoints: [],
  };

  if (bytes.length < 16) return result;
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  const headerSize = bytes[0];
  if (headerSize < 12 || headerSize + 2 > bytes.length) return result;

  const dataSize = view.getUint32(4, true);
  const dataEnd = Math.min(bytes.length - 2, headerSize + dataSize);
  let pos = headerSize;

  const localDefs = new Map<number, FitLocalDef>();
  let lapDistanceM = 0;
  let lapElapsedSec = 0;
  let lapStartLat: number | undefined;
  let lapStartLng: number | undefined;

  while (pos < dataEnd) {
    const headerByte = bytes[pos++];
    const isCompressed = (headerByte & 0x80) !== 0;

    if (!isCompressed && (headerByte & 0x40) !== 0) {
      // Definition message
      const hasDevFields = (headerByte & 0x20) !== 0;
      const localNum = headerByte & 0x0f;
      if (pos + 5 > dataEnd) break;
      pos += 1; // reserved
      const arch = bytes[pos++];
      const littleEndian = arch === 0;
      const globalMsgNum = readUint16(view, pos, littleEndian);
      pos += 2;
      const numFields = bytes[pos++];
      if (pos + numFields * 3 > dataEnd) break;

      const fields: FitFieldDef[] = [];
      for (let i = 0; i < numFields; i++) {
        fields.push({
          num: bytes[pos++],
          size: bytes[pos++],
          baseType: bytes[pos++],
        });
      }

      let devBytes = 0;
      if (hasDevFields) {
        if (pos >= dataEnd) break;
        const numDev = bytes[pos++];
        if (pos + numDev * 3 > dataEnd) break;
        for (let i = 0; i < numDev; i++) {
          pos += 1; // field_num
          devBytes += bytes[pos++]; // size
          pos += 1; // dev_data_index
        }
      }

      localDefs.set(localNum, { globalMsgNum, littleEndian, fields, devBytes });
      continue;
    }

    // Data message (normal or compressed timestamp)
    const localNum = isCompressed ? (headerByte >> 5) & 0x03 : headerByte & 0x0f;
    const def = localDefs.get(localNum);
    if (!def) break;

    const recordSize = def.fields.reduce((acc, f) => acc + f.size, 0) + def.devBytes;
    if (pos + recordSize > dataEnd) break;

    let fieldOffset = pos;

    if (def.globalMsgNum === 31) {
      // course
      for (const f of def.fields) {
        if (f.num === 5 && f.size > 0) {
          const name = readFixedUtf8(bytes, fieldOffset, f.size);
          if (name) result.courseName = name;
        }
        fieldOffset += f.size;
      }
    } else if (def.globalMsgNum === 19) {
      // lap
      for (const f of def.fields) {
        if (f.num === 3 && f.size === 4) {
          const raw = readSint32(view, fieldOffset, def.littleEndian);
          if (raw !== INVALID_SINT32) lapStartLat = raw * SEMICIRCLES_TO_DEG;
        } else if (f.num === 4 && f.size === 4) {
          const raw = readSint32(view, fieldOffset, def.littleEndian);
          if (raw !== INVALID_SINT32) lapStartLng = raw * SEMICIRCLES_TO_DEG;
        } else if (f.num === 7 && f.size === 4) {
          const raw = readUint32(view, fieldOffset, def.littleEndian);
          if (raw !== INVALID_UINT32 && raw > 0) lapElapsedSec = raw / 1000;
        } else if (f.num === 9 && f.size === 4) {
          const raw = readUint32(view, fieldOffset, def.littleEndian);
          if (raw !== INVALID_UINT32 && raw > 0) lapDistanceM = raw / 100;
        }
        fieldOffset += f.size;
      }
    } else if (def.globalMsgNum === 20) {
      // record
      let lat: number | undefined;
      let lon: number | undefined;
      let ele: number | undefined;
      let dist: number | undefined;
      for (const f of def.fields) {
        if (f.num === 0 && f.size === 4) {
          const raw = readSint32(view, fieldOffset, def.littleEndian);
          if (raw !== INVALID_SINT32) lat = raw * SEMICIRCLES_TO_DEG;
        } else if (f.num === 1 && f.size === 4) {
          const raw = readSint32(view, fieldOffset, def.littleEndian);
          if (raw !== INVALID_SINT32) lon = raw * SEMICIRCLES_TO_DEG;
        } else if (f.num === 2 && f.size === 2) {
          const raw = readUint16(view, fieldOffset, def.littleEndian);
          if (raw !== INVALID_UINT16) ele = raw / 5 - 500;
        } else if (f.num === 78 && f.size === 4) {
          // enhanced_altitude
          const raw = readUint32(view, fieldOffset, def.littleEndian);
          if (raw !== INVALID_UINT32) ele = raw / 5 - 500;
        } else if (f.num === 5 && f.size === 4) {
          const raw = readUint32(view, fieldOffset, def.littleEndian);
          if (raw !== INVALID_UINT32) dist = raw / 100;
        }
        fieldOffset += f.size;
      }
      if (lat !== undefined && lon !== undefined && isValidLatLon(lat, lon)) {
        result.trackPoints.push({
          latitude: Number(lat.toFixed(6)),
          longitude: Number(lon.toFixed(6)),
          ...(ele !== undefined && Number.isFinite(ele) ? { elevation: Number(ele.toFixed(1)) } : {}),
          ...(dist !== undefined && Number.isFinite(dist) ? { distance: Number(dist.toFixed(2)) } : {}),
        });
      }
    } else if (def.globalMsgNum === 32) {
      // course_point
      let lat: number | undefined;
      let lon: number | undefined;
      let dist: number | undefined;
      let fitType = 0;
      let name = '';
      for (const f of def.fields) {
        if (f.num === 2 && f.size === 4) {
          const raw = readSint32(view, fieldOffset, def.littleEndian);
          if (raw !== INVALID_SINT32) lat = raw * SEMICIRCLES_TO_DEG;
        } else if (f.num === 3 && f.size === 4) {
          const raw = readSint32(view, fieldOffset, def.littleEndian);
          if (raw !== INVALID_SINT32) lon = raw * SEMICIRCLES_TO_DEG;
        } else if (f.num === 4 && f.size === 4) {
          const raw = readUint32(view, fieldOffset, def.littleEndian);
          if (raw !== INVALID_UINT32) dist = raw / 100;
        } else if (f.num === 5 && f.size === 1) {
          fitType = bytes[fieldOffset];
        } else if (f.num === 6 && f.size > 0) {
          name = readFixedUtf8(bytes, fieldOffset, f.size);
        }
        fieldOffset += f.size;
      }
      const garminType = mapFitCoursePointEnumToGarminType(fitType);
      if (
        garminType &&
        name &&
        lat !== undefined &&
        lon !== undefined &&
        isValidLatLon(lat, lon)
      ) {
        result.infoPoints.push({
          latitude: Number(lat.toFixed(6)),
          longitude: Number(lon.toFixed(6)),
          ...(dist !== undefined && Number.isFinite(dist) ? { distance: Number(dist.toFixed(2)) } : {}),
          information: {
            name: name.slice(0, 32),
            coursePointType: garminType,
          },
        });
      }
    }

    pos += recordSize;
  }

  // Derive start coords, total distance, gain/loss, and speed
  if (result.trackPoints.length > 0) {
    result.startLat = result.trackPoints[0].latitude;
    result.startLng = result.trackPoints[0].longitude;
    const lastDist = result.trackPoints[result.trackPoints.length - 1].distance ?? 0;
    result.distanceMeters = Math.max(lapDistanceM, lastDist);

    let gain = 0;
    let loss = 0;
    let prevEle: number | undefined;
    for (const pt of result.trackPoints) {
      if (pt.elevation !== undefined) {
        if (prevEle !== undefined) {
          const delta = pt.elevation - prevEle;
          if (delta > 0) gain += delta;
          else if (delta < 0) loss += -delta;
        }
        prevEle = pt.elevation;
      }
    }
    result.elevationGainMeters = Number(gain.toFixed(1));
    result.elevationLossMeters = Number(loss.toFixed(1));
  } else {
    result.startLat = lapStartLat;
    result.startLng = lapStartLng;
    result.distanceMeters = lapDistanceM;
  }

  if (result.distanceMeters > 0 && lapElapsedSec > 0) {
    result.speedMetersPerSecond = Number((result.distanceMeters / lapElapsedSec).toFixed(2));
  }

  return result;
}

/**
 * Downsamples a track polyline cleanly to stay under Garmin Courses API's ~10,000 geoPoint limit
 * while always preserving start and end points.
 */
export function downsampleGarminTrackPoints(
  points: GarminGeoPoint[],
  maxTrackPoints = 9000
): GarminGeoPoint[] {
  if (points.length <= maxTrackPoints) return points;
  const out: GarminGeoPoint[] = [];
  const lastIdx = points.length - 1;
  const step = lastIdx / (maxTrackPoints - 1);
  for (let i = 0; i < maxTrackPoints - 1; i++) {
    out.push(points[Math.round(i * step)]);
  }
  out.push(points[lastIdx]);
  return out;
}

function normalizeGarminActivityType(raw: unknown): GarminActivityType {
  if (typeof raw === 'string') {
    const upper = raw.trim().toUpperCase() as GarminActivityType;
    if (GARMIN_ACTIVITY_TYPES.has(upper)) {
      return upper;
    }
  }
  return 'ROAD_CYCLING';
}

function sanitizeGeoPoint(raw: unknown): GarminGeoPoint | null {
  if (!raw || typeof raw !== 'object') return null;
  const obj = raw as Record<string, unknown>;
  const lat = Number(obj.latitude);
  const lon = Number(obj.longitude);
  if (!isValidLatLon(lat, lon)) return null;

  const pt: GarminGeoPoint = {
    latitude: Number(lat.toFixed(6)),
    longitude: Number(lon.toFixed(6)),
  };

  if (obj.elevation !== undefined && obj.elevation !== null) {
    const ele = Number(obj.elevation);
    if (Number.isFinite(ele)) pt.elevation = Number(ele.toFixed(1));
  }

  if (obj.distance !== undefined && obj.distance !== null) {
    const dist = Number(obj.distance);
    if (Number.isFinite(dist) && dist >= 0) pt.distance = Number(dist.toFixed(2));
  }

  if (obj.information && typeof obj.information === 'object') {
    const info = obj.information as Record<string, unknown>;
    const infoName = String(info.name || '').trim().slice(0, 32);
    const rawType = String(info.coursePointType || 'GENERIC').trim().toUpperCase();
    const coursePointType = GARMIN_COURSE_POINT_TYPES.has(
      rawType as typeof GARMIN_COURSE_POINT_TYPES extends Set<infer T> ? T : never
    )
      ? rawType
      : 'GENERIC';
    if (infoName) {
      pt.information = { name: infoName, coursePointType };
    }
  }

  return pt;
}

/**
 * Builds a strict Garmin Courses API 2.0 `CourseDetails` JSON object.
 * Uses explicit client-supplied `garminCourse` if valid, otherwise extracts cleanly from `.FIT` bytes.
 */
export function buildGarminCoursePayload(params: {
  courseName: string;
  fitBytes: Uint8Array;
  routeMeta?: CourseRouteMeta;
  clientCourse?: Record<string, unknown> | null;
}): { ok: true; payload: GarminCoursePayload } | { ok: false; reason: string } {
  const { courseName, fitBytes, routeMeta, clientCourse } = params;
  const cleanName = courseName.trim().slice(0, 80) || 'Cadence Route';

  // Prefer explicit client course payload when it contains valid geoPoints
  if (clientCourse && Array.isArray(clientCourse.geoPoints) && clientCourse.geoPoints.length >= 2) {
    const trackPoints: GarminGeoPoint[] = [];
    const infoPoints: GarminGeoPoint[] = [];
    for (const rawPt of clientCourse.geoPoints) {
      const sanitized = sanitizeGeoPoint(rawPt);
      if (!sanitized) continue;
      if (sanitized.information) {
        infoPoints.push(sanitized);
      } else {
        trackPoints.push(sanitized);
      }
    }

    if (trackPoints.length >= 2) {
      const sampledTrack = downsampleGarminTrackPoints(trackPoints, 9000);
      const limitedInfo = infoPoints.slice(0, 200);
      const distance = Number(clientCourse.distance);
      const elevationGain = Number(clientCourse.elevationGain);
      const elevationLoss = Number(clientCourse.elevationLoss);
      const speed = Number(clientCourse.speedMetersPerSecond);
      const description =
        typeof clientCourse.description === 'string' && clientCourse.description.trim()
          ? clientCourse.description.trim().slice(0, 250)
          : undefined;

      return {
        ok: true,
        payload: {
          courseName: String(clientCourse.courseName || cleanName).trim().slice(0, 80) || cleanName,
          ...(description ? { description } : {}),
          distance: Number.isFinite(distance) && distance > 0 ? Number(distance.toFixed(2)) : 1000,
          elevationGain:
            Number.isFinite(elevationGain) && elevationGain >= 0
              ? Number(elevationGain.toFixed(2))
              : 0,
          elevationLoss:
            Number.isFinite(elevationLoss) && elevationLoss >= 0
              ? Number(elevationLoss.toFixed(2))
              : 0,
          geoPoints: [...sampledTrack, ...limitedInfo],
          activityType: normalizeGarminActivityType(clientCourse.activityType ?? routeMeta?.activityType),
          ...(Number.isFinite(speed) && speed > 0 ? { speedMetersPerSecond: Number(speed.toFixed(2)) } : {}),
          coordinateSystem: 'WGS84',
        },
      };
    }
  }

  // Fallback: decode directly from the binary .FIT course (enables iOS & legacy clients automatically)
  const extracted = extractCourseFromFitBytes(fitBytes);
  if (extracted.trackPoints.length < 2) {
    return { ok: false, reason: 'missing_course_geopoints' };
  }

  const sampledTrack = downsampleGarminTrackPoints(extracted.trackPoints, 9000);
  const limitedInfo = extracted.infoPoints.slice(0, 200);
  const distance =
    typeof routeMeta?.distanceMeters === 'number' &&
    Number.isFinite(routeMeta.distanceMeters) &&
    routeMeta.distanceMeters > 0
      ? routeMeta.distanceMeters
      : extracted.distanceMeters > 0
      ? extracted.distanceMeters
      : 1000;

  const elevationGain =
    typeof routeMeta?.ascentMeters === 'number' &&
    Number.isFinite(routeMeta.ascentMeters) &&
    routeMeta.ascentMeters >= 0
      ? routeMeta.ascentMeters
      : extracted.elevationGainMeters;

  const elevationLoss =
    typeof routeMeta?.descentMeters === 'number' &&
    Number.isFinite(routeMeta.descentMeters) &&
    routeMeta.descentMeters >= 0
      ? routeMeta.descentMeters
      : extracted.elevationLossMeters;

  const speed =
    typeof routeMeta?.speedMetersPerSecond === 'number' &&
    Number.isFinite(routeMeta.speedMetersPerSecond) &&
    routeMeta.speedMetersPerSecond > 0
      ? routeMeta.speedMetersPerSecond
      : extracted.speedMetersPerSecond;

  const description =
    typeof routeMeta?.description === 'string' && routeMeta.description.trim()
      ? routeMeta.description.trim().slice(0, 250)
      : undefined;

  return {
    ok: true,
    payload: {
      courseName: cleanName,
      ...(description ? { description } : {}),
      distance: Number(distance.toFixed(2)),
      elevationGain: Number(Math.max(0, elevationGain).toFixed(2)),
      elevationLoss: Number(Math.max(0, elevationLoss).toFixed(2)),
      geoPoints: [...sampledTrack, ...limitedInfo],
      activityType: normalizeGarminActivityType(routeMeta?.activityType),
      ...(speed && speed > 0 ? { speedMetersPerSecond: Number(speed.toFixed(2)) } : {}),
      coordinateSystem: 'WGS84',
    },
  };
}

/**
 * Builds the `application/x-www-form-urlencoded` body required by Wahoo `POST /v1/routes`.
 */
export function buildWahooRouteParams(params: {
  courseName: string;
  fileName: string;
  fitBase64: string;
  fitBytes: Uint8Array;
  routeMeta?: CourseRouteMeta;
  nowIso?: string;
}): { ok: true; body: URLSearchParams } | { ok: false; reason: string } {
  const { courseName, fileName, fitBase64, fitBytes, routeMeta, nowIso } = params;
  const extracted = extractCourseFromFitBytes(fitBytes);

  const startLat =
    typeof routeMeta?.startLat === 'number' && Number.isFinite(routeMeta.startLat)
      ? routeMeta.startLat
      : extracted.startLat;
  const startLng =
    typeof routeMeta?.startLng === 'number' && Number.isFinite(routeMeta.startLng)
      ? routeMeta.startLng
      : extracted.startLng;

  if (startLat === undefined || startLng === undefined || !isValidLatLon(startLat, startLng)) {
    return { ok: false, reason: 'missing_route_start_coords' };
  }

  const distanceM =
    typeof routeMeta?.distanceMeters === 'number' &&
    Number.isFinite(routeMeta.distanceMeters) &&
    routeMeta.distanceMeters > 0
      ? routeMeta.distanceMeters
      : extracted.distanceMeters > 0
      ? extracted.distanceMeters
      : 1000;

  const ascentM =
    typeof routeMeta?.ascentMeters === 'number' &&
    Number.isFinite(routeMeta.ascentMeters) &&
    routeMeta.ascentMeters >= 0
      ? routeMeta.ascentMeters
      : extracted.elevationGainMeters;

  const descentM =
    typeof routeMeta?.descentMeters === 'number' &&
    Number.isFinite(routeMeta.descentMeters) &&
    routeMeta.descentMeters >= 0
      ? routeMeta.descentMeters
      : extracted.elevationLossMeters;

  const cleanExternalBase = String(routeMeta?.externalId || fileName.replace(/\.fit$/i, ''))
    .replace(/[^a-zA-Z0-9._-]+/g, '-')
    .replace(/^-+|-+$/g, '')
    .slice(0, 48);
  const timestampSuffix = Date.now().toString(36);
  const externalId = `cadence-${cleanExternalBase || 'route'}-${timestampSuffix}`;
  const updatedAt = nowIso || new Date().toISOString();
  const normalizedB64 = fitBase64.replace(/\s+/g, '');

  const form = new URLSearchParams();
  form.set('route[file]', `data:application/vnd.fit;base64,${normalizedB64}`);
  form.set('route[filename]', fileName);
  form.set('route[external_id]', externalId);
  form.set('route[provider_updated_at]', updatedAt);
  form.set('route[name]', courseName.trim().slice(0, 80) || 'Cadence Route');
  if (routeMeta?.description && routeMeta.description.trim()) {
    form.set('route[description]', routeMeta.description.trim().slice(0, 250));
  }
  form.set('route[workout_type_family_id]', '0'); // 0 = Biking in Wahoo taxonomy
  form.set('route[start_lat]', startLat.toFixed(6));
  form.set('route[start_lng]', startLng.toFixed(6));
  form.set('route[distance]', distanceM.toFixed(1));
  form.set('route[ascent]', Math.max(0, ascentM).toFixed(1));
  form.set('route[descent]', Math.max(0, descentM).toFixed(1));

  return { ok: true, body: form };
}
