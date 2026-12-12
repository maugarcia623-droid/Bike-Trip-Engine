import Foundation

// MARK: - Stamp Visual Styles & Ink Palettes

/// Four vintage rubber-stamp silhouettes rendered inside Cadence's Ride Passport.
public enum PassportStampStyle: String, Codable, Sendable, CaseIterable, Identifiable {
    /// Classic serrated circular French brevet / postage cancellation seal with curved perimeter text.
    case brevetSeal = "brevet-seal"
    /// Octagonal Alpine Col summit pass seal highlighting the elevation ridge silhouette.
    case alpineCol = "alpine-col"
    /// Vintage perforated bakery & café ticket with side notches and croissant badge.
    case cafeTicket = "cafe-ticket"
    /// Double-framed customs visa stamp with corner stars, compass vector, and route trace.
    case compassVisa = "compass-visa"

    public var id: String { rawValue }

    public func label(lang: CadenceLang) -> String {
        let isFr = lang == .fr
        switch self {
        case .brevetSeal: return isFr ? "Sceau Brevet" : "Brevet Seal"
        case .alpineCol: return isFr ? "Col Alpin" : "Alpine Col"
        case .cafeTicket: return isFr ? "Ticket Café" : "Café Ticket"
        case .compassVisa: return isFr ? "Visa Boussole" : "Compass Visa"
        }
    }

    public func shortTag(lang: CadenceLang) -> String {
        let isFr = lang == .fr
        switch self {
        case .brevetSeal: return isFr ? "BREVET" : "BREVET"
        case .alpineCol: return isFr ? "SOMMET" : "SUMMIT"
        case .cafeTicket: return isFr ? "CAFÉ" : "CAFÉ"
        case .compassVisa: return isFr ? "VISA" : "VISA"
        }
    }
}

/// Six tactile rubber-stamp ink pad palettes tuned for both warm passport paper and OLED dark mode.
public enum PassportInkColor: String, Codable, Sendable, CaseIterable, Identifiable {
    case bordeaux
    case indigo
    case pine
    case espresso
    case terracotta
    case volt

    public var id: String { rawValue }

    public var lightHex: String {
        switch self {
        case .bordeaux: return "#8C2338"
        case .indigo: return "#1E3A8A"
        case .pine: return "#166534"
        case .espresso: return "#6B3F1D"
        case .terracotta: return "#B44318"
        case .volt: return "#4D5200"
        }
    }

    public var darkHex: String {
        switch self {
        case .bordeaux: return "#F28499"
        case .indigo: return "#85ADFF"
        case .pine: return "#64E396"
        case .espresso: return "#E6B27E"
        case .terracotta: return "#FF9A70"
        case .volt: return "#F2F455"
        }
    }

    public var tintLightHex: String {
        switch self {
        case .bordeaux: return "#FDF2F4"
        case .indigo: return "#EFF4FF"
        case .pine: return "#ECFDF3"
        case .espresso: return "#FAF5EE"
        case .terracotta: return "#FFF3ED"
        case .volt: return "#FAFFCB"
        }
    }

    public func label(lang: CadenceLang) -> String {
        let isFr = lang == .fr
        switch self {
        case .bordeaux: return isFr ? "Bordeaux" : "Bordeaux"
        case .indigo: return isFr ? "Indigo" : "Indigo"
        case .pine: return isFr ? "Forêt" : "Pine"
        case .espresso: return isFr ? "Café" : "Espresso"
        case .terracotta: return isFr ? "Terre cuite" : "Terracotta"
        case .volt: return isFr ? "Volt" : "Volt"
        }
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

/// Surface finish applied to the stamped ink when pressed onto passport paper.
public enum PassportInkFinish: String, Codable, Sendable, CaseIterable, Identifiable {
    /// Classic hand-pressed vintage rubber stamp ink on cotton paper.
    case matte
    /// Raised glossy enamel lacquer with a crisp specular light sweep.
    case glossy
    /// Prismatic metallic holographic foil that shifts color as you tilt.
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
    public let rawDateISO: String
    public let distanceKm: Double
    public let elevationGainM: Int
    public let elevationScaleLabel: String?
    public let croissantsEarned: Double
    public let movingTimeSeconds: Double
    public let movingTimeFormatted: String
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

    public var formattedDistance: String {
        if distanceKm >= 100 || abs(distanceKm.rounded() - distanceKm) < 0.05 {
            return "\(Int(distanceKm.rounded())) km"
        }
        return String(format: "%.1f km", distanceKm)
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

/// Pure Swift 6 engine powering Cadence's Collectible Ride Passport & Vintage Stamps.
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

    /// Reads persisted stamp metadata from a trip, falling back to smart ride-matched defaults.
    public static func readMetadata(from trip: TripProfile) -> PassportStampMetadata {
        let settings = trip.ruleSettings
        let isStamped = settings?.ruleValue(forKey: StorageKey.isStamped)?.boolValue ?? false
        let stampedDate = settings?.ruleValue(forKey: StorageKey.stampedDate)?.stringValue
        let styleRaw = settings?.ruleValue(forKey: StorageKey.style)?.stringValue
        let inkRaw = settings?.ruleValue(forKey: StorageKey.ink)?.stringValue
        let finishRaw = settings?.ruleValue(forKey: StorageKey.finish)?.stringValue
        let note = settings?.ruleValue(forKey: StorageKey.note)?.stringValue ?? ""
        let moodRaw = settings?.ruleValue(forKey: StorageKey.mood)?.stringValue

        let resolvedStyle = styleRaw.flatMap(PassportStampStyle.init(rawValue:)) ?? suggestedStyle(for: trip)
        let resolvedInk = inkRaw.flatMap(PassportInkColor.init(rawValue:)) ?? suggestedInk(for: trip)
        let resolvedFinish = finishRaw.flatMap(PassportInkFinish.init(rawValue:)) ?? suggestedFinish(for: trip)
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

    /// Smart default stamp shape picked from the ride's character (climbing, café chips, archetype).
    public static func suggestedStyle(for trip: TripProfile) -> PassportStampStyle {
        let elev = trip.route.elevationGainM ?? 0
        let chips = Set(trip.customChips ?? [])
        let tag = trip.tag.uppercased()

        if elev >= 650 {
            return .alpineCol
        }
        if chips.contains("coffee-stop") || chips.contains("bakery-stop") || tag == "ESCAPADE" && trip.route.distanceKm < 45 {
            return .cafeTicket
        }
        if tag == "BIKEPACKING" || (trip.stages?.count ?? 0) > 1 || chips.contains("gravel-trail-master") {
            return .compassVisa
        }
        return .brevetSeal
    }

    /// Smart default ink finish: epic distances (100+ km) or big climbs default to Holo Foil;
    /// everyday rides default to tactile Glossy lacquer so the tilt sheen shines right away.
    public static func suggestedFinish(for trip: TripProfile) -> PassportInkFinish {
        let elev = trip.route.elevationGainM ?? 0
        if trip.route.distanceKm >= 100 || elev >= 1000 || (trip.stages?.count ?? 0) > 1 {
            return .holographic
        }
        return .glossy
    }

    /// Smart default ink pad color matched to the ride's archetype & character.
    public static func suggestedInk(for trip: TripProfile) -> PassportInkColor {
        let tag = trip.tag.uppercased()
        let chips = Set(trip.customChips ?? [])
        let elev = trip.route.elevationGainM ?? 0

        if elev >= 800 { return .terracotta }
        if chips.contains("coffee-stop") && trip.route.distanceKm < 50 { return .espresso }

        switch tag {
        case "SPORT", "SPORTIVE":
            return .bordeaux
        case "BIKEPACKING", "GRAVEL":
            return .pine
        case "COMMUTE", "VÉLOTAF":
            return .indigo
        case "ESCAPADE":
            return chips.contains("gravel-trail-master") ? .pine : .espresso
        default:
            let idx = Int(stableHash(trip.id) % UInt64(PassportInkColor.allCases.count))
            return PassportInkColor.allCases[idx]
        }
    }

    // MARK: - Single Stamp & Booklet Construction

    public static func buildStamp(
        for trip: TripProfile,
        riderSpecs: RiderBikeSpecs,
        lang: CadenceLang,
        now: Date = Date()
    ) -> RidePassportStamp {
        let metadata = readMetadata(from: trip)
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
        let prefix = lang == .fr ? "CAD" : "CAD"
        let serialCode = String(format: "%@-%03d", prefix, serialNum)

        // Subtle organic rubber-stamp tilt between -3.8° and +3.8°
        let tiltBucket = Double(Int(hash % 77) - 38) / 10.0

        let windSpeed = Int(round(max(trip.weather.baseWindSpeedKmH, abs(trip.weather.effectiveHeadwindKmH ?? 0))))
        let isWindy = windSpeed >= 20 || trip.weather.estuaryGustKmH >= 32
        let isRainy = trip.weather.precipitationRiskPercent >= 45 || (trip.weather.recentPrecipitationMm ?? 0) >= 1.0

        return RidePassportStamp(
            id: trip.id,
            tripName: trip.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? (lang == .fr ? "Sortie sans titre" : "Untitled Ride")
                : trip.name,
            subtitle: subtitle,
            tag: trip.tag.uppercased(),
            serialCode: serialCode,
            displayDate: formatStampDate(cleanISO, lang: lang),
            rawDateISO: cleanISO,
            distanceKm: max(0, ((trip.route.distanceKm * 10.0).rounded()) / 10.0),
            elevationGainM: elevM,
            elevationScaleLabel: elevScale,
            croissantsEarned: croissants,
            movingTimeSeconds: physics.movingTimeSeconds,
            movingTimeFormatted: physics.movingTimeFormatted,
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
                ink: .bordeaux,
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
                ink: .indigo,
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
                ink: .espresso,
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
                ink: .terracotta,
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
                ink: .pine,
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
                ink: .bordeaux,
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
                ink: .pine,
                iconName: "tent"
            ),
        ]
    }

    // MARK: - Geometry Normalization (Route & Elevation Silhouettes)

    /// Projects `[LatLon]` into normalized `(0...1, 0...1)` coordinates preserving aspect ratio,
    /// centered neatly inside the stamp canvas. Falls back to an organic scenic curve when empty.
    public static func normalizedRouteSilhouette(
        from coordinates: [LatLon]?,
        seed: UInt64 = 42
    ) -> [ShareProjectedPoint] {
        guard let raw = coordinates, raw.count >= 2 else {
            return fallbackScenicLoop(seed: seed)
        }

        // Downsample smoothly to <= 72 vertices for crisp stamp ink rendering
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
        let ys = sampled.map { -$0.lat } // Screen Y grows downward

        guard let minX = xs.min(), let maxX = xs.max(),
              let minY = ys.min(), let maxY = ys.max() else {
            return fallbackScenicLoop(seed: seed)
        }

        let spanX = max(1e-6, maxX - minX)
        let spanY = max(1e-6, maxY - minY)
        let maxSpan = max(spanX, spanY)

        // Leave 12% visual breathing room inside the normalized box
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

    /// Normalizes elevation samples into `0.12...0.95` heights for the Alpine Col ridge graphic.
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

        // Graceful synthetic ridge scaled by climb height so flat rides look gentle and big climbs peak cleanly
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
            // Classic looping brevet silhouette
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
            // Out-and-back scenic valley curve
            return [
                ShareProjectedPoint(x: 0.16, y: 0.74),
                ShareProjectedPoint(x: 0.30, y: 0.56),
                ShareProjectedPoint(x: 0.48, y: 0.58),
                ShareProjectedPoint(x: 0.62, y: 0.34),
                ShareProjectedPoint(x: 0.84, y: 0.24),
            ]
        default:
            // Figure-8 rolling hills loop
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

    // MARK: - Formatting & Deterministic Hashing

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
        let monthsFr = ["JAN", "FÉV", "MAR", "AVR", "MAI", "JUN", "JUL", "AOÛ", "SEP", "OCT", "NOV", "DÉC"]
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
