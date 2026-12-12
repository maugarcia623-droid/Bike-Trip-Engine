import Foundation

/// Pure wind + terrain stretch analysis, plain-English / French alert copy, and
/// realistic sector-based duration/speed estimation. Mirrors `src/utils/routeConditions.ts`.
public enum RouteConditionsEngine {
    public static func normalizeSignedAngleDeg(_ deg: Double) -> Double {
        var a = deg.truncatingRemainder(dividingBy: 360.0)
        if a < 0 { a += 360.0 }
        if a > 180.0 { a -= 360.0 }
        return JSCompat.jsToFixedNumber(a, decimals: 1)
    }

    public static func classifySectorWind(
        windSpeedKmH: Double,
        relativeAngleDeg: Double
    ) -> RouteSectorWindCategory {
        guard windSpeedKmH.isFinite, windSpeedKmH >= 6.0 else { return .calm }
        let absAngle = abs(normalizeSignedAngleDeg(relativeAngleDeg))
        if absAngle <= 35.0 { return .headwind }
        if absAngle <= 70.0 { return .crossHeadwind }
        if absAngle <= 110.0 { return .crosswind }
        if absAngle <= 145.0 { return .crossTailwind }
        return .tailwind
    }

    private static func resolveStretchPhase(
        startKm: Double,
        endKm: Double,
        totalKm: Double
    ) -> ToughestStretchPhase {
        let safeTotal = max(1.0, totalKm)
        let share = (endKm - startKm) / safeTotal
        if share >= 0.72 { return .mostOfRide }
        let midFrac = ((startKm + endKm) * 0.5) / safeTotal
        if midFrac <= 0.42 || (startKm <= safeTotal * 0.15 && endKm <= safeTotal * 0.62) {
            return .firstHalf
        }
        if midFrac >= 0.58 || (endKm >= safeTotal * 0.85 && startKm >= safeTotal * 0.38) {
            return .secondHalf
        }
        return .midRide
    }

    public static func summarizeRouteConditions(
        sectors: [RouteSectorForecast],
        targetSpeedKmH: Double,
        routeShape: RouteShapeKind,
        calmerWindowHint: CalmerWindowHint? = nil
    ) -> RouteConditionsSummary {
        let safeTarget = max(8.0, targetSpeedKmH.isFinite ? targetSpeedKmH : 24.0)
        guard !sectors.isEmpty else {
            return RouteConditionsSummary(
                estimatedTotalMovingMin: 0,
                plannedTotalMovingMin: 0,
                netTimeDeltaMin: 0,
                estimatedAvgSpeedKmH: safeTarget,
                routeShape: routeShape
            )
        }

        let totalDistKm = max(0.5, sectors.reduce(0.0) { $0 + max(0.0, $1.distanceKm) })

        func sectorEstMin(_ s: RouteSectorForecast) -> Int {
            if let est = s.estimatedDurationMin, est > 0 { return est }
            let spd = (s.estimatedSpeedKmH ?? 0) > 0 ? s.estimatedSpeedKmH! : s.effectiveSpeedKmH
            return max(1, JSCompat.jsRoundInt((s.distanceKm / max(6.0, spd)) * 60.0))
        }

        func sectorEstSpeed(_ s: RouteSectorForecast) -> Double {
            if let est = s.estimatedSpeedKmH, est > 0 { return est }
            return max(6.0, s.effectiveSpeedKmH)
        }

        let estimatedTotalMovingMin = max(1, sectors.reduce(0) { $0 + sectorEstMin($1) })
        let plannedTotalMovingMin = max(1, JSCompat.jsRoundInt((totalDistKm / safeTarget) * 60.0))
        let netTimeDeltaMin = estimatedTotalMovingMin - plannedTotalMovingMin
        let estimatedAvgSpeedKmH = JSCompat.jsToFixedNumber(
            totalDistKm / max(0.05, Double(estimatedTotalMovingMin) / 60.0),
            decimals: 1
        )

        func isToughSector(_ s: RouteSectorForecast) -> Bool {
            let grade = s.gradePct ?? 0.0
            let spd = sectorEstSpeed(s)
            let speedDrop = safeTarget - spd
            return s.effectiveHeadwindKmH >= 8.0
                || (grade >= 0.35 && s.effectiveHeadwindKmH >= 4.0)
                || (speedDrop >= 2.5 && (s.effectiveHeadwindKmH >= 3.0 || grade >= 0.4))
        }

        var runs: [(startIdx: Int, endIdx: Int)] = []
        var runStart = -1
        for i in 0..<sectors.count {
            if isToughSector(sectors[i]) {
                if runStart == -1 { runStart = i }
            } else if runStart != -1 {
                runs.append((runStart, i - 1))
                runStart = -1
            }
        }
        if runStart != -1 {
            runs.append((runStart, sectors.count - 1))
        }

        var bestStretch: ToughestStretchSummary?
        var bestScore = 0.0

        for run in runs {
            let slice = Array(sectors[run.startIdx...run.endIdx])
            let distKm = JSCompat.jsToFixedNumber(
                slice.reduce(0.0) { $0 + max(0.0, $1.distanceKm) },
                decimals: 1
            )
            if distKm < 3.0 { continue }

            let estMin = Double(slice.reduce(0) { $0 + sectorEstMin($1) })
            let plannedMin = (distKm / safeTarget) * 60.0
            let extraMinutes = max(0, JSCompat.jsRoundInt(estMin - plannedMin))
            let estSpeed = JSCompat.jsToFixedNumber(distKm / max(0.05, estMin / 60.0), decimals: 1)
            let speedDropKmH = JSCompat.jsToFixedNumber(max(0.0, safeTarget - estSpeed), decimals: 1)

            let avgHeadwindKmH = JSCompat.jsToFixedNumber(
                slice.reduce(0.0) { $0 + $1.effectiveHeadwindKmH * $1.distanceKm } / max(0.1, distKm),
                decimals: 1
            )
            let avgGradePct = JSCompat.jsToFixedNumber(
                slice.reduce(0.0) { $0 + ($1.gradePct ?? 0.0) * $1.distanceKm } / max(0.1, distKm),
                decimals: 1
            )
            let elevationGainM = JSCompat.jsRoundInt(
                slice.reduce(0.0) { acc, s in
                    if let g = s.elevationGainM, g >= 0 { return acc + Double(g) }
                    return acc + max(0.0, ((s.gradePct ?? 0.0) / 100.0) * s.distanceKm * 1000.0)
                }
            )

            let hasStackedClimbAndWind = avgHeadwindKmH >= 9.0 && (elevationGainM >= 60 || avgGradePct >= 0.35)

            let severity: WindTerrainAlertSeverity
            if (speedDropKmH >= 5.0 && distKm >= 8.0)
                || (hasStackedClimbAndWind && speedDropKmH >= 3.5 && extraMinutes >= 7)
                || (avgHeadwindKmH >= 20.0 && distKm >= 10.0) {
                severity = .heavy
            } else if (speedDropKmH >= 3.0 && extraMinutes >= 5 && distKm >= 6.0)
                || (hasStackedClimbAndWind && speedDropKmH >= 2.5 && extraMinutes >= 4)
                || (avgHeadwindKmH >= 14.0 && distKm >= 10.0 && extraMinutes >= 4) {
                severity = .notable
            } else {
                severity = .none
            }

            let afterSlice: [RouteSectorForecast] = run.endIdx + 1 < sectors.count
                ? Array(sectors[(run.endIdx + 1)...])
                : []
            var hasReliefLater = false
            var reliefSpeedKmH: Double?
            if !afterSlice.isEmpty {
                let afterDist = afterSlice.reduce(0.0) { $0 + $1.distanceKm }
                let afterMin = Double(afterSlice.reduce(0) { $0 + sectorEstMin($1) })
                let afterAvgHead = afterSlice.reduce(0.0) { $0 + $1.effectiveHeadwindKmH * $1.distanceKm } / max(0.1, afterDist)
                let afterSpeed = JSCompat.jsToFixedNumber(afterDist / max(0.05, afterMin / 60.0), decimals: 1)
                if afterDist >= max(4.0, totalDistKm * 0.2) && (afterAvgHead <= -6.0 || afterSpeed >= safeTarget + 1.5) {
                    hasReliefLater = true
                    reliefSpeedKmH = afterSpeed
                }
            }

            let severityBonus: Double = severity == .heavy ? 20.0 : (severity == .notable ? 8.0 : 0.0)
            let score = Double(extraMinutes) * 2.0 + speedDropKmH * 3.0 + (hasStackedClimbAndWind ? 15.0 : 0.0) + severityBonus
            if score > bestScore {
                bestScore = score
                bestStretch = ToughestStretchSummary(
                    startKm: slice[0].startKm,
                    endKm: slice[slice.count - 1].endKm,
                    distanceKm: distKm,
                    phase: resolveStretchPhase(
                        startKm: slice[0].startKm,
                        endKm: slice[slice.count - 1].endKm,
                        totalKm: totalDistKm
                    ),
                    elevationGainM: elevationGainM,
                    avgGradePct: avgGradePct,
                    avgHeadwindKmH: avgHeadwindKmH,
                    estimatedSpeedKmH: estSpeed,
                    speedDropKmH: speedDropKmH,
                    extraMinutes: extraMinutes,
                    hasStackedClimbAndWind: hasStackedClimbAndWind,
                    hasReliefLater: hasReliefLater,
                    reliefSpeedKmH: reliefSpeedKmH,
                    severity: severity
                )
            }
        }

        return RouteConditionsSummary(
            estimatedTotalMovingMin: estimatedTotalMovingMin,
            plannedTotalMovingMin: plannedTotalMovingMin,
            netTimeDeltaMin: netTimeDeltaMin,
            estimatedAvgSpeedKmH: estimatedAvgSpeedKmH,
            routeShape: routeShape,
            toughestStretch: bestStretch,
            calmerWindowHint: calmerWindowHint
        )
    }

    public static func buildWindTerrainAlertCopy(
        summary: RouteConditionsSummary?,
        targetSpeedKmH: Double,
        lang: CadenceLang
    ) -> WindTerrainAlertCopy? {
        guard let summary, let stretch = summary.toughestStretch, stretch.severity != .none else {
            return nil
        }

        let isFr = (lang == .fr)
        let safeTarget = JSCompat.jsRoundInt(max(8.0, targetSpeedKmH > 0 ? targetSpeedKmH : 25.0))
        let estLow = max(6, Int(floor(stretch.estimatedSpeedKmH - 1.0)))
        let estHigh = max(estLow + 1, Int(ceil(stretch.estimatedSpeedKmH + 1.0)))
        let speedRange = "\(estLow)–\(estHigh) km/h"
        let hw = JSCompat.jsRoundInt(max(0.0, stretch.avgHeadwindKmH))
        let distRounded = JSCompat.jsRoundInt(stretch.distanceKm)
        let startRounded = JSCompat.jsRoundInt(stretch.startKm)
        let endRounded = JSCompat.jsRoundInt(stretch.endKm)
        let elev = stretch.elevationGainM
        let netDelta = summary.netTimeDeltaMin

        let phaseLabelEn: String
        let phaseLabelFr: String
        switch stretch.phase {
        case .firstHalf:
            phaseLabelEn = "first \(distRounded) km"
            phaseLabelFr = "\(distRounded) premiers km"
        case .secondHalf:
            phaseLabelEn = "final \(distRounded) km"
            phaseLabelFr = "\(distRounded) derniers km"
        case .mostOfRide:
            phaseLabelEn = "most of your ride (\(distRounded) km)"
            phaseLabelFr = "la majorité du parcours (\(distRounded) km)"
        case .midRide:
            phaseLabelEn = "km \(startRounded)–\(endRounded)"
            phaseLabelFr = "km \(startRounded)–\(endRounded)"
        }

        let headline: String
        let shortTitle: String
        if stretch.hasStackedClimbAndWind {
            switch stretch.phase {
            case .firstHalf:
                headline = isFr
                    ? "Début exigeant : côtes face au vent."
                    : "Tough first half: climbing into headwind."
                shortTitle = isFr
                    ? "Première moitié : +\(elev) m face à \(hw) km/h de vent"
                    : "First half: +\(elev) m climb into \(hw) km/h headwind"
            case .secondHalf:
                headline = isFr
                    ? "Garde des forces pour le retour face au vent."
                    : "Save legs for the windy climb home."
                shortTitle = isFr
                    ? "Retour : +\(elev) m face à \(hw) km/h de vent"
                    : "Return leg: +\(elev) m climb into \(hw) km/h headwind"
            default:
                headline = isFr
                    ? "Côtes et vent de face cumulés."
                    : "Heads up: climbing into a headwind."
                shortTitle = isFr
                    ? "\(phaseLabelFr) : +\(elev) m face à \(hw) km/h de vent"
                    : "\(phaseLabelEn): +\(elev) m climb into \(hw) km/h headwind"
            }
        } else if stretch.phase == .firstHalf {
            headline = isFr ? "Première moitié face au vent." : "Headwind on the way out."
            shortTitle = isFr
                ? "Vent de face (\(hw) km/h) sur les \(distRounded) premiers km"
                : "\(hw) km/h headwind on the first \(distRounded) km"
        } else if stretch.phase == .secondHalf {
            headline = isFr
                ? "Retour face au vent : dose ton départ."
                : "Headwind on the way back — pace early."
            shortTitle = isFr
                ? "Vent de face (\(hw) km/h) sur les \(distRounded) derniers km"
                : "\(hw) km/h headwind on the final \(distRounded) km"
        } else {
            headline = isFr ? "Gros tronçon face au vent prévu." : "Heavy headwind stretch ahead."
            shortTitle = isFr
                ? "Vent de face (\(hw) km/h) · km \(startRounded)–\(endRounded)"
                : "\(hw) km/h headwind · km \(startRounded)–\(endRounded)"
        }

        let climbBitEn = stretch.hasStackedClimbAndWind
            ? " climbs +\(elev) m into a \(hw) km/h headwind"
            : " faces a \(hw) km/h headwind"
        let climbBitFr = stretch.hasStackedClimbAndWind
            ? " montent +\(elev) m face à \(hw) km/h de vent"
            : " se font face à \(hw) km/h de vent"

        let timeImpactEn = netDelta >= 4
            ? " (~+\(netDelta) min overall, est.)"
            : (stretch.extraMinutes >= 4 ? " (~+\(stretch.extraMinutes) min on that stretch, est.)" : "")
        let timeImpactFr = netDelta >= 4
            ? " (~+\(netDelta) min au total, est.)"
            : (stretch.extraMinutes >= 4 ? " (~+\(stretch.extraMinutes) min sur ce tronçon, est.)" : "")

        let reliefBitEn: String
        let reliefBitFr: String
        if stretch.hasReliefLater {
            if let rSpeed = stretch.reliefSpeedKmH {
                let rInt = JSCompat.jsRoundInt(rSpeed)
                reliefBitEn = " — then a faster ~\(rInt) km/h tailwind back"
                reliefBitFr = " — puis un retour porté autour de \(rInt) km/h"
            } else {
                reliefBitEn = " — then a tailwind boost on the way back"
                reliefBitFr = " — puis un vent de dos au retour"
            }
        } else {
            reliefBitEn = ""
            reliefBitFr = ""
        }

        let detail = isFr
            ? "Tes \(phaseLabelFr)\(climbBitFr) : compte plutôt \(speedRange) au lieu de \(safeTarget) km/h\(timeImpactFr)\(reliefBitFr)."
            : "Your \(phaseLabelEn)\(climbBitEn) — expect around \(speedRange) instead of \(safeTarget) km/h\(timeImpactEn)\(reliefBitEn)."

        let pacingTip: String
        if stretch.phase == .firstHalf && stretch.hasReliefLater {
            pacingTip = isFr
                ? "Roule aux sensations sans chasser les \(safeTarget) km/h à l’aller — le retour te portera."
                : "Ride by feel instead of chasing \(safeTarget) km/h going out — the return leg will carry you home."
        } else if stretch.phase == .secondHalf {
            pacingTip = isFr
                ? "Pars tranquille et garde des glucides pour les derniers kilomètres face au vent."
                : "Keep the start easy and save fuel for the windy final stretch."
        } else {
            pacingTip = isFr
                ? "Garde un pédalage souple plutôt que de forcer pour tenir \(safeTarget) km/h."
                : "Spin steady by feel instead of forcing \(safeTarget) km/h into the wind."
        }

        var calmerWindowNote: String?
        if let hint = summary.calmerWindowHint, hint.windDropKmH >= 5.0 {
            let altInt = JSCompat.jsRoundInt(hint.avgWindAltKmH)
            let nowInt = JSCompat.jsRoundInt(hint.avgWindNowKmH)
            calmerWindowNote = isFr
                ? "Créneau plus calme : partir vers \(hint.recommendedDepartureHHMM) ramène le vent autour de \(altInt) km/h (au lieu de \(nowInt) km/h)."
                : "Calmer window: leaving around \(hint.recommendedDepartureHHMM) drops wind to ~\(altInt) km/h (vs \(nowInt) km/h)."
        }

        let estimationNote = isFr
            ? "Estimation basée sur le relief et le vent prévu en terrain dégagé (arbres et abris peuvent adoucir)."
            : "Estimated from route hills and open-air wind forecast — trees, shelter, and pacing will vary."

        return WindTerrainAlertCopy(
            headline: headline,
            shortTitle: shortTitle,
            detail: detail,
            pacingTip: pacingTip,
            calmerWindowNote: calmerWindowNote,
            estimationNote: estimationNote
        )
    }

    public static func applySectorConditionsEstimate(
        base: PhysicsCalculationResult,
        summary: RouteConditionsSummary?
    ) -> PhysicsCalculationResult {
        guard let summary, summary.estimatedTotalMovingMin > 0 else {
            return base
        }

        let estimatedSeconds = Double(summary.estimatedTotalMovingMin) * 60.0
        let baseSeconds = max(60.0, base.movingTimeSeconds > 0 ? base.movingTimeSeconds : estimatedSeconds)
        let durationRatio = max(0.65, min(2.2, estimatedSeconds / baseSeconds))

        let totalSecInt = Int(estimatedSeconds)
        let hours = totalSecInt / 3600
        let minutes = (totalSecInt % 3600) / 60
        let seconds = totalSecInt % 60
        let secStr = String(format: "%02d", seconds)
        let movingTimeFormatted = "\(hours > 0 ? "\(hours) h " : "")\(minutes) min \(secStr) s"

        let estSpeed = max(6.0, summary.estimatedAvgSpeedKmH)
        var updated = base
        updated.effectiveSpeedKmH = estSpeed
        updated.groundSpeedMs = estSpeed / 3.6
        updated.movingTimeSeconds = estimatedSeconds
        updated.movingTimeFormatted = movingTimeFormatted
        updated.windDelayMinutes = max(base.windDelayMinutes, max(0, summary.netTimeDeltaMin))
        updated.totalWorkKj = base.totalWorkKj * durationRatio
        updated.totalKcalBurn = base.totalKcalBurn * durationRatio
        updated.totalCarbsBurnedGrams = JSCompat.jsRound(base.totalCarbsBurnedGrams * durationRatio)
        return updated
    }
}
