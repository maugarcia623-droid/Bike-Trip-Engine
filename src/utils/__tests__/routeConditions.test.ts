import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import {
  applySectorConditionsEstimate,
  buildWindTerrainAlertCopy,
  classifySectorWind,
  normalizeSignedAngleDeg,
  summarizeRouteConditions,
} from '../routeConditions';
import { calculatePhysics } from '../physics';
import { buildRideBrief } from '../rideBrief';
import type { TripProfile } from '../../types/trip';
import type { RouteSectorForecast, RouteWeatherAnalysis } from '../../services/routeWeatherService';
import type { ReverseTimelineCalculation } from '../timeline';

function makeSector(
  index: number,
  startKm: number,
  endKm: number,
  effectiveHeadwindKmH: number,
  gradePct: number,
  elevationGainM: number,
  estimatedSpeedKmH: number,
  windSpeedKmH = 22
): RouteSectorForecast {
  const distanceKm = Number((endKm - startKm).toFixed(1));
  const estimatedDurationMin = Math.max(1, Math.round((distanceKm / estimatedSpeedKmH) * 60));
  const rel = effectiveHeadwindKmH > 2 ? 0 : effectiveHeadwindKmH < -2 ? 180 : 90;
  return {
    index,
    startKm,
    endKm,
    distanceKm,
    lat: 47.2,
    lon: -1.5,
    bearingDeg: effectiveHeadwindKmH >= 0 ? 270 : 90,
    etaHHMM: '09:00',
    temperatureC: 14,
    windChillC: 11,
    windSpeedKmH,
    windDirectionDegrees: 270,
    windCardinal: 'W',
    effectiveHeadwindKmH,
    gradePct,
    elevationGainM,
    relativeWindAngleDeg: rel,
    windCategory: classifySectorWind(windSpeedKmH, rel),
    estimatedSpeedKmH,
    estimatedDurationMin,
    precipitationRiskPercent: 5,
    visibilityKm: 15,
    airDensityRho: 1.225,
    legWatts: 185,
    aeroPenaltyWatts: 45,
    effectiveSpeedKmH: 25,
    durationMin: Math.round((distanceKm / 25) * 60),
    carbsG: 20,
  };
}

describe('routeConditions — wind + hills detection and estimation', () => {
  it('classifies wind angles cleanly into head, cross-head, cross, cross-tail, tail, and calm', () => {
    assert.equal(classifySectorWind(4, 0), 'calm');
    assert.equal(classifySectorWind(20, 0), 'headwind');
    assert.equal(classifySectorWind(20, -25), 'headwind');
    assert.equal(classifySectorWind(20, 50), 'cross-headwind');
    assert.equal(classifySectorWind(20, 90), 'crosswind');
    assert.equal(classifySectorWind(20, -125), 'cross-tailwind');
    assert.equal(classifySectorWind(20, 175), 'tailwind');
    assert.equal(normalizeSignedAngleDeg(270), -90);
    assert.equal(normalizeSignedAngleDeg(-190), 170);
  });

  it('flags a 65 km out-and-back climbing into headwind and estimates slower total time', () => {
    // Outbound 32.5 km: +160 m climbing into 22 km/h headwind (~17 km/h realistic speed)
    // Return 32.5 km: downhill with 22 km/h tailwind (~31 km/h realistic speed)
    const sectors: RouteSectorForecast[] = [
      makeSector(0, 0, 8.1, 22, 0.5, 40, 17.0, 22),
      makeSector(1, 8.1, 16.2, 22, 0.5, 40, 16.8, 22),
      makeSector(2, 16.2, 24.4, 21, 0.6, 45, 16.5, 22),
      makeSector(3, 24.4, 32.5, 21, 0.5, 35, 17.2, 22),
      makeSector(4, 32.5, 40.6, -21, -0.5, 0, 31.0, 22),
      makeSector(5, 40.6, 48.8, -21, -0.6, 0, 31.5, 22),
      makeSector(6, 48.8, 56.9, -22, -0.5, 0, 31.0, 22),
      makeSector(7, 56.9, 65.0, -22, -0.5, 0, 30.8, 22),
    ];

    const summary = summarizeRouteConditions(sectors, 25, 'out-and-back', {
      shiftHours: -2,
      recommendedDepartureHHMM: '07:00',
      windDropKmH: 8,
      avgWindNowKmH: 22,
      avgWindAltKmH: 14,
    });

    assert.equal(summary.plannedTotalMovingMin, 156); // 65 km / 25 km/h
    assert.ok(
      summary.estimatedTotalMovingMin >= 175,
      `expected slower net time due to wind asymmetry, got ${summary.estimatedTotalMovingMin}`
    );
    assert.ok(summary.netTimeDeltaMin >= 19);
    assert.ok(summary.estimatedAvgSpeedKmH < 23);

    const stretch = summary.toughestStretch!;
    assert.ok(stretch, 'should detect contiguous outbound stretch');
    assert.equal(stretch.phase, 'first-half');
    assert.equal(stretch.hasStackedClimbAndWind, true);
    assert.equal(stretch.hasReliefLater, true);
    assert.equal(stretch.severity, 'heavy');
    assert.equal(stretch.elevationGainM, 160);
    assert.ok(stretch.estimatedSpeedKmH >= 16 && stretch.estimatedSpeedKmH <= 18);

    const copyEn = buildWindTerrainAlertCopy(summary, 25, 'en')!;
    assert.ok(copyEn);
    assert.match(copyEn.headline, /first half/i);
    assert.match(copyEn.detail, /\+160 m/);
    assert.match(copyEn.detail, /16–18 km\/h|15–18 km\/h/);
    assert.ok(copyEn.calmerWindowNote?.includes('07:00'));

    const copyFr = buildWindTerrainAlertCopy(summary, 25, 'fr')!;
    assert.ok(copyFr);
    assert.match(copyFr.headline, /Début exigeant/);
    assert.ok(copyFr.estimationNote.includes('Estimation'));
  });

  it('stays quiet (no alert) on a mild breezy day without crying wolf', () => {
    const sectors: RouteSectorForecast[] = [
      makeSector(0, 0, 10, 7, 0.1, 10, 23.8, 8),
      makeSector(1, 10, 20, 6, 0.0, 5, 24.0, 8),
      makeSector(2, 20, 30, -6, -0.1, 0, 26.2, 8),
    ];

    const summary = summarizeRouteConditions(sectors, 25, 'out-and-back');
    assert.equal(buildWindTerrainAlertCopy(summary, 25, 'en'), null);
  });

  it('surfaces the stacked wind+climb alert in RideBrief even on >55 km rides and updates estimated physics', () => {
    const trip: TripProfile = {
      id: 'oab-65',
      name: '65 km Out and Back',
      tag: 'SPORT',
      description: 'Test out and back',
      departureDate: '2026-06-21',
      departureTime: '09:00',
      arriveAtMode: false,
      createdAt: '2026-06-01T00:00:00Z',
      updatedAt: '2026-06-01T00:00:00Z',
      physics: {
        riderWeightKg: 74,
        bikeWeightKg: 10,
        gearWeightKg: 1.5,
        cda: 0.36,
        crr: 0.0055,
        rho: 1.225,
        drivetrainEfficiency: 0.96,
        grossMechanicalEfficiency: 0.22,
        gradientPercent: 0.5,
      },
      route: {
        origin: 'Start',
        destination: 'Start',
        distanceKm: 65,
        elevationGainM: 160,
        targetSpeedKmH: 25,
        urbanTrafficDelayMinutes: 0,
        gateSecurityDelayMinutes: 0,
        coordinates: [
          [47.2, -1.5],
          [47.2, -1.9],
          [47.2, -1.5],
        ],
      },
      office: {
        shiftStartTime: '12:00',
        targetGateArrivalTime: '12:00',
        gateName: 'Home',
        lockerRefuelMinutes: 0,
        showerChangeMinutes: 0,
        breakRoomBreakfastMinutes: 0,
        strictNoFoodInOpenSpace: false,
        badgeRequiredForGate: false,
        notes: '',
      },
      weather: {
        source: 'live',
        isHeadwindActive: false,
        baseWindSpeedKmH: 22,
        windDirection: 'calm',
        windDirectionDegrees: 270,
        temperatureC: 16,
        precipitationRiskPercent: 5,
        estuaryGustKmH: 26,
        visibilityKm: 18,
      },
      checklist: [],
    };

    const sectors: RouteSectorForecast[] = [
      makeSector(0, 0, 16.25, 22, 0.5, 80, 16.9, 22),
      makeSector(1, 16.25, 32.5, 22, 0.5, 80, 16.9, 22),
      makeSector(2, 32.5, 48.75, -22, -0.5, 0, 31.2, 22),
      makeSector(3, 48.75, 65.0, -22, -0.5, 0, 31.2, 22),
    ];
    const conditionsSummary = summarizeRouteConditions(sectors, 25, 'out-and-back');
    const analysis: RouteWeatherAnalysis = {
      sectors,
      loopComparison: {
        isLoop: true,
        forwardOrientation: 'out-and-back',
        recommendedDirection: 'neutral',
        forwardTotalMin: conditionsSummary.estimatedTotalMovingMin,
        reverseTotalMin: conditionsSummary.estimatedTotalMovingMin,
        forwardAvgWatts: 170,
        reverseAvgWatts: 170,
        minutesSaved: 0,
        wattsSaved: 0,
      },
      coldestSector: sectors[0],
      wettestSector: sectors[0],
      worstCaseWeather: trip.weather,
      coldestSectorLabel: 'Coldest stretch: KM 0–16.3',
      source: 'live',
      conditionsSummary,
    };

    const basePhysics = calculatePhysics(trip.physics, trip.route, trip.weather, 'en', 220);
    const estPhysics = applySectorConditionsEstimate(basePhysics, conditionsSummary);
    assert.ok(estPhysics.movingTimeSeconds > basePhysics.movingTimeSeconds);
    assert.ok(estPhysics.effectiveSpeedKmH < 25);

    const timeline: ReverseTimelineCalculation = {
      shiftStartTime: '12:00',
      gateArrivalTime: '11:58',
      hardDepartureTime: '09:00',
      preRideMealTime: '07:30',
      wakeUpTime: '07:00',
      totalDoorToDeskMinutes: conditionsSummary.estimatedTotalMovingMin,
      pureMovingMinutes: conditionsSummary.estimatedTotalMovingMin,
      bufferMinutes: 0,
      steps: [],
      weatherHeadwindImpactMinutes: conditionsSummary.netTimeDeltaMin,
      severeHeadwindWarning: false,
    };

    const brief = buildRideBrief({
      trip,
      physics: estPhysics,
      timeline,
      sectorForecast: analysis,
      lang: 'en',
    });

    // Must NOT be overridden by the generic >55 km "Pace easy early, finish strong." headline
    assert.match(brief.headline, /Tough first half: climbing into headwind/i);
    assert.ok(brief.windTerrainAlert);
    assert.equal(brief.firstProblem.id, 'wind-terrain-stretch');
    assert.equal(brief.priorities[1].id, 'weather-wind-terrain');
  });
});
