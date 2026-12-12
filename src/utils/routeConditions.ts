import type { PhysicsCalculationResult } from '../types/trip';
import type { Language } from '../context/LanguageContext';

export type RouteSectorWindCategory =
  | 'headwind'
  | 'cross-headwind'
  | 'crosswind'
  | 'cross-tailwind'
  | 'tailwind'
  | 'calm';

export type RouteShapeKind = 'out-and-back' | 'loop' | 'point-to-point';
export type ToughestStretchPhase = 'first-half' | 'second-half' | 'mid-ride' | 'most-of-ride';
export type WindTerrainAlertSeverity = 'none' | 'notable' | 'heavy';

export interface CalmerWindowHint {
  shiftHours: number;
  recommendedDepartureHHMM: string;
  windDropKmH: number;
  avgWindNowKmH: number;
  avgWindAltKmH: number;
}

export interface ToughestStretchSummary {
  startKm: number;
  endKm: number;
  distanceKm: number;
  phase: ToughestStretchPhase;
  elevationGainM: number;
  avgGradePct: number;
  avgHeadwindKmH: number;
  estimatedSpeedKmH: number;
  speedDropKmH: number;
  extraMinutes: number;
  hasStackedClimbAndWind: boolean;
  hasReliefLater: boolean;
  reliefSpeedKmH?: number;
  severity: WindTerrainAlertSeverity;
}

export interface RouteConditionsSummary {
  estimatedTotalMovingMin: number;
  plannedTotalMovingMin: number;
  netTimeDeltaMin: number;
  estimatedAvgSpeedKmH: number;
  routeShape: RouteShapeKind;
  toughestStretch?: ToughestStretchSummary;
  calmerWindowHint?: CalmerWindowHint;
}

export interface WindTerrainAlertCopy {
  headline: string;
  shortTitle: string;
  detail: string;
  pacingTip: string;
  calmerWindowNote?: string;
  estimationNote: string;
}

export interface SectorConditionInput {
  startKm: number;
  endKm: number;
  distanceKm: number;
  windSpeedKmH: number;
  effectiveHeadwindKmH: number;
  gradePct?: number;
  elevationGainM?: number;
  estimatedSpeedKmH?: number;
  estimatedDurationMin?: number;
  effectiveSpeedKmH: number;
  durationMin: number;
}

/**
 * Normalizes any angle in degrees into signed [-180, +180].
 * 0° = direct headwind, ±90° = pure crosswind, ±180° = direct tailwind.
 */
export function normalizeSignedAngleDeg(deg: number): number {
  let a = ((deg % 360) + 360) % 360;
  if (a > 180) a -= 360;
  return Number(a.toFixed(1));
}

/**
 * Classifies sector wind relative to rider heading.
 */
export function classifySectorWind(
  windSpeedKmH: number,
  relativeAngleDeg: number
): RouteSectorWindCategory {
  if (!Number.isFinite(windSpeedKmH) || windSpeedKmH < 6) return 'calm';
  const absAngle = Math.abs(normalizeSignedAngleDeg(relativeAngleDeg));
  if (absAngle <= 35) return 'headwind';
  if (absAngle <= 70) return 'cross-headwind';
  if (absAngle <= 110) return 'crosswind';
  if (absAngle <= 145) return 'cross-tailwind';
  return 'tailwind';
}

function resolveStretchPhase(
  startKm: number,
  endKm: number,
  totalKm: number
): ToughestStretchPhase {
  const safeTotal = Math.max(1, totalKm);
  const share = (endKm - startKm) / safeTotal;
  if (share >= 0.72) return 'most-of-ride';
  const midFrac = ((startKm + endKm) * 0.5) / safeTotal;
  if (midFrac <= 0.42 || (startKm <= safeTotal * 0.15 && endKm <= safeTotal * 0.62)) {
    return 'first-half';
  }
  if (midFrac >= 0.58 || (endKm >= safeTotal * 0.85 && startKm >= safeTotal * 0.38)) {
    return 'second-half';
  }
  return 'mid-ride';
}

/**
 * Summarizes sector-by-sector realistic ride duration, average speed, and the single
 * highest-impact contiguous stretch where headwind and/or climbing stack up.
 */
export function summarizeRouteConditions(
  sectors: SectorConditionInput[],
  targetSpeedKmH: number,
  routeShape: RouteShapeKind,
  calmerWindowHint?: CalmerWindowHint
): RouteConditionsSummary {
  const safeTarget = Math.max(8, Number.isFinite(targetSpeedKmH) ? targetSpeedKmH : 24);
  if (!sectors.length) {
    return {
      estimatedTotalMovingMin: 0,
      plannedTotalMovingMin: 0,
      netTimeDeltaMin: 0,
      estimatedAvgSpeedKmH: safeTarget,
      routeShape,
    };
  }

  const totalDistKm = Math.max(
    0.5,
    sectors.reduce((sum, s) => sum + Math.max(0, s.distanceKm), 0)
  );

  const sectorEstMin = (s: SectorConditionInput): number => {
    if (typeof s.estimatedDurationMin === 'number' && s.estimatedDurationMin > 0) {
      return s.estimatedDurationMin;
    }
    const spd =
      typeof s.estimatedSpeedKmH === 'number' && s.estimatedSpeedKmH > 0
        ? s.estimatedSpeedKmH
        : s.effectiveSpeedKmH;
    return Math.max(1, Math.round((s.distanceKm / Math.max(6, spd)) * 60));
  };

  const sectorEstSpeed = (s: SectorConditionInput): number =>
    typeof s.estimatedSpeedKmH === 'number' && s.estimatedSpeedKmH > 0
      ? s.estimatedSpeedKmH
      : Math.max(6, s.effectiveSpeedKmH);

  const estimatedTotalMovingMin = Math.max(
    1,
    Math.round(sectors.reduce((sum, s) => sum + sectorEstMin(s), 0))
  );
  const plannedTotalMovingMin = Math.max(1, Math.round((totalDistKm / safeTarget) * 60));
  const netTimeDeltaMin = estimatedTotalMovingMin - plannedTotalMovingMin;
  const estimatedAvgSpeedKmH = Number(
    (totalDistKm / Math.max(0.05, estimatedTotalMovingMin / 60)).toFixed(1)
  );

  // Identify contiguous "tough" stretches where headwind, climbing+headwind, or meaningful slowdown occurs
  const isToughSector = (s: SectorConditionInput): boolean => {
    const grade = s.gradePct ?? 0;
    const spd = sectorEstSpeed(s);
    const speedDrop = safeTarget - spd;
    return (
      s.effectiveHeadwindKmH >= 8 ||
      (grade >= 0.35 && s.effectiveHeadwindKmH >= 4) ||
      (speedDrop >= 2.5 && (s.effectiveHeadwindKmH >= 3 || grade >= 0.4))
    );
  };

  const runs: Array<{ startIdx: number; endIdx: number }> = [];
  let runStart = -1;
  for (let i = 0; i < sectors.length; i++) {
    if (isToughSector(sectors[i])) {
      if (runStart === -1) runStart = i;
    } else if (runStart !== -1) {
      runs.push({ startIdx: runStart, endIdx: i - 1 });
      runStart = -1;
    }
  }
  if (runStart !== -1) {
    runs.push({ startIdx: runStart, endIdx: sectors.length - 1 });
  }

  let bestStretch: ToughestStretchSummary | undefined;
  let bestScore = 0;

  for (const run of runs) {
    const slice = sectors.slice(run.startIdx, run.endIdx + 1);
    const distKm = Number(
      slice.reduce((sum, s) => sum + Math.max(0, s.distanceKm), 0).toFixed(1)
    );
    if (distKm < 3) continue;

    const estMin = slice.reduce((sum, s) => sum + sectorEstMin(s), 0);
    const plannedMin = (distKm / safeTarget) * 60;
    const extraMinutes = Math.max(0, Math.round(estMin - plannedMin));
    const estSpeed = Number((distKm / Math.max(0.05, estMin / 60)).toFixed(1));
    const speedDropKmH = Number(Math.max(0, safeTarget - estSpeed).toFixed(1));

    const avgHeadwindKmH = Number(
      (
        slice.reduce((sum, s) => sum + s.effectiveHeadwindKmH * s.distanceKm, 0) /
        Math.max(0.1, distKm)
      ).toFixed(1)
    );
    const avgGradePct = Number(
      (
        slice.reduce((sum, s) => sum + (s.gradePct ?? 0) * s.distanceKm, 0) /
        Math.max(0.1, distKm)
      ).toFixed(1)
    );
    const elevationGainM = Math.round(
      slice.reduce((sum, s) => {
        if (typeof s.elevationGainM === 'number' && s.elevationGainM >= 0) {
          return sum + s.elevationGainM;
        }
        return sum + Math.max(0, ((s.gradePct ?? 0) / 100) * s.distanceKm * 1000);
      }, 0)
    );

    const hasStackedClimbAndWind =
      avgHeadwindKmH >= 9 && (elevationGainM >= 60 || avgGradePct >= 0.35);

    let severity: WindTerrainAlertSeverity = 'none';
    if (
      (speedDropKmH >= 5 && distKm >= 8) ||
      (hasStackedClimbAndWind && speedDropKmH >= 3.5 && extraMinutes >= 7) ||
      (avgHeadwindKmH >= 20 && distKm >= 10)
    ) {
      severity = 'heavy';
    } else if (
      (speedDropKmH >= 3 && extraMinutes >= 5 && distKm >= 6) ||
      (hasStackedClimbAndWind && speedDropKmH >= 2.5 && extraMinutes >= 4) ||
      (avgHeadwindKmH >= 14 && distKm >= 10 && extraMinutes >= 4)
    ) {
      severity = 'notable';
    }

    // Check whether the remaining part of the ride offers tailwind / downhill relief
    const afterSlice = sectors.slice(run.endIdx + 1);
    let hasReliefLater = false;
    let reliefSpeedKmH: number | undefined;
    if (afterSlice.length > 0) {
      const afterDist = afterSlice.reduce((sum, s) => sum + s.distanceKm, 0);
      const afterMin = afterSlice.reduce((sum, s) => sum + sectorEstMin(s), 0);
      const afterAvgHead =
        afterSlice.reduce((sum, s) => sum + s.effectiveHeadwindKmH * s.distanceKm, 0) /
        Math.max(0.1, afterDist);
      const afterSpeed = Number((afterDist / Math.max(0.05, afterMin / 60)).toFixed(1));
      if (afterDist >= Math.max(4, totalDistKm * 0.2) && (afterAvgHead <= -6 || afterSpeed >= safeTarget + 1.5)) {
        hasReliefLater = true;
        reliefSpeedKmH = afterSpeed;
      }
    }

    const score =
      extraMinutes * 2 +
      speedDropKmH * 3 +
      (hasStackedClimbAndWind ? 15 : 0) +
      (severity === 'heavy' ? 20 : severity === 'notable' ? 8 : 0);

    if (score > bestScore) {
      bestScore = score;
      bestStretch = {
        startKm: slice[0].startKm,
        endKm: slice[slice.length - 1].endKm,
        distanceKm: distKm,
        phase: resolveStretchPhase(slice[0].startKm, slice[slice.length - 1].endKm, totalDistKm),
        elevationGainM,
        avgGradePct,
        avgHeadwindKmH,
        estimatedSpeedKmH: estSpeed,
        speedDropKmH,
        extraMinutes,
        hasStackedClimbAndWind,
        hasReliefLater,
        reliefSpeedKmH,
        severity,
      };
    }
  }

  return {
    estimatedTotalMovingMin,
    plannedTotalMovingMin,
    netTimeDeltaMin,
    estimatedAvgSpeedKmH,
    routeShape,
    toughestStretch: bestStretch,
    calmerWindowHint,
  };
}

/**
 * Generates plain-English / natural French alert copy for a notable or heavy wind+terrain stretch.
 */
export function buildWindTerrainAlertCopy(
  summary: RouteConditionsSummary | null | undefined,
  targetSpeedKmH: number,
  lang: Language
): WindTerrainAlertCopy | null {
  const stretch = summary?.toughestStretch;
  if (!summary || !stretch || stretch.severity === 'none') return null;

  const isFr = lang === 'fr';
  const safeTarget = Math.round(Math.max(8, targetSpeedKmH || 25));
  const estLow = Math.max(6, Math.floor(stretch.estimatedSpeedKmH - 1));
  const estHigh = Math.max(estLow + 1, Math.ceil(stretch.estimatedSpeedKmH + 1));
  const speedRange = `${estLow}–${estHigh} km/h`;
  const hw = Math.round(Math.max(0, stretch.avgHeadwindKmH));
  const distRounded = Math.round(stretch.distanceKm);
  const startRounded = Math.round(stretch.startKm);
  const endRounded = Math.round(stretch.endKm);
  const elev = Math.round(stretch.elevationGainM);
  const netDelta = summary.netTimeDeltaMin;

  const phaseLabelEn =
    stretch.phase === 'first-half'
      ? `first ${distRounded} km`
      : stretch.phase === 'second-half'
      ? `final ${distRounded} km`
      : stretch.phase === 'most-of-ride'
      ? `most of your ride (${distRounded} km)`
      : `km ${startRounded}–${endRounded}`;

  const phaseLabelFr =
    stretch.phase === 'first-half'
      ? `${distRounded} premiers km`
      : stretch.phase === 'second-half'
      ? `${distRounded} derniers km`
      : stretch.phase === 'most-of-ride'
      ? `la majorité du parcours (${distRounded} km)`
      : `km ${startRounded}–${endRounded}`;

  let headline: string;
  let shortTitle: string;

  if (stretch.hasStackedClimbAndWind) {
    if (stretch.phase === 'first-half') {
      headline = isFr
        ? 'Début exigeant : côtes face au vent.'
        : 'Tough first half: climbing into headwind.';
      shortTitle = isFr
        ? `Première moitié : +${elev} m face à ${hw} km/h de vent`
        : `First half: +${elev} m climb into ${hw} km/h headwind`;
    } else if (stretch.phase === 'second-half') {
      headline = isFr
        ? 'Garde des forces pour le retour face au vent.'
        : 'Save legs for the windy climb home.';
      shortTitle = isFr
        ? `Retour : +${elev} m face à ${hw} km/h de vent`
        : `Return leg: +${elev} m climb into ${hw} km/h headwind`;
    } else {
      headline = isFr
        ? 'Côtes et vent de face cumulés.'
        : 'Heads up: climbing into a headwind.';
      shortTitle = isFr
        ? `${phaseLabelFr} : +${elev} m face à ${hw} km/h de vent`
        : `${phaseLabelEn}: +${elev} m climb into ${hw} km/h headwind`;
    }
  } else if (stretch.phase === 'first-half') {
    headline = isFr
      ? 'Première moitié face au vent.'
      : 'Headwind on the way out.';
    shortTitle = isFr
      ? `Vent de face (${hw} km/h) sur les ${distRounded} premiers km`
      : `${hw} km/h headwind on the first ${distRounded} km`;
  } else if (stretch.phase === 'second-half') {
    headline = isFr
      ? 'Retour face au vent : dose ton départ.'
      : 'Headwind on the way back — pace early.';
    shortTitle = isFr
      ? `Vent de face (${hw} km/h) sur les ${distRounded} derniers km`
      : `${hw} km/h headwind on the final ${distRounded} km`;
  } else {
    headline = isFr
      ? 'Gros tronçon face au vent prévu.'
      : 'Heavy headwind stretch ahead.';
    shortTitle = isFr
      ? `Vent de face (${hw} km/h) · km ${startRounded}–${endRounded}`
      : `${hw} km/h headwind · km ${startRounded}–${endRounded}`;
  }

  const climbBitEn = stretch.hasStackedClimbAndWind
    ? ` climbs +${elev} m into a ${hw} km/h headwind`
    : ` faces a ${hw} km/h headwind`;
  const climbBitFr = stretch.hasStackedClimbAndWind
    ? ` montent +${elev} m face à ${hw} km/h de vent`
    : ` se font face à ${hw} km/h de vent`;

  const timeImpactEn =
    netDelta >= 4
      ? ` (~+${netDelta} min overall, est.)`
      : stretch.extraMinutes >= 4
      ? ` (~+${stretch.extraMinutes} min on that stretch, est.)`
      : '';
  const timeImpactFr =
    netDelta >= 4
      ? ` (~+${netDelta} min au total, est.)`
      : stretch.extraMinutes >= 4
      ? ` (~+${stretch.extraMinutes} min sur ce tronçon, est.)`
      : '';

  const reliefBitEn = stretch.hasReliefLater
    ? stretch.reliefSpeedKmH
      ? ` — then a faster ~${Math.round(stretch.reliefSpeedKmH)} km/h tailwind back`
      : ' — then a tailwind boost on the way back'
    : '';
  const reliefBitFr = stretch.hasReliefLater
    ? stretch.reliefSpeedKmH
      ? ` — puis un retour porté autour de ${Math.round(stretch.reliefSpeedKmH)} km/h`
      : ' — puis un vent de dos au retour'
    : '';

  const detail = isFr
    ? `Tes ${phaseLabelFr}${climbBitFr} : compte plutôt ${speedRange} au lieu de ${safeTarget} km/h${timeImpactFr}${reliefBitFr}.`
    : `Your ${phaseLabelEn}${climbBitEn} — expect around ${speedRange} instead of ${safeTarget} km/h${timeImpactEn}${reliefBitEn}.`;

  let pacingTip: string;
  if (stretch.phase === 'first-half' && stretch.hasReliefLater) {
    pacingTip = isFr
      ? `Roule aux sensations sans chasser les ${safeTarget} km/h à l’aller — le retour te portera.`
      : `Ride by feel instead of chasing ${safeTarget} km/h going out — the return leg will carry you home.`;
  } else if (stretch.phase === 'second-half') {
    pacingTip = isFr
      ? 'Pars tranquille et garde des glucides pour les derniers kilomètres face au vent.'
      : 'Keep the start easy and save fuel for the windy final stretch.';
  } else {
    pacingTip = isFr
      ? `Garde un pédalage souple plutôt que de forcer pour tenir ${safeTarget} km/h.`
      : `Spin steady by feel instead of forcing ${safeTarget} km/h into the wind.`;
  }

  let calmerWindowNote: string | undefined;
  const hint = summary.calmerWindowHint;
  if (hint && hint.windDropKmH >= 5) {
    calmerWindowNote = isFr
      ? `Créneau plus calme : partir vers ${hint.recommendedDepartureHHMM} ramène le vent autour de ${Math.round(hint.avgWindAltKmH)} km/h (au lieu de ${Math.round(hint.avgWindNowKmH)} km/h).`
      : `Calmer window: leaving around ${hint.recommendedDepartureHHMM} drops wind to ~${Math.round(hint.avgWindAltKmH)} km/h (vs ${Math.round(hint.avgWindNowKmH)} km/h).`;
  }

  const estimationNote = isFr
    ? 'Estimation basée sur le relief et le vent prévu en terrain dégagé (arbres et abris peuvent adoucir).'
    : 'Estimated from route hills and open-air wind forecast — trees, shelter, and pacing will vary.';

  return {
    headline,
    shortTitle,
    detail,
    pacingTip,
    calmerWindowNote,
    estimationNote,
  };
}

/**
 * Applies realistic sector-by-sector estimated moving time & average speed onto a
 * baseline PhysicsCalculationResult so timeline, finish ETA, and fueling automatically
 * reflect stacked hills + headwinds across the route.
 */
export function applySectorConditionsEstimate(
  base: PhysicsCalculationResult,
  summary?: RouteConditionsSummary | null
): PhysicsCalculationResult {
  if (!summary || summary.estimatedTotalMovingMin <= 0) {
    return base;
  }

  const estimatedSeconds = summary.estimatedTotalMovingMin * 60;
  const baseSeconds = Math.max(60, base.movingTimeSeconds || estimatedSeconds);
  const durationRatio = Math.max(0.65, Math.min(2.2, estimatedSeconds / baseSeconds));

  const hours = Math.floor(estimatedSeconds / 3600);
  const minutes = Math.floor((estimatedSeconds % 3600) / 60);
  const seconds = Math.floor(estimatedSeconds % 60);
  const movingTimeFormatted = `${hours > 0 ? `${hours} h ` : ''}${minutes} min ${seconds
    .toString()
    .padStart(2, '0')} s`;

  const estSpeed = Math.max(6, summary.estimatedAvgSpeedKmH);
  const totalWorkKj = base.totalWorkKj * durationRatio;
  const totalKcalBurn = base.totalKcalBurn * durationRatio;
  const totalCarbsBurnedGrams = Math.round(base.totalCarbsBurnedGrams * durationRatio);

  return {
    ...base,
    effectiveSpeedKmH: estSpeed,
    groundSpeedMs: estSpeed / 3.6,
    movingTimeSeconds: estimatedSeconds,
    movingTimeFormatted,
    windDelayMinutes: Math.max(base.windDelayMinutes, Math.max(0, summary.netTimeDeltaMin)),
    totalWorkKj,
    totalKcalBurn,
    totalCarbsBurnedGrams,
  };
}
