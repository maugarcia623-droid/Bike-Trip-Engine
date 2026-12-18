import Foundation

// MARK: - Stamp Visual Styles & Brand Palettes

/// Four vibrant metric-driven stamp silhouettes lifted directly from Cadence's Figma set (`294:401`):
/// Distance (sunburst diamond), Elapsed Time (rounded hexagon), Speed (upright shield), and Elevation (circle-hexagon).
public enum PassportStampStyle: String, Codable, Sendable, CaseIterable, Identifiable {
    /// Wide sunburst diamond-lozenge highlighting distance & split year (`1.59 : 1`).
    case distance = "distance"
    /// Horizontal-point rounded hexagon with inner stopwatch medallion (`1.25 : 1`).
    case elapsedTime = "elapsed-time"
    /// Tall rounded upright shield highlighting average pace (`0.74 : 1`).
    case speed = "speed"
    /// Crisp circle framing a soft cream hexagon with snow-capped mountain & elevation gain (`1 : 1`).
    case elevation = "elevation"

    public var id: String { rawValue }

    /// Native Figma width-to-height aspect ratio so every stamp preserves its exact silhouette.
    public var aspectRatio: Double {
        switch self {
        case .distance: return 722.57 / 455.64
        case .elapsedTime: return 570.15 / 455.64
        case .speed: return 337.89 / 455.64
        case .elevation: return 1.0
        }
    }

    /// Signature Cadence brand color assigned to each metric stamp in Figma.
    public var signaturePalette: PassportInkColor {
        switch self {
        case .distance: return .volt
        case .elapsedTime: return .sky
        case .speed: return .rose
        case .elevation: return .amber
        }
    }

    public func label(lang: CadenceLang) -> String {
        let isFr = lang == .fr
        switch self {
        case .distance: return isFr ? "Distance" : "Distance"
        case .elapsedTime: return isFr ? "Temps" : "Time"
        case .speed: return isFr ? "Vitesse" : "Speed"
        case .elevation: return isFr ? "Dénivelé" : "Elevation"
        }
    }

    public func shortTag(lang: CadenceLang) -> String {
        let isFr = lang == .fr
        switch self {
        case .distance: return isFr ? "DISTANCE" : "DISTANCE"
        case .elapsedTime: return isFr ? "TEMPS" : "TIME"
        case .speed: return isFr ? "VITESSE" : "SPEED"
        case .elevation: return isFr ? "DÉNIVELÉ" : "ELEVATION"
        }
    }

    /// Decodes both new metric raw keys and legacy V1/V2 vintage raw keys seamlessly.
    public static func fromStoredRaw(_ raw: String) -> PassportStampStyle? {
        if let exact = PassportStampStyle(rawValue: raw) {
            return exact
        }
        switch raw {
        case "brevet-seal": return .distance
        case "alpine-col": return .elevation
        case "cafe-ticket": return .elapsedTime
        case "compass-visa": return .speed
        default: return nil
        }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        guard let mapped = Self.fromStoredRaw(raw) else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unknown PassportStampStyle raw value: \(raw)"
            )
        }
        self = mapped
    }
}

/// Six cohesive 4-tone Cadence brand palettes (`surfaceDefault`, `surfaceLighter`, `surfaceSubtle`, `surfaceDarker`).
/// The first four match the exact Figma tokens for Distance, Time, Speed, and Elevation.
public enum PassportInkColor: String, Codable, Sendable, CaseIterable, Identifiable {
    case volt
    case sky
    case rose
    case amber
    case emerald
    case purple

    public var id: String { rawValue }

    /// Vibrant primary outer stamp body color (Light Mode).
    public var surfaceDefaultHex: String {
        switch self {
        case .volt: return "#F2F455"
        case .sky: return "#0EA5E9"
        case .rose: return "#F43F5E"
        case .amber: return "#F59E0B"
        case .emerald: return "#10B981"
        case .purple: return "#9333EA"
        }
    }

    /// Rich dark-edition outer stamp body color (OLED Dark Mode).
    public var surfaceDarkModeHex: String {
        switch self {
        case .volt: return "#34380A"
        case .sky: return "#0D4E78"
        case .rose: return "#61132A"
        case .amber: return "#613507"
        case .emerald: return "#0A4C39"
        case .purple: return "#441773"
        }
    }

    /// Lighter rim / highlight / snow-peak accent token (Light Mode).
    public var surfaceLighterHex: String {
        switch self {
        case .volt: return "#F8FA99"
        case .sky: return "#7DD3FC"
        case .rose: return "#FFA6AB"
        case .amber: return "#FFCC91"
        case .emerald: return "#86EFAC"
        case .purple: return "#D8B4FE"
        }
    }

    /// Rich rim / highlight / snow-peak accent token (OLED Dark Mode).
    public var surfaceDarkModeLighterHex: String {
        switch self {
        case .volt: return "#5F6612"
        case .sky: return "#1D7BB0"
        case .rose: return "#A32446"
        case .amber: return "#B4630E"
        case .emerald: return "#148766"
        case .purple: return "#7832C2"
        }
    }

    /// Soft subtle inner medallion / pill fill token (Light Mode).
    public var surfaceSubtleHex: String {
        switch self {
        case .volt: return "#FAFCDB"
        case .sky: return "#E9F6FF"
        case .rose: return "#FFEFEF"
        case .amber: return "#FFF4E8"
        case .emerald: return "#ECFDF5"
        case .purple: return "#FAF5FF"
        }
    }

    /// Deep recessed inner medallion / pill fill token (OLED Dark Mode).
    public var surfaceDarkModeSubtleHex: String {
        switch self {
        case .volt: return "#1A1C05"
        case .sky: return "#062338"
        case .rose: return "#2F0914"
        case .amber: return "#2C1703"
        case .emerald: return "#05261D"
        case .purple: return "#220A3A"
        }
    }

    /// Deep high-contrast typography, spoke, and icon ink (Light Mode).
    public var surfaceDarkerHex: String {
        switch self {
        case .volt: return "#616100"
        case .sky: return "#004767"
        case .rose: return "#760021"
        case .amber: return "#684000"
        case .emerald: return "#064E3B"
        case .purple: return "#4C1D95"
        }
    }

    /// Luminous high-contrast typography, spoke, and icon ink (OLED Dark Mode).
    public var surfaceDarkModeDarkerHex: String {
        switch self {
        case .volt: return "#F2F455"
        case .sky: return "#7DD3FC"
        case .rose: return "#FDA4AF"
        case .amber: return "#FCD34D"
        case .emerald: return "#6EE7B7"
        case .purple: return "#D8B4FE"
        }
    }

    /// Foreground accent color used for badges, progress rings, and chips in Light Mode.
    public var lightHex: String {
        switch self {
        case .volt: return "#616100"
        case .sky: return "#0369A1"
        case .rose: return "#BE123C"
        case .amber: return "#B45309"
        case .emerald: return "#047857"
        case .purple: return "#7E22CE"
        }
    }

    /// Foreground accent color used for badges, progress rings, and chips in Dark Mode.
    public var darkHex: String {
        switch self {
        case .volt: return "#F2F455"
        case .sky: return "#38BDF8"
        case .rose: return "#FB7185"
        case .amber: return "#FBBF24"
        case .emerald: return "#34D399"
        case .purple: return "#C084FC"
        }
    }

    /// Soft tinted pill wash for badges & chips in Light Mode.
    public var tintLightHex: String {
        surfaceSubtleHex
    }

    public func label(lang: CadenceLang) -> String {
        let isFr = lang == .fr
        switch self {
        case .volt: return "Volt"
        case .sky: return isFr ? "Ciel" : "Sky"
        case .rose: return "Rose"
        case .amber: return isFr ? "Ambre" : "Amber"
        case .emerald: return isFr ? "Émeraude" : "Emerald"
        case .purple: return isFr ? "Violet" : "Purple"
        }
    }

    /// Decodes both new vibrant brand keys and legacy vintage ink keys cleanly.
    public static func fromStoredRaw(_ raw: String) -> PassportInkColor? {
        if let exact = PassportInkColor(rawValue: raw) {
            return exact
        }
        switch raw {
        case "bordeaux": return .rose
        case "indigo": return .sky
        case "pine": return .emerald
        case "espresso", "terracotta": return .amber
        default: return nil
        }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        guard let mapped = Self.fromStoredRaw(raw) else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unknown PassportInkColor raw value: \(raw)"
            )
        }
        self = mapped
    }
}

/// Optional 1-tap ride vibe / memory chip stamped alongside the rider's custom note.
public enum PassportRideMood: String, Codable, Sendable, CaseIterable, Identifiable {
    case goldenHour = "golden-hour"
    case bakeryMagic = "bakery-magic"
    case tailwindGift = "tailwind-gift"
    case climbingLegs = "climbing-legs"
    case rainWarrior = "rain-warrior"
    case purePeace = "pure-peace"

    public var id: String { rawValue }

    public func label(lang: CadenceLang) -> String {
        let isFr = lang == .fr
        switch self {
        case .goldenHour: return isFr ? "Lumière dorée" : "Golden hour"
        case .bakeryMagic: return isFr ? "Pause boulangerie" : "Bakery magic"
        case .tailwindGift: return isFr ? "Vent de dos" : "Tailwind gift"
        case .climbingLegs: return isFr ? "Jambes de grimpeur" : "Climbing legs"
        case .rainWarrior: return isFr ? "Sous la pluie" : "Rain warrior"
        case .purePeace: return isFr ? "Tête libre" : "Pure peace"
        }
    }

    /// Keyline Duotone icon identifier matching `CadenceIconName` in `CadenceDesignSystem`.
    public var iconName: String {
        switch self {
        case .goldenHour: return "sunHorizon"
        case .bakeryMagic: return "croissant"
        case .tailwindGift: return "wind"
        case .climbingLegs: return "mountain"
        case .rainWarrior: return "cloudRain"
        case .purePeace: return "sparkles"
        }
    }
}

/// Tactile surface finish applied to the stamped badge on passport paper.
public enum PassportInkFinish: String, Codable, Sendable, CaseIterable, Identifiable {
    /// Crisp graphic matte finish on warm cotton paper.
    case matte
    /// Subtle enamel gloss with a quiet satin specular light sweep.
    case glossy
    /// Restrained pearlescent holographic foil shimmer as you tilt.
    case holographic

    public var id: String { rawValue }

    public func label(lang: CadenceLang) -> String {
        let isFr = lang == .fr
        switch self {
        case .matte: return isFr ? "Mat" : "Matte"
        case .glossy: return isFr ? "Verni" : "Glossy"
        case .holographic: return isFr ? "Foil Holo" : "Holo Foil"
        }
    }
}

// MARK: - Persisted Per-Trip Metadata

public struct PassportStampMetadata: Codable, Sendable, Equatable {
    public var isStamped: Bool
    public var stampedDate: String?
    public var style: PassportStampStyle
    public var ink: PassportInkColor
    public var finish: PassportInkFinish
    public var note: String
    public var mood: PassportRideMood?

    public init(
        isStamped: Bool,
        stampedDate: String? = nil,
        style: PassportStampStyle,
        ink: PassportInkColor,
        finish: PassportInkFinish = .glossy,
        note: String = "",
        mood: PassportRideMood? = nil
    ) {
        self.isStamped = isStamped
        self.stampedDate = stampedDate
        self.style = style
        self.ink = ink
        self.finish = finish
        self.note = note
        self.mood = mood
    }
}

// MARK: - Computed Display Stamp & Booklet Summary

public struct RidePassportStamp: Sendable, Equatable, Identifiable {
    public let id: String
    public let tripName: String
    public let subtitle: String
    public let tag: String
    public let serialCode: String
    public let displayDate: String
    public let editorialDayMonth: String
    public let shortWeekdayFullDate: String
    public let yearPrefix: String
    public let yearSuffix: String
    public let rawDateISO: String
    public let distanceKm: Double
    public let elevationGainM: Int
    public let elevationScaleLabel: String?
    public let croissantsEarned: Double
    public let movingTimeSeconds: Double
    public let movingTimeFormatted: String
    public let elapsedClockFull: String
    public let elapsedStopwatchDisplay: String
    public let avgSpeedKmH: Int
    public let avgPowerWatts: Int
    public let temperatureC: Int
    public let windSpeedKmH: Int
    public let windDirectionDegrees: Double
    public let isWindy: Bool
    public let isRainy: Bool
    public let isMultiDay: Bool
    public let stageCount: Int
    public let routePoints: [ShareProjectedPoint]
    public let elevationPoints: [Double]
    public let tiltDegrees: Double
    public let metadata: PassportStampMetadata

    public var isStamped: Bool { metadata.isStamped }

    /// Compact numeric distance without unit (`"132"` or `"73.4"`) for stacked stamp pills.
    public var distanceValueOnly: String {
        if distanceKm >= 100 || abs(distanceKm.rounded() - distanceKm) < 0.05 {
            return "\(Int(distanceKm.rounded()))"
        }
        return String(format: "%.1f", distanceKm)
    }

    public var formattedDistance: String {
        "\(distanceValueOnly) km"
    }

    public var formattedCroissants: String {
        if abs(croissantsEarned.rounded() - croissantsEarned) < 0.05 {
            return "\(Int(croissantsEarned.rounded()))"
        }
        return String(format: "%.1f", croissantsEarned)
    }
}

public struct PassportMilestone: Sendable, Equatable, Identifiable {
    public let id: String
    public let title: String
    public let detail: String
    public let progressLabel: String
    public let progressFraction: Double
    public let isUnlocked: Bool
    public let ink: PassportInkColor
    public let iconName: String

    public init(
        id: String,
        title: String,
        detail: String,
        progressLabel: String,
        progressFraction: Double,
        isUnlocked: Bool,
        ink: PassportInkColor,
        iconName: String
    ) {
        self.id = id
        self.title = title
        self.detail = detail
        self.progressLabel = progressLabel
        self.progressFraction = max(0, min(1, progressFraction))
        self.isUnlocked = isUnlocked
        self.ink = ink
        self.iconName = iconName
    }
}

public struct RidePassportSummary: Sendable, Equatable {
    public let riderName: String
    public let passportNumber: String
    public let stampedCount: Int
    public let totalTripsCount: Int
    public let totalDistanceKm: Double
    public let totalElevationGainM: Int
    public let totalElevationScaleLabel: String?
    public let totalCroissantsEarned: Double
    public let totalMovingHours: Double
    public let uniqueInksCollected: Int
    public let milestones: [PassportMilestone]

    public var unlockedMilestonesCount: Int {
        milestones.filter(\.isUnlocked).count
    }
}

public struct RidePassportBooklet: Sendable, Equatable {
    public let summary: RidePassportSummary
    public let stamps: [RidePassportStamp]

    public var stampedRides: [RidePassportStamp] {
        stamps.filter(\.isStamped)
    }

    public var unstampedRides: [RidePassportStamp] {
        stamps.filter { !$0.isStamped }
    }
}

// MARK: - RidePassportEngine

/// Pure Swift 6 engine powering Cadence's Collectible Ride Passport & Vibrant Metric Stamps.
/// Persists all stamp attributes cleanly inside `TripProfile.ruleSettings.extraSettings`
/// so stamps work offline and sync automatically with zero database migrations.
public enum RidePassportEngine {
    public enum StorageKey {
        public static let isStamped = "passport.stamped"
        public static let stampedDate = "passport.stampedAt"
        public static let style = "passport.style"
        public static let ink = "passport.ink"
        public static let finish = "passport.finish"
        public static let note = "passport.note"
        public static let mood = "passport.mood"
    }

    // MARK: - Persistence on TripProfile

    /// Reads persisted stamp metadata from a trip, falling back to smart standout-stat defaults
    /// and transparently migrating any legacy vintage style/ink keys.
    public static func readMetadata(
        from trip: TripProfile,
        physics: PhysicsCalculationResult? = nil
    ) -> PassportStampMetadata {
        let settings = trip.ruleSettings
        let isStamped = settings?.ruleValue(forKey: StorageKey.isStamped)?.boolValue ?? false
        let stampedDate = settings?.ruleValue(forKey: StorageKey.stampedDate)?.stringValue
        let styleRaw = settings?.ruleValue(forKey: StorageKey.style)?.stringValue
        let inkRaw = settings?.ruleValue(forKey: StorageKey.ink)?.stringValue
        let finishRaw = settings?.ruleValue(forKey: StorageKey.finish)?.stringValue
        let note = settings?.ruleValue(forKey: StorageKey.note)?.stringValue ?? ""
        let moodRaw = settings?.ruleValue(forKey: StorageKey.mood)?.stringValue

        let resolvedStyle = styleRaw.flatMap(PassportStampStyle.fromStoredRaw)
            ?? suggestedStyle(for: trip, physics: physics)
        let resolvedInk = inkRaw.flatMap(PassportInkColor.fromStoredRaw)
            ?? resolvedStyle.signaturePalette
        let resolvedFinish = finishRaw.flatMap(PassportInkFinish.init(rawValue:))
            ?? suggestedFinish(for: trip)
        let resolvedMood = moodRaw.flatMap(PassportRideMood.init(rawValue:))

        return PassportStampMetadata(
            isStamped: isStamped,
            stampedDate: (stampedDate?.isEmpty == false) ? stampedDate : nil,
            style: resolvedStyle,
            ink: resolvedInk,
            finish: resolvedFinish,
            note: note,
            mood: resolvedMood
        )
    }

    /// Returns a copy of `trip` with updated passport stamp metadata encoded into `ruleSettings`.
    public static func applying(_ metadata: PassportStampMetadata, to trip: TripProfile) -> TripProfile {
        var copy = trip
        var settings = copy.ruleSettings ?? LogisticsSettings()

        settings.setRuleValue(.bool(metadata.isStamped), forKey: StorageKey.isStamped)
        if let date = metadata.stampedDate, !date.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            settings.setRuleValue(.string(date), forKey: StorageKey.stampedDate)
        } else {
            settings.setRuleValue(nil, forKey: StorageKey.stampedDate)
        }
        settings.setRuleValue(.string(metadata.style.rawValue), forKey: StorageKey.style)
        settings.setRuleValue(.string(metadata.ink.rawValue), forKey: StorageKey.ink)
        settings.setRuleValue(.string(metadata.finish.rawValue), forKey: StorageKey.finish)

        let trimmedNote = metadata.note.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedNote.isEmpty {
            settings.setRuleValue(.string(trimmedNote), forKey: StorageKey.note)
        } else {
            settings.setRuleValue(nil, forKey: StorageKey.note)
        }

        if let mood = metadata.mood {
            settings.setRuleValue(.string(mood.rawValue), forKey: StorageKey.mood)
        } else {
            settings.setRuleValue(nil, forKey: StorageKey.mood)
        }

        copy.ruleSettings = settings
        return copy
    }

    /// Smart default stamp metric auto-selected from the ride's standout achievement:
    /// - Steep or big climbing → `.elevation`
    /// - Fast tempo/sportive pace → `.speed`
    /// - Long duration saddle day or multi-day tour → `.elapsedTime`
    /// - Classic mileage or distance milestone → `.distance`
    public static func suggestedStyle(
        for trip: TripProfile,
        physics: PhysicsCalculationResult? = nil
    ) -> PassportStampStyle {
        let distKm = max(0.1, trip.route.distanceKm)
        let elevM = trip.route.elevationGainM ?? 0
        let climbDensity = elevM / distKm
        let effectiveSpeed = physics?.effectiveSpeedKmH ?? trip.route.targetSpeedKmH
        let movingSeconds = physics?.movingTimeSeconds ?? (distKm / max(8.0, effectiveSpeed) * 3600.0)
        let tag = trip.tag.uppercased()

        if elevM >= 550 || (elevM >= 250 && climbDensity >= 12.0) {
            return .elevation
        }
        if effectiveSpeed >= 26.0 || (tag == "SPORT" || tag == "SPORTIVE") && effectiveSpeed >= 24.5 {
            return .speed
        }
        if movingSeconds >= 3.5 * 3600.0 || (trip.stages?.count ?? 0) > 1 {
            return .elapsedTime
        }
        return .distance
    }

    /// Smart default tactile finish: epic distances (100+ km) or big climbs debut in subtle Holo Foil;
    /// everyday rides debut in subtle Glossy enamel so the tilt sheen shines right away.
    public static func suggestedFinish(for trip: TripProfile) -> PassportInkFinish {
        let elev = trip.route.elevationGainM ?? 0
        if trip.route.distanceKm >= 100 || elev >= 1000 || (trip.stages?.count ?? 0) > 1 {
            return .holographic
        }
        return .glossy
    }

    /// Smart default color palette matching the ride's standout Figma stamp color.
    public static func suggestedInk(
        for trip: TripProfile,
        physics: PhysicsCalculationResult? = nil
    ) -> PassportInkColor {
        suggestedStyle(for: trip, physics: physics).signaturePalette
    }

    // MARK: - Single Stamp & Booklet Construction

    public static func buildStamp(
        for trip: TripProfile,
        riderSpecs: RiderBikeSpecs,
        lang: CadenceLang,
        now: Date = Date()
    ) -> RidePassportStamp {
        let extraBuffer = ArchetypeChipsEngine.getChipsExtraBufferMinutes(for: trip)
        let physics = PhysicsEngine.calculatePhysics(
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
        let metadata = readMetadata(from: trip, physics: physics)

        let rawDate = metadata.stampedDate
            ?? trip.departureDate
            ?? trip.stages?.first?.departureDate
            ?? isoDayString(now)
        let cleanISO = String(rawDate.prefix(10))

        let elevM = max(0, Int((trip.route.elevationGainM ?? 0).rounded()))
        let elevScale = WindInsightsEngine.formatElevationRealWorldScale(meters: Double(elevM), lang: lang)
        let croissantsRaw = max(0.0, physics.totalKcalBurn / 260.0)
        let croissants = ((croissantsRaw * 10.0).rounded()) / 10.0

        let stageCount = max(1, trip.stages?.count ?? 1)
        let isMultiDay = stageCount > 1

        let subtitle: String = {
            let o = (trip.route.origin ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let d = (trip.route.destination ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !o.isEmpty && !d.isEmpty && o.lowercased() != d.lowercased() {
                return "\(o) → \(d)"
            }
            if !d.isEmpty { return d }
            if !o.isEmpty { return o }
            return trip.tag.uppercased()
        }()

        let hash = stableHash(trip.id)
        let serialNum = Int((hash % 899) + 100)
        let serialCode = String(format: "CAD-%03d", serialNum)

        // Subtle organic sticker tilt between -3.8° and +3.8°
        let tiltBucket = Double(Int(hash % 77) - 38) / 10.0

        let windSpeed = Int(round(max(trip.weather.baseWindSpeedKmH, abs(trip.weather.effectiveHeadwindKmH ?? 0))))
        let isWindy = windSpeed >= 20 || trip.weather.estuaryGustKmH >= 32
        let isRainy = trip.weather.precipitationRiskPercent >= 45 || (trip.weather.recentPrecipitationMm ?? 0) >= 1.0
        let yearParts = splitYearDigits(cleanISO, fallbackDate: now)
        let clockFormatted = formatElapsedClock(seconds: physics.movingTimeSeconds)

        return RidePassportStamp(
            id: trip.id,
            tripName: trip.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? (lang == .fr ? "Sortie sans titre" : "Untitled Ride")
                : trip.name,
            subtitle: subtitle,
            tag: trip.tag.uppercased(),
            serialCode: serialCode,
            displayDate: formatStampDate(cleanISO, lang: lang),
            editorialDayMonth: formatEditorialDayMonth(cleanISO, lang: lang),
            shortWeekdayFullDate: formatShortWeekdayFullDate(cleanISO, lang: lang),
            yearPrefix: yearParts.prefix,
            yearSuffix: yearParts.suffix,
            rawDateISO: cleanISO,
            distanceKm: max(0, ((trip.route.distanceKm * 10.0).rounded()) / 10.0),
            elevationGainM: elevM,
            elevationScaleLabel: elevScale,
            croissantsEarned: croissants,
            movingTimeSeconds: physics.movingTimeSeconds,
            movingTimeFormatted: physics.movingTimeFormatted,
            elapsedClockFull: clockFormatted.colonClock,
            elapsedStopwatchDisplay: clockFormatted.stopwatchClock,
            avgSpeedKmH: max(1, Int(physics.effectiveSpeedKmH.rounded())),
            avgPowerWatts: max(0, Int(physics.legWatts.rounded())),
            temperatureC: Int(trip.weather.temperatureC.rounded()),
            windSpeedKmH: windSpeed,
            windDirectionDegrees: trip.weather.windDirectionDegrees,
            isWindy: isWindy,
            isRainy: isRainy,
            isMultiDay: isMultiDay,
            stageCount: stageCount,
            routePoints: normalizedRouteSilhouette(from: trip.route.coordinates, seed: hash),
            elevationPoints: normalizedElevationSilhouette(from: trip.route.elevationProfile, gainM: elevM, seed: hash),
            tiltDegrees: tiltBucket,
            metadata: metadata
        )
    }

    public static func buildBooklet(
        trips: [TripProfile],
        riderSpecs: RiderBikeSpecs,
        riderName: String?,
        lang: CadenceLang,
        now: Date = Date()
    ) -> RidePassportBooklet {
        let allStamps = trips.map { buildStamp(for: $0, riderSpecs: riderSpecs, lang: lang, now: now) }

        // Sort: Stamped rides first (most recently stamped/ridden first), then unstamped rides.
        let sortedStamps = allStamps.sorted { lhs, rhs in
            if lhs.isStamped != rhs.isStamped {
                return lhs.isStamped && !rhs.isStamped
            }
            if lhs.rawDateISO != rhs.rawDateISO {
                return lhs.rawDateISO > rhs.rawDateISO
            }
            return lhs.tripName.localizedCaseInsensitiveCompare(rhs.tripName) == .orderedAscending
        }

        let stamped = sortedStamps.filter(\.isStamped)
        let totalKm = stamped.reduce(0.0) { $0 + $1.distanceKm }
        let totalElev = stamped.reduce(0) { $0 + $1.elevationGainM }
        let totalCroissants = ((stamped.reduce(0.0) { $0 + $1.croissantsEarned } * 10.0).rounded()) / 10.0
        let totalHours = stamped.reduce(0.0) { $0 + $1.movingTimeSeconds } / 3600.0
        let uniqueInks = Set(stamped.map(\.metadata.ink)).count

        let cleanName = (riderName ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let displayRider = cleanName.isEmpty
            ? (lang == .fr ? "Cycliste Cadence" : "Cadence Rider")
            : cleanName

        let passportHash = stableHash(displayRider + "::cadence-brevet")
        let year = Calendar(identifier: .gregorian).component(.year, from: now)
        let passportNumber = String(format: "CAD-%d-%04d", year, Int(passportHash % 10_000))

        let milestones = buildMilestones(
            stamped: stamped,
            totalKm: totalKm,
            totalElevM: totalElev,
            totalCroissants: totalCroissants,
            lang: lang
        )

        let summary = RidePassportSummary(
            riderName: displayRider,
            passportNumber: passportNumber,
            stampedCount: stamped.count,
            totalTripsCount: sortedStamps.count,
            totalDistanceKm: ((totalKm * 10.0).rounded()) / 10.0,
            totalElevationGainM: totalElev,
            totalElevationScaleLabel: WindInsightsEngine.formatElevationRealWorldScale(
                meters: Double(totalElev),
                lang: lang
            ),
            totalCroissantsEarned: totalCroissants,
            totalMovingHours: ((totalHours * 10.0).rounded()) / 10.0,
            uniqueInksCollected: uniqueInks,
            milestones: milestones
        )

        return RidePassportBooklet(summary: summary, stamps: sortedStamps)
    }

    // MARK: - Collectible Brevet Milestones

    private static func buildMilestones(
        stamped: [RidePassportStamp],
        totalKm: Double,
        totalElevM: Int,
        totalCroissants: Double,
        lang: CadenceLang
    ) -> [PassportMilestone] {
        let isFr = lang == .fr
        let count = stamped.count
        let windyCount = stamped.filter(\.isWindy).count
        let multiDayCount = stamped.filter(\.isMultiDay).count
        let notedCount = stamped.filter { !$0.metadata.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.count

        return [
            PassportMilestone(
                id: "first-ink",
                title: isFr ? "Première encre" : "First Ink",
                detail: isFr
                    ? "Tamponne ta toute première sortie dans le carnet."
                    : "Press your very first ride stamp into the booklet.",
                progressLabel: "\(min(count, 1))/1",
                progressFraction: count >= 1 ? 1.0 : 0.0,
                isUnlocked: count >= 1,
                ink: .rose,
                iconName: "sparkles"
            ),
            PassportMilestone(
                id: "century-passport",
                title: isFr ? "Cap des 100 km" : "100 km Club",
                detail: isFr
                    ? "Cumule 100 km de sorties tamponnées."
                    : "Collect 100 km of stamped rides in your passport.",
                progressLabel: "\(Int(min(totalKm, 100).rounded()))/100 km",
                progressFraction: totalKm / 100.0,
                isUnlocked: totalKm >= 100.0,
                ink: .sky,
                iconName: "route"
            ),
            PassportMilestone(
                id: "croissant-club",
                title: isFr ? "Club Croissant" : "Croissant Club",
                detail: isFr
                    ? "Gagne au moins 10 croissants sur tes sorties tamponnées."
                    : "Earn at least 10 croissants across your stamped rides.",
                progressLabel: String(format: "%.0f/10", min(totalCroissants, 10)),
                progressFraction: totalCroissants / 10.0,
                isUnlocked: totalCroissants >= 10.0,
                ink: .amber,
                iconName: "croissant"
            ),
            PassportMilestone(
                id: "eiffel-climber",
                title: isFr ? "Tour Eiffel" : "Eiffel Climber",
                detail: isFr
                    ? "Grimpe l’équivalent de la Tour Eiffel (+300 m D+)."
                    : "Climb the height of the Eiffel Tower (+300 m gain).",
                progressLabel: "\(min(totalElevM, 300))/300 m",
                progressFraction: Double(totalElevM) / 300.0,
                isUnlocked: totalElevM >= 300,
                ink: .amber,
                iconName: "mountain"
            ),
            PassportMilestone(
                id: "ventoux-legend",
                title: isFr ? "Mont Ventoux" : "Ventoux Scale",
                detail: isFr
                    ? "Cumule 1 610 m de dénivelé positif — la hauteur du Géant."
                    : "Accumulate 1,610 m of climbing — a full Mont Ventoux.",
                progressLabel: "\(min(totalElevM, 1610))/1610 m",
                progressFraction: Double(totalElevM) / 1610.0,
                isUnlocked: totalElevM >= 1610,
                ink: .volt,
                iconName: "mountains"
            ),
            PassportMilestone(
                id: "wind-tamer",
                title: isFr ? "Dompteur de vent" : "Wind Tamer",
                detail: isFr
                    ? "Tamponne une sortie courue par vent soutenu (≥ 20 km/h)."
                    : "Stamp a ride completed in brisk wind (≥ 20 km/h).",
                progressLabel: "\(min(windyCount, 1))/1",
                progressFraction: windyCount >= 1 ? 1.0 : 0.0,
                isUnlocked: windyCount >= 1,
                ink: .emerald,
                iconName: "wind"
            ),
            PassportMilestone(
                id: "storyteller",
                title: isFr ? "Carnet vivant" : "Memory Keeper",
                detail: isFr
                    ? "Ajoute une note souvenir sur 3 sorties tamponnées."
                    : "Jot down a 1-line memory note on 3 stamped rides.",
                progressLabel: "\(min(notedCount, 3))/3",
                progressFraction: Double(notedCount) / 3.0,
                isUnlocked: notedCount >= 3,
                ink: .purple,
                iconName: "feather"
            ),
            PassportMilestone(
                id: "grand-tourer",
                title: isFr ? "Grand Voyageur" : "Multi-Day Tourer",
                detail: isFr
                    ? "Tamponne une aventure de plusieurs jours."
                    : "Stamp a multi-day bikepacking or touring adventure.",
                progressLabel: "\(min(multiDayCount, 1))/1",
                progressFraction: multiDayCount >= 1 ? 1.0 : 0.0,
                isUnlocked: multiDayCount >= 1,
                ink: .emerald,
                iconName: "tent"
            ),
        ]
    }

    // MARK: - Geometry Normalization (Route & Elevation Silhouettes)

    public static func normalizedRouteSilhouette(
        from coordinates: [LatLon]?,
        seed: UInt64 = 42
    ) -> [ShareProjectedPoint] {
        guard let raw = coordinates, raw.count >= 2 else {
            return fallbackScenicLoop(seed: seed)
        }

        let sampled: [LatLon]
        if raw.count > 72 {
            let step = Double(raw.count - 1) / 71.0
            sampled = (0..<72).map { i in
                let idx = min(raw.count - 1, Int((Double(i) * step).rounded()))
                return raw[idx]
            }
        } else {
            sampled = raw
        }

        let avgLat = sampled.reduce(0.0) { $0 + $1.lat } / Double(sampled.count)
        let cosLat = max(0.25, cos(avgLat * .pi / 180.0))

        let xs = sampled.map { $0.lon * cosLat }
        let ys = sampled.map { -$0.lat }

        guard let minX = xs.min(), let maxX = xs.max(),
              let minY = ys.min(), let maxY = ys.max() else {
            return fallbackScenicLoop(seed: seed)
        }

        let spanX = max(1e-6, maxX - minX)
        let spanY = max(1e-6, maxY - minY)
        let maxSpan = max(spanX, spanY)

        let scale = 0.76 / maxSpan
        let offsetX = (1.0 - spanX * scale) / 2.0
        let offsetY = (1.0 - spanY * scale) / 2.0

        return zip(xs, ys).map { x, y in
            ShareProjectedPoint(
                x: offsetX + (x - minX) * scale,
                y: offsetY + (y - minY) * scale
            )
        }
    }

    public static func normalizedElevationSilhouette(
        from profile: [ElevationProfilePoint]?,
        gainM: Int,
        seed: UInt64 = 42
    ) -> [Double] {
        if let profile, profile.count >= 3 {
            let targetCount = min(28, profile.count)
            let step = Double(profile.count - 1) / Double(max(1, targetCount - 1))
            let values: [Double] = (0..<targetCount).map { i in
                let idx = min(profile.count - 1, Int((Double(i) * step).rounded()))
                return profile[idx].eleM
            }
            let minEle = values.min() ?? 0
            let maxEle = values.max() ?? 1
            let span = max(12.0, maxEle - minEle)
            return values.map { val in
                0.15 + ((val - minEle) / span) * 0.78
            }
        }

        let count = 20
        let amplitude = min(0.75, max(0.22, Double(gainM) / 900.0))
        let phase = Double(seed % 100) / 100.0 * .pi
        return (0..<count).map { i in
            let t = Double(i) / Double(count - 1)
            let envelope = sin(t * .pi)
            let ridge = 0.55 * sin(t * .pi * 2.0 + phase) + 0.45 * sin(t * .pi * 3.5 + 0.6)
            let normalized = max(0.0, min(1.0, envelope * (0.62 + 0.38 * ridge)))
            return 0.16 + normalized * amplitude
        }
    }

    private static func fallbackScenicLoop(seed: UInt64) -> [ShareProjectedPoint] {
        let variant = Int(seed % 3)
        switch variant {
        case 0:
            return [
                ShareProjectedPoint(x: 0.20, y: 0.72),
                ShareProjectedPoint(x: 0.24, y: 0.42),
                ShareProjectedPoint(x: 0.40, y: 0.22),
                ShareProjectedPoint(x: 0.66, y: 0.20),
                ShareProjectedPoint(x: 0.82, y: 0.36),
                ShareProjectedPoint(x: 0.78, y: 0.64),
                ShareProjectedPoint(x: 0.56, y: 0.78),
                ShareProjectedPoint(x: 0.32, y: 0.78),
                ShareProjectedPoint(x: 0.22, y: 0.72),
            ]
        case 1:
            return [
                ShareProjectedPoint(x: 0.16, y: 0.74),
                ShareProjectedPoint(x: 0.30, y: 0.56),
                ShareProjectedPoint(x: 0.48, y: 0.58),
                ShareProjectedPoint(x: 0.62, y: 0.34),
                ShareProjectedPoint(x: 0.84, y: 0.24),
            ]
        default:
            return [
                ShareProjectedPoint(x: 0.18, y: 0.62),
                ShareProjectedPoint(x: 0.28, y: 0.30),
                ShareProjectedPoint(x: 0.50, y: 0.38),
                ShareProjectedPoint(x: 0.72, y: 0.24),
                ShareProjectedPoint(x: 0.84, y: 0.50),
                ShareProjectedPoint(x: 0.68, y: 0.76),
                ShareProjectedPoint(x: 0.46, y: 0.68),
                ShareProjectedPoint(x: 0.24, y: 0.74),
                ShareProjectedPoint(x: 0.18, y: 0.62),
            ]
        }
    }

    // MARK: - Editorial Date, Year Split & Elapsed Clock Formatting

    /// Formats `movingTimeSeconds` into crisp tabular `HH:MM:SS` (for Speed) and `HH:MM.SS` (for Time).
    public static func formatElapsedClock(seconds: Double) -> (colonClock: String, stopwatchClock: String) {
        let totalSec = max(0, Int(seconds.rounded()))
        let hrs = totalSec / 3600
        let mins = (totalSec % 3600) / 60
        let secs = totalSec % 60
        let colon = String(format: "%02d:%02d:%02d", hrs, mins, secs)
        let stopwatch = String(format: "%02d:%02d.%02d", hrs, mins, secs)
        return (colon, stopwatch)
    }

    /// Splits a 4-digit ISO year (`"2026-03-24"`) into `("20", "26")` for the Distance sunburst circles.
    public static func splitYearDigits(_ isoDate: String, fallbackDate: Date = Date()) -> (prefix: String, suffix: String) {
        let prefix4 = String(isoDate.prefix(4))
        if prefix4.count == 4, Int(prefix4) != nil {
            return (String(prefix4.prefix(2)), String(prefix4.suffix(2)))
        }
        let year = Calendar(identifier: .gregorian).component(.year, from: fallbackDate)
        let full = String(format: "%04d", year)
        return (String(full.prefix(2)), String(full.suffix(2)))
    }

    /// Formats `"2026-03-24"` as `"TUESDAY 24 MARCH"` (EN) or `"MARDI 24 MARS"` (FR) for the Distance top arc.
    public static func formatEditorialDayMonth(_ isoDate: String, lang: CadenceLang) -> String {
        guard let parts = parseCalendarDateParts(isoDate) else {
            return formatStampDate(isoDate, lang: lang)
        }
        let weekdaysEn = ["SUNDAY", "MONDAY", "TUESDAY", "WEDNESDAY", "THURSDAY", "FRIDAY", "SATURDAY"]
        let weekdaysFr = ["DIMANCHE", "LUNDI", "MARDI", "MERCREDI", "JEUDI", "VENDREDI", "SAMEDI"]
        let monthsEn = ["JANUARY", "FEBRUARY", "MARCH", "APRIL", "MAY", "JUNE", "JULY", "AUGUST", "SEPTEMBER", "OCTOBER", "NOVEMBER", "DECEMBER"]
        let monthsFr = ["JANVIER", "FÉVRIER", "MARS", "AVRIL", "MAI", "JUIN", "JUILLET", "AOÛT", "SEPTEMBRE", "OCTOBRE", "NOVEMBRE", "DÉCEMBRE"]

        let wd = (lang == .fr ? weekdaysFr : weekdaysEn)[parts.weekdayIndex]
        let mo = (lang == .fr ? monthsFr : monthsEn)[parts.month - 1]
        return "\(wd) \(parts.day) \(mo)"
    }

    /// Formats `"2026-03-24"` as `"TUE 24 MARCH 2026"` (EN) or `"MAR 24 MARS 2026"` (FR) for the Time bottom arc.
    public static func formatShortWeekdayFullDate(_ isoDate: String, lang: CadenceLang) -> String {
        guard let parts = parseCalendarDateParts(isoDate) else {
            return formatStampDate(isoDate, lang: lang)
        }
        let shortWdEn = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]
        let shortWdFr = ["DIM", "LUN", "MAR", "MER", "JEU", "VEN", "SAM"]
        let monthsEn = ["JANUARY", "FEBRUARY", "MARCH", "APRIL", "MAY", "JUNE", "JULY", "AUGUST", "SEPTEMBER", "OCTOBER", "NOVEMBER", "DECEMBER"]
        let monthsFr = ["JANVIER", "FÉVRIER", "MARS", "AVRIL", "MAI", "JUIN", "JUILLET", "AOÛT", "SEPTEMBRE", "OCTOBRE", "NOVEMBRE", "DÉCEMBRE"]

        let wd = (lang == .fr ? shortWdFr : shortWdEn)[parts.weekdayIndex]
        let mo = (lang == .fr ? monthsFr : monthsEn)[parts.month - 1]
        return "\(wd) \(parts.day) \(mo) \(parts.year)"
    }

    private static func parseCalendarDateParts(_ isoDate: String) -> (year: Int, month: Int, day: Int, weekdayIndex: Int)? {
        let parts = isoDate.prefix(10).split(separator: "-")
        guard parts.count == 3,
              let year = Int(parts[0]),
              let month = Int(parts[1]),
              let day = Int(parts[2]),
              (1...12).contains(month),
              (1...31).contains(day) else {
            return nil
        }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = day
        comps.hour = 12
        guard let date = cal.date(from: comps) else { return nil }
        let weekday = cal.component(.weekday, from: date) // 1 = Sun ... 7 = Sat
        return (year, month, day, max(0, min(6, weekday - 1)))
    }

    public static func formatStampDate(_ isoDate: String, lang: CadenceLang) -> String {
        let parts = isoDate.prefix(10).split(separator: "-")
        guard parts.count == 3,
              let year = Int(parts[0]),
              let month = Int(parts[1]),
              let day = Int(parts[2]),
              (1...12).contains(month),
              (1...31).contains(day) else {
            return isoDate.uppercased()
        }

        let monthsEn = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
        let monthsFr = ["JAN", "FÉV", "MAR", "AVR", "MAI", "JUN", "JUL", "AOÛT", "SEP", "OCT", "NOV", "DÉC"]
        let mStr = (lang == .fr ? monthsFr : monthsEn)[month - 1]
        return String(format: "%02d %@ %d", day, mStr, year)
    }

    public static func isoDayString(_ date: Date) -> String {
        let fmt = DateFormatter()
        fmt.calendar = Calendar(identifier: .gregorian)
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.dateFormat = "yyyy-MM-dd"
        return fmt.string(from: date)
    }

    /// Deterministic FNV-1a 64-bit hash so stamp tilt & serials stay identical across app launches.
    public static func stableHash(_ input: String) -> UInt64 {
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in input.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 1_099_511_628_211
        }
        return hash
    }
}
