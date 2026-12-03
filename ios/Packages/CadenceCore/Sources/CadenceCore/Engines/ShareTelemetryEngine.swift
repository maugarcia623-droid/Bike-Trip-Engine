import Foundation

/// Visual style mode for the 1080×1920 (9:16) Peloton Ride Receipt Share Card.
public enum ShareTelemetryCardMode: String, Codable, Sendable, CaseIterable, Identifiable {
    /// Warm Stone Grey canvas (#E5E3DD) with crisp white perforated ticket card.
    case solid
    /// Alpha-transparent canvas and transparent ticket cutouts for overlaying on ride photos.
    case transparent

    public var id: String { rawValue }
}

/// Coggan Power Zones with 4-layer token colors matching `src/utils/renderTelemetryCard.ts`.
public enum SharePowerZone: String, Codable, Sendable, CaseIterable {
    case Z1
    case Z2
    case Z3
    case Z4
    case Z5

    public var labelEn: String {
        switch self {
        case .Z1: return "Z1 Recovery"
        case .Z2: return "Z2 Endurance"
        case .Z3: return "Z3 Tempo"
        case .Z4: return "Z4 Threshold"
        case .Z5: return "Z5 VO2 Max"
        }
    }

    public var labelFr: String {
        switch self {
        case .Z1: return "Z1 Récupération"
        case .Z2: return "Z2 Endurance"
        case .Z3: return "Z3 Tempo"
        case .Z4: return "Z4 Seuil"
        case .Z5: return "Z5 VO2 Max"
        }
    }

    public func label(lang: CadenceLang) -> String {
        lang == .fr ? labelFr : labelEn
    }

    public var backgroundHex: String {
        switch self {
        case .Z1: return "#ECFDF5"
        case .Z2: return "#F7FEE7"
        case .Z3: return "#FFFBEB"
        case .Z4: return "#FFF7ED"
        case .Z5: return "#FFF1F2"
        }
    }

    public var ringHex: String {
        switch self {
        case .Z1: return "#059669"
        case .Z2: return "#65A30D"
        case .Z3: return "#D97706"
        case .Z4: return "#EA580C"
        case .Z5: return "#E11D48"
        }
    }

    public var textHex: String {
        switch self {
        case .Z1: return "#047857"
        case .Z2: return "#4D7C0F"
        case .Z3: return "#92400E"
        case .Z4: return "#C2410C"
        case .Z5: return "#BE123C"
        }
    }
}

public struct ShareProjectedPoint: Codable, Sendable, Equatable {
    public let x: Double
    public let y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

public struct ShareRouteTraceLayout: Sendable, Equatable {
    public let points: [ShareProjectedPoint]
    public let badgeLeftX: Double
    public let badgeLeftY: Double
    public let badgeRightX: Double
    public let badgeRightY: Double

    public init(
        points: [ShareProjectedPoint],
        badgeLeftX: Double,
        badgeLeftY: Double,
        badgeRightX: Double,
        badgeRightY: Double
    ) {
        self.points = points
        self.badgeLeftX = badgeLeftX
        self.badgeLeftY = badgeLeftY
        self.badgeRightX = badgeRightX
        self.badgeRightY = badgeRightY
    }
}

/// Normalized, rounded data snapshot rendered onto the 1080×1920 Peloton Flight Receipt card.
public struct ShareTelemetryCardData: Codable, Sendable, Equatable {
    public let routeName: String
    public let distanceKm: Double
    public let elevationGainM: Int
    public let avgPowerWatts: Int
    public let windTaxWatts: Int
    public let airDensityRho: Double
    public let carbBurnGramsPerHour: Int
    public let totalWorkKj: Int
    public let ftpWatts: Double
    public let powerZone: SharePowerZone
    public let departureDate: String?
    public let editorialDate: String
    public let coordinates: [[Double]]
    public let bottleCount: Int
    public let bottleVolumeMl: Int
    public let movingTimeFormatted: String?
    public let avgSpeedKmH: Double?
    public let leaveByHHMM: String?
    public let arrivalHHMM: String?
    public let goStatus: String

    public init(
        routeName: String,
        distanceKm: Double,
        elevationGainM: Int,
        avgPowerWatts: Int,
        windTaxWatts: Int,
        airDensityRho: Double,
        carbBurnGramsPerHour: Int,
        totalWorkKj: Int,
        ftpWatts: Double,
        powerZone: SharePowerZone,
        departureDate: String?,
        editorialDate: String,
        coordinates: [[Double]],
        bottleCount: Int,
        bottleVolumeMl: Int,
        movingTimeFormatted: String?,
        avgSpeedKmH: Double?,
        leaveByHHMM: String?,
        arrivalHHMM: String?,
        goStatus: String
    ) {
        self.routeName = routeName
        self.distanceKm = distanceKm
        self.elevationGainM = elevationGainM
        self.avgPowerWatts = avgPowerWatts
        self.windTaxWatts = windTaxWatts
        self.airDensityRho = airDensityRho
        self.carbBurnGramsPerHour = carbBurnGramsPerHour
        self.totalWorkKj = totalWorkKj
        self.ftpWatts = ftpWatts
        self.powerZone = powerZone
        self.departureDate = departureDate
        self.editorialDate = editorialDate
        self.coordinates = coordinates
        self.bottleCount = bottleCount
        self.bottleVolumeMl = bottleVolumeMl
        self.movingTimeFormatted = movingTimeFormatted
        self.avgSpeedKmH = avgSpeedKmH
        self.leaveByHHMM = leaveByHHMM
        self.arrivalHHMM = arrivalHHMM
        self.goStatus = goStatus
    }

    public var signedWindTaxString: String {
        windTaxWatts > 0 ? "+\(windTaxWatts)" : "\(windTaxWatts)"
    }

    public func bottlesLabel(lang: CadenceLang) -> String {
        if lang == .fr {
            return "\(bottleCount)× Bidon\(bottleCount > 1 ? "s" : "")"
        } else {
            return "\(bottleCount)× Bottle\(bottleCount > 1 ? "s" : "")"
        }
    }
}

/// Pure Swift 6 parity port of `src/utils/renderTelemetryCard.ts` data extraction,
/// Coggan zone resolution, editorial date formatting, and auto-oriented GPX projection.
public enum ShareTelemetryEngine {
    /// Default fallback route corridor (Paris / Seine Express Bastille -> La Défense).
    public static let defaultRouteCoordinates: [[Double]] = [
        [48.8530, 2.3690],
        [48.8540, 2.3550],
        [48.8570, 2.3470],
        [48.8600, 2.3350],
        [48.8620, 2.3200],
        [48.8640, 2.3000],
        [48.8670, 2.2850],
        [48.8750, 2.2700],
        [48.8850, 2.2500],
        [48.8920, 2.2380],
    ]

    /// Resolves Coggan Power Zone from average watts and rider FTP.
    public static func resolveCogganZone(watts: Double, ftpWatts: Double) -> SharePowerZone {
        guard ftpWatts > 0 else { return .Z1 }
        let pct = (watts / ftpWatts) * 100.0
        if pct < 55.0 { return .Z1 }
        if pct <= 75.0 { return .Z2 }
        if pct <= 90.0 { return .Z3 }
        if pct <= 105.0 { return .Z4 }
        return .Z5
    }

    /// Formats a YYYY-MM-DD / ISO date string into uppercase editorial format:
    /// - EN: `"THURSDAY, DECEMBER 3RD"`
    /// - FR: `"JEUDI 3 DÉCEMBRE"`
    public static func formatEditorialDate(
        rawDate: String?,
        customTimestamp: String? = nil,
        lang: CadenceLang = .en,
        fallbackDate: Date = Date()
    ) -> String {
        if let custom = customTimestamp, !custom.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return custom.uppercased()
        }

        let resolvedDate = parseDate(rawDate) ?? fallbackDate
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        let weekday = calendar.component(.weekday, from: resolvedDate) // 1 = Sun ... 7 = Sat
        let month = calendar.component(.month, from: resolvedDate) // 1 = Jan ... 12 = Dec
        let day = calendar.component(.day, from: resolvedDate)

        let weekdayIndex = max(0, min(6, weekday - 1))
        let monthIndex = max(0, min(11, month - 1))

        if lang == .fr {
            let daysFr = ["DIMANCHE", "LUNDI", "MARDI", "MERCREDI", "JEUDI", "VENDREDI", "SAMEDI"]
            let monthsFr = [
                "JANVIER", "FÉVRIER", "MARS", "AVRIL", "MAI", "JUIN",
                "JUILLET", "AOÛT", "SEPTEMBRE", "OCTOBRE", "NOVEMBRE", "DÉCEMBRE",
            ]
            return "\(daysFr[weekdayIndex]) \(day) \(monthsFr[monthIndex])"
        }

        let daysEn = ["SUNDAY", "MONDAY", "TUESDAY", "WEDNESDAY", "THURSDAY", "FRIDAY", "SATURDAY"]
        let monthsEn = [
            "JANUARY", "FEBRUARY", "MARCH", "APRIL", "MAY", "JUNE",
            "JULY", "AUGUST", "SEPTEMBER", "OCTOBER", "NOVEMBER", "DECEMBER",
        ]
        return "\(daysEn[weekdayIndex]), \(monthsEn[monthIndex]) \(englishOrdinal(day))"
    }

    /// Normalizes and downsamples raw `[lat, lon]` trackpoints (keeping ≤1000 points + both endpoints).
    public static func normalizeCoordinates(_ raw: [[Double]]?) -> [[Double]] {
        guard let raw, raw.count >= 2 else { return defaultRouteCoordinates }

        var valid: [[Double]] = []
        valid.reserveCapacity(raw.count)
        for pair in raw where pair.count >= 2 {
            let lat = pair[0]
            let lon = pair[1]
            if lat.isFinite && lon.isFinite {
                valid.append([lat, lon])
            }
        }
        guard valid.count >= 2 else { return defaultRouteCoordinates }

        if valid.count > 1200 {
            let step = Int(ceil(Double(valid.count) / 1000.0))
            var sampled: [[Double]] = [valid[0]]
            var idx = 1
            while idx < valid.count - 1 {
                sampled.append(valid[idx])
                idx += step
            }
            sampled.append(valid[valid.count - 1])
            return sampled
        }

        return valid
    }

    /// Extracts normalized Share Studio card metrics from an active `TripProfile` & `RiderBikeSpecs`.
    public static func extract(
        trip: TripProfile,
        riderSpecs: RiderBikeSpecs,
        physicsResult: PhysicsCalculationResult? = nil,
        timelineResult: ReverseTimelineCalculation? = nil,
        lang: CadenceLang = .en,
        customTimestamp: String? = nil,
        fallbackDate: Date = Date()
    ) -> ShareTelemetryCardData {
        let extraBuffer = ArchetypeChipsEngine.getChipsExtraBufferMinutes(for: trip)
        let physics = physicsResult ?? PhysicsEngine.calculatePhysics(
            physics: trip.physics,
            route: trip.route,
            weather: trip.weather,
            lang: lang,
            ftpOverride: riderSpecs.ftpWatts,
            envContext: PhysicsEngine.buildEnvironmentContext(
                trip: trip,
                specs: riderSpecs,
                extraBufferMinutes: extraBuffer
            ),
            riderSpecs: riderSpecs
        )

        let activeStageDate: String? = {
            if let stages = trip.stages, !stages.isEmpty {
                let idx = max(0, min(stages.count - 1, trip.activeStageIndex ?? 0))
                let stageDate = stages[idx].departureDate
                if !stageDate.isEmpty {
                    return stageDate
                }
            }
            return trip.departureDate
        }()

        let timeline = timelineResult ?? TimelineEngine.calculateReverseTimeline(
            route: trip.route,
            office: trip.office,
            weather: trip.weather,
            tripTag: trip.tag,
            destinationName: trip.route.destination ?? "",
            lang: lang,
            extraBufferMinutes: Int(extraBuffer.rounded()),
            customChips: trip.customChips ?? [],
            physicsSpeedOverride: ReverseTimelinePhysicsOverride(
                effectiveSpeedKmH: physics.effectiveSpeedKmH,
                calmSpeedKmH: physics.calmSpeedKmH,
                arriveAtMode: trip.arriveAtMode,
                departureTime: trip.departureTime,
                movingTimeSeconds: physics.movingTimeSeconds,
                logistics: trip.ruleSettings,
                pinnedAmenities: trip.pinnedAmenities,
                departureDate: activeStageDate,
                isMultiDayTour: (trip.stages?.count ?? 0) > 1
            ),
            riderSpecs: riderSpecs
        )

        let rawName = trip.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let routeName = rawName.isEmpty ? "Seine Express Cycleway\n(Bastille → La Défense)" : rawName

        let distKm = ((trip.route.distanceKm * 10.0).rounded()) / 10.0
        let elevM = Int((trip.route.elevationGainM ?? 0).rounded())
        let avgPower = max(0, Int(physics.legWatts.rounded()))
        let windTax = Int(physics.powerDeltaWatts.rounded())

        let rawRho = trip.weather.airDensityRho ?? trip.physics.rho
        let rho = ((rawRho * 100.0).rounded()) / 100.0

        let lockedCarb: Double? = {
            if riderSpecs.carbPacingMode == "locked", riderSpecs.carbTargetGPerHr > 0 {
                return riderSpecs.carbTargetGPerHr
            }
            return nil
        }()
        let carbBurn = max(0, Int((lockedCarb ?? physics.carbOxidationGramPerHour).rounded()))
        let totalKj = max(0, Int(physics.totalWorkKj.rounded()))

        let ftp = physics.ftpWatts > 0 ? physics.ftpWatts : (riderSpecs.ftpWatts > 0 ? riderSpecs.ftpWatts : 210.0)
        let zone = SharePowerZone(rawValue: physics.powerZone) ?? resolveCogganZone(watts: Double(avgPower), ftpWatts: ftp)

        let bottleVolumeMl = riderSpecs.bidonSizeMl ?? 650
        let bottleCount = max(1, Int((distKm / 35.0).rounded()))

        let editorialDate = formatEditorialDate(
            rawDate: activeStageDate,
            customTimestamp: customTimestamp,
            lang: lang,
            fallbackDate: fallbackDate
        )

        let rawCoords: [[Double]]? = trip.route.coordinates?.map { [$0.lat, $0.lon] }

        return ShareTelemetryCardData(
            routeName: routeName,
            distanceKm: distKm,
            elevationGainM: elevM,
            avgPowerWatts: avgPower,
            windTaxWatts: windTax,
            airDensityRho: rho,
            carbBurnGramsPerHour: carbBurn,
            totalWorkKj: totalKj,
            ftpWatts: ftp,
            powerZone: zone,
            departureDate: activeStageDate,
            editorialDate: editorialDate,
            coordinates: normalizeCoordinates(rawCoords),
            bottleCount: bottleCount,
            bottleVolumeMl: bottleVolumeMl,
            movingTimeFormatted: physics.movingTimeFormatted,
            avgSpeedKmH: physics.effectiveSpeedKmH,
            leaveByHHMM: timeline.hardDepartureTime,
            arrivalHHMM: timeline.gateArrivalTime,
            goStatus: physics.goStatus
        )
    }

    /// Projects `[lat, lon]` route coordinates with cos(avgLat) aspect correction,
    /// horizontal left-to-right auto-orientation, and clamped Yellow-Vest badge anchors.
    public static func projectRouteTrace(
        coordinates: [[Double]],
        slotX: Double = 185.0,
        slotY: Double = 665.0,
        slotW: Double = 710.0,
        slotH: Double = 160.0
    ) -> ShareRouteTraceLayout {
        let coords = normalizeCoordinates(coordinates)
        let avgLat = coords.reduce(0.0) { $0 + $1[0] } / Double(coords.count)
        let cosLat = cos(avgLat * .pi / 180.0)

        let pts = coords.map { pair in
            ShareProjectedPoint(x: pair[1] * cosLat, y: -pair[0])
        }

        let p0 = pts[0]
        let pLast = pts[pts.count - 1]
        let dx = pLast.x - p0.x
        let dy = pLast.y - p0.y
        let distStartEnd = hypot(dx, dy)

        var rotAngle: Double = 0.0
        if distStartEnd > 1e-5 {
            rotAngle = -atan2(dy, dx)
        } else {
            var minX = Double.infinity
            var maxX = -Double.infinity
            var minY = Double.infinity
            var maxY = -Double.infinity
            for p in pts {
                minX = min(minX, p.x)
                maxX = max(maxX, p.x)
                minY = min(minY, p.y)
                maxY = max(maxY, p.y)
            }
            if (maxY - minY) > (maxX - minX) {
                rotAngle = -.pi / 2.0
            }
        }

        let cosRot = cos(rotAngle)
        let sinRot = sin(rotAngle)
        var rotated = pts.map { p in
            ShareProjectedPoint(
                x: p.x * cosRot - p.y * sinRot,
                y: p.x * sinRot + p.y * cosRot
            )
        }

        if rotated[rotated.count - 1].x < rotated[0].x {
            rotated = rotated.map { ShareProjectedPoint(x: -$0.x, y: $0.y) }
        }

        var minRx = Double.infinity
        var maxRx = -Double.infinity
        var minRy = Double.infinity
        var maxRy = -Double.infinity
        for p in rotated {
            minRx = min(minRx, p.x)
            maxRx = max(maxRx, p.x)
            minRy = min(minRy, p.y)
            maxRy = max(maxRy, p.y)
        }

        let spanRx = max(1e-6, maxRx - minRx)
        let spanRy = max(1e-6, maxRy - minRy)

        let scale = min(slotW / spanRx, slotH / spanRy)
        let drawW = spanRx * scale
        let drawH = spanRy * scale
        let offX = slotX + (slotW - drawW) / 2.0
        let offY = slotY + (slotH - drawH) / 2.0

        let screenPts = rotated.map { p in
            ShareProjectedPoint(
                x: offX + (p.x - minRx) * scale,
                y: offY + (p.y - minRy) * scale
            )
        }

        let firstY = screenPts.first?.y ?? (slotY + slotH / 2.0)
        let lastY = screenPts.last?.y ?? (slotY + slotH / 2.0)

        return ShareRouteTraceLayout(
            points: screenPts,
            badgeLeftX: 126.0,
            badgeLeftY: max(700.0, min(790.0, firstY)),
            badgeRightX: 954.0,
            badgeRightY: max(700.0, min(790.0, lastY))
        )
    }

    // MARK: - Private Helpers

    private static func englishOrdinal(_ day: Int) -> String {
        let suffixes = ["TH", "ST", "ND", "RD"]
        let v = day % 100
        if v >= 11 && v <= 13 {
            return "\(day)TH"
        }
        let idx = v % 10
        let suffix = (idx >= 1 && idx <= 3) ? suffixes[idx] : suffixes[0]
        return "\(day)\(suffix)"
    }

    private static func parseDate(_ raw: String?) -> Date? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let ymd = DateFormatter()
        ymd.calendar = Calendar(identifier: .gregorian)
        ymd.locale = Locale(identifier: "en_US_POSIX")
        ymd.timeZone = TimeZone(identifier: "UTC")
        ymd.dateFormat = "yyyy-MM-dd"
        if let date = ymd.date(from: String(trimmed.prefix(10))) {
            return date
        }

        let iso = ISO8601DateFormatter()
        return iso.date(from: trimmed)
    }
}
