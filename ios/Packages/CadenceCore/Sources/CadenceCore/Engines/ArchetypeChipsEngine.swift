import Foundation

public enum RideArchetype: String, Codable, Sendable, CaseIterable, Equatable {
    case commute = "COMMUTE"
    case bikepacking = "BIKEPACKING"
    case sport = "SPORT"
    case escapade = "ESCAPADE"

    public var labelEn: String {
        switch self {
        case .commute: return "Commute"
        case .bikepacking: return "Bikepacking"
        case .sport: return "Sport"
        case .escapade: return "Escapade"
        }
    }

    public var labelFr: String {
        switch self {
        case .commute: return "Vélotaf"
        case .bikepacking: return "Bikepacking"
        case .sport: return "Sportive"
        case .escapade: return "Escapade"
        }
    }

    public var storageTag: String {
        switch self {
        case .commute: return "VÉLOTAF"
        case .bikepacking: return "BIKEPACKING"
        case .sport: return "SPORT"
        case .escapade: return "ESCAPADE"
        }
    }

    public static func fromTag(_ tag: String?, name: String? = nil) -> RideArchetype {
        let cleanTag = normalizeToken(tag)
        if let matched = matchToken(cleanTag) {
            return matched
        }
        let cleanName = normalizeToken(name)
        if let matched = matchToken(cleanName) {
            return matched
        }
        return .commute
    }

    private static func normalizeToken(_ raw: String?) -> String {
        (raw ?? "")
            .folding(options: .diacriticInsensitive, locale: .current)
            .uppercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func matchToken(_ token: String) -> RideArchetype? {
        if token.isEmpty { return nil }
        if token.contains("VELOTAF") || token.contains("COMMUTE") || token.contains("TAF") ||
            token.contains("BOULOT") || token.contains("TRAVAIL") || token.contains("WORK") || token.contains("OFFICE") {
            return .commute
        }
        if token.contains("BIKEPACK") || token.contains("BIVOUAC") || token.contains("ADVENTURE") || token.contains("AVENTURE") {
            return .bikepacking
        }
        if token.contains("SPORT") || token.contains("FONDO") || token.contains("TEMPO") ||
            token.contains("TRAINING") || token.contains("ENTRAINEMENT") || token.contains("CYCLOSPORTIVE") ||
            token.contains("COURSE") || token.contains("RACE") {
            return .sport
        }
        if token.contains("ESCAPADE") || token.contains("HOTEL") || token.contains("LEISURE") ||
            token.contains("WEEKEND") || token.contains("WEEK-END") || token.contains("TOURING") ||
            token.contains("SEJOUR") || token.contains("ECHAPPEE") {
            return .escapade
        }
        return nil
    }
}

public enum ChipSettingFieldType: String, Codable, Sendable, Equatable {
    case time
    case number
    case text
    case boolean
    case select
}

public struct ChipSettingOption: Codable, Sendable, Equatable {
    public var value: String
    public var labelEn: String
    public var labelFr: String

    public init(value: String, labelEn: String, labelFr: String) {
        self.value = value
        self.labelEn = labelEn
        self.labelFr = labelFr
    }
}

public struct ChipPresetSetting: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var labelEn: String
    public var labelFr: String
    public var type: ChipSettingFieldType
    public var defaultValue: RuleSettingValue
    public var options: [ChipSettingOption]?
    public var unit: String?

    public init(
        id: String,
        labelEn: String,
        labelFr: String,
        type: ChipSettingFieldType,
        defaultValue: RuleSettingValue,
        options: [ChipSettingOption]? = nil,
        unit: String? = nil
    ) {
        self.id = id
        self.labelEn = labelEn
        self.labelFr = labelFr
        self.type = type
        self.defaultValue = defaultValue
        self.options = options
        self.unit = unit
    }
}

public struct ArchetypeChipDef: Sendable, Equatable, Identifiable {
    public var id: String
    public var labelEn: String
    public var labelFr: String
    public var archetype: RideArchetype
    public var iconName: String
    public var colorTheme: ChipTheme
    public var descriptionEn: String
    public var descriptionFr: String
    public var ruleTitleEn: String
    public var ruleTitleFr: String
    public var ruleDescriptionEn: String
    public var ruleDescriptionFr: String
    public var settingsFields: [ChipPresetSetting]

    public init(
        id: String,
        labelEn: String,
        labelFr: String,
        archetype: RideArchetype,
        iconName: String,
        colorTheme: ChipTheme,
        descriptionEn: String,
        descriptionFr: String,
        ruleTitleEn: String,
        ruleTitleFr: String,
        ruleDescriptionEn: String,
        ruleDescriptionFr: String,
        settingsFields: [ChipPresetSetting]
    ) {
        self.id = id
        self.labelEn = labelEn
        self.labelFr = labelFr
        self.archetype = archetype
        self.iconName = iconName
        self.colorTheme = colorTheme
        self.descriptionEn = descriptionEn
        self.descriptionFr = descriptionFr
        self.ruleTitleEn = ruleTitleEn
        self.ruleTitleFr = ruleTitleFr
        self.ruleDescriptionEn = ruleDescriptionEn
        self.ruleDescriptionFr = ruleDescriptionFr
        self.settingsFields = settingsFields
    }
}

public enum ArchetypeChipsEngine {
    // MARK: - 37 Canonical Archetype Chips (10 Commute, 9 Bikepacking, 9 Sport, 9 Escapade)

    public static let definitions: [RideArchetype: [ArchetypeChipDef]] = [
        .commute: commuteChips,
        .bikepacking: bikepackingChips,
        .sport: sportChips,
        .escapade: escapadeChips,
    ]

    public static var allDefinitions: [ArchetypeChipDef] {
        RideArchetype.allCases.flatMap { definitions[$0] ?? [] }
    }

    public static func chips(for mode: RideArchetype) -> [ArchetypeChipDef] {
        definitions[mode] ?? commuteChips
    }

    public static func chip(id: String) -> ArchetypeChipDef? {
        allDefinitions.first { $0.id == id }
    }

    public static func activeChipDefs(for trip: TripProfile) -> [ArchetypeChipDef] {
        let ids = trip.customChips ?? []
        return ids.compactMap { chip(id: $0) }
    }

    // MARK: - Buffer Calculations

    public static func getChipsExtraBufferMinutes(for trip: TripProfile) -> Double {
        let ruleSettings = trip.ruleSettings ?? LogisticsSettings()
        let customChips = trip.customChips ?? []
        let recoveryRule = StationaryRecoveryEngine.getStationaryRecoveryRuleForTrip(trip)

        var extra = Double(StationaryRecoveryEngine.resolveEffectiveRestStopMinutes(
            requestedMinutes: ruleSettings.plannedLongStopMin ?? 0,
            rule: recoveryRule
        ))
        if customChips.isEmpty { return extra }

        func num(_ key: String, fallback: Double) -> Double {
            ruleSettings.ruleValue(forKey: key)?.numberValue ?? fallback
        }

        func rest(_ val: Double) -> Double {
            Double(StationaryRecoveryEngine.resolveEffectiveRestStopMinutes(
                requestedMinutes: val,
                rule: recoveryRule
            ))
        }

        for chipId in customChips {
            switch chipId {
            case "coffee-stop":
                extra += rest(num("coffeeDurationMin", fallback: 15))
            case "night-ride", "night-transit":
                extra += num("nightCautionBufferMin", fallback: 10)
            case "hill-climb":
                extra += num("climbingBufferMin", fallback: 8)
            case "bad-weather-prep":
                extra += num("wetRoadBufferMin", fallback: 6)
            case "rush-hour-buffer":
                extra += num("peakRushBufferMin", fallback: 12)
            case "historical-tour":
                extra += rest(num("monumentPauseMin", fallback: 30))
            case "photography-spots":
                extra += rest(num("shootingPausesTotalMin", fallback: 15))
            case "scenic-route":
                extra += rest(num("photoStopsTotalMin", fallback: 30))
            case "resupply-points":
                extra += rest(12)
            case "spa-wellness":
                extra += rest(20)
            case "gravel-trail-master":
                extra += num("trailSectorBufferMin", fallback: 12)
            case "climbing-kom-hunt":
                extra += 8
            case "cultural-audio-guide":
                extra += rest(num("audioStopBufferMin", fallback: 15))
            case "picnic-outing":
                extra += rest(num("picnicDurationMin", fallback: 45))
            case "local-gastronomy":
                extra += rest(10)
            default:
                break
            }
        }
        return extra
    }

    // MARK: - Toggle & Rule Sync

    private static let additiveChipIds: Set<String> = [
        "bad-weather-prep",
        "hi-vis-vest",
        "solar-power-recharge",
        "emergency-first-aid",
        "bike-lane-priority",
        "paceline-drafting",
    ]

    public static func applyChipToggle(trip: TripProfile, chipId: String) -> TripProfile {
        var currentChips = trip.customChips ?? []
        let exists = currentChips.contains(chipId)
        if exists {
            currentChips.removeAll { $0 == chipId }
        } else {
            currentChips.append(chipId)
        }

        var updated = trip
        updated.customChips = currentChips
        var settings = trip.ruleSettings ?? LogisticsSettings()
        let effectiveMode = RideArchetype.fromTag(trip.tag, name: trip.name)

        if !exists, let def = chip(id: chipId) {
            for field in def.settingsFields {
                if settings.ruleValue(forKey: field.id) == nil {
                    settings.setRuleValue(field.defaultValue, forKey: field.id)
                }
            }
            updated.ruleSettings = settings
            updated = applyChipPreset(chipId: chipId, to: updated)
            if chipId == "shower-locker" && effectiveMode == .commute {
                updated.office = syncCommuteGateArrivalFromShift(updated.office)
            }
        } else if exists {
            updated.ruleSettings = settings
            updated = revertChipPreset(chipId: chipId, on: updated, mode: effectiveMode)
            for activeId in currentChips where !additiveChipIds.contains(activeId) {
                updated = applyChipPreset(chipId: activeId, to: updated)
            }
        }

        return updated
    }

    public static func applyRuleSettingChange(trip: TripProfile, key: String, value: RuleSettingValue) -> TripProfile {
        let prevSettings = trip.ruleSettings ?? LogisticsSettings()
        var nextSettings = prevSettings
        nextSettings.setRuleValue(value, forKey: key)

        let effectiveMode = RideArchetype.fromTag(trip.tag, name: trip.name)
        var nextPhysics = trip.physics
        var nextRoute = trip.route
        var nextOffice = trip.office

        switch key {
        case "laptopCargoMassKg":
            let prevMass = prevSettings.ruleValue(forKey: "laptopCargoMassKg")?.numberValue ?? 3.5
            let nextMass = max(0, value.numberValue ?? 0)
            nextPhysics.gearWeightKg = max(0, JSCompat.roundTo(nextPhysics.gearWeightKg + (nextMass - prevMass), decimals: 2))
            nextPhysics.luggageWeightKg = nextPhysics.gearWeightKg
        case "powerBankMassKg":
            let prevMass = prevSettings.ruleValue(forKey: "powerBankMassKg")?.numberValue ?? 0.6
            let nextMass = max(0, value.numberValue ?? 0)
            nextPhysics.gearWeightKg = max(0, JSCompat.roundTo(nextPhysics.gearWeightKg + (nextMass - prevMass), decimals: 2))
            nextPhysics.luggageWeightKg = nextPhysics.gearWeightKg
        case "speedLimitKmH", "speedCapKmH", "sharedPathSpeedLimitKmH",
             "targetPacelineSpeedKmH", "pelotonAvgSpeedKmH", "waterwaySpeedCapKmH":
            if let speed = value.numberValue, speed >= 5 {
                nextRoute.targetSpeedKmH = speed
            }
        case "targetWattsFloor", "targetPowerFloorWatts", "intervalWatts", "komPeakWatts":
            if let watts = value.numberValue, watts >= 60 {
                nextRoute.targetEffortWatts = watts
            }
        case "urbanTrafficBufferMin":
            if let buf = value.numberValue, buf >= 0 {
                nextRoute.urbanTrafficDelayMinutes = buf
            }
        case "showerMinutes":
            nextOffice.showerChangeMinutes = max(0, value.numberValue ?? 0)
            if effectiveMode == .commute {
                nextOffice = syncCommuteGateArrivalFromShift(nextOffice)
            }
        case "lockerRefuelMinutes", "campBreakdownMin":
            nextOffice.lockerRefuelMinutes = max(0, value.numberValue ?? 0)
            if effectiveMode == .commute && key == "lockerRefuelMinutes" {
                nextOffice = syncCommuteGateArrivalFromShift(nextOffice)
            }
        case "bivouacCurfewTime", "bivouacCurfew", "hotelCheckinDeadline",
             "goldenHourTarget", "hostGreetingTime":
            if let str = value.stringValue, str.count == 5 {
                nextOffice.targetGateArrivalTime = str
            }
        case "dinnerReservationTime":
            if let str = value.stringValue, str.count == 5 {
                nextOffice.targetGateArrivalTime = TimelineEngine.subtractMinutesFromTime(str, 60)
            }
        default:
            break
        }

        var updated = trip
        updated.ruleSettings = nextSettings
        updated.physics = nextPhysics
        updated.route = nextRoute
        updated.office = nextOffice
        return updated
    }

    private static func syncCommuteGateArrivalFromShift(_ office: OfficeConstraints) -> OfficeConstraints {
        guard !office.shiftStartTime.isEmpty else { return office }
        let postGateMinutes = max(
            10,
            Int((office.lockerRefuelMinutes + office.showerChangeMinutes + office.breakRoomBreakfastMinutes).rounded())
        )
        var copy = office
        copy.targetGateArrivalTime = TimelineEngine.subtractMinutesFromTime(office.shiftStartTime, postGateMinutes)
        return copy
    }

    private static func applyChipPreset(chipId: String, to trip: TripProfile) -> TripProfile {
        var copy = trip
        switch chipId {
        case "fitness-boost":
            copy.route.targetSpeedKmH = max(copy.route.targetSpeedKmH, 30.5)
        case "hill-climb":
            copy.physics.gradientPercent = 3.5
        case "shower-locker":
            copy.office.showerChangeMinutes = 12
            copy.office.lockerRefuelMinutes = 10
        case "bad-weather-prep":
            copy.physics.gearWeightKg += 0.8
        case "bike-lane-priority":
            copy.route.urbanTrafficDelayMinutes = max(5, (copy.route.urbanTrafficDelayMinutes > 0 ? copy.route.urbanTrafficDelayMinutes : 8) - 2)
        case "cargo-laptop-pack":
            copy.physics.gearWeightKg = max(copy.physics.gearWeightKg, 4.5)
        case "hi-vis-vest":
            copy.physics.gearWeightKg += 0.2
        case "leisure-cruise":
            copy.route.targetSpeedKmH = 20
        case "mountain-adventure":
            copy.physics.gearWeightKg = 12.0
            copy.physics.crr = 0.0075
            copy.office.targetGateArrivalTime = copy.ruleSettings?.ruleValue(forKey: "bivouacCurfewTime")?.stringValue ?? "19:30"
        case "speed-challenge":
            copy.route.targetSpeedKmH = 26
            copy.physics.cda = 0.36
            copy.physics.gearWeightKg = 6.5
        case "scenic-route":
            copy.route.targetSpeedKmH = 21
        case "bivouac-camp":
            copy.physics.gearWeightKg = max(copy.physics.gearWeightKg, 10.5)
            copy.office.targetGateArrivalTime = copy.ruleSettings?.ruleValue(forKey: "bivouacCurfew")?.stringValue ?? "19:30"
        case "gravel-trail-master":
            copy.physics.crr = 0.0078
        case "solar-power-recharge":
            copy.physics.gearWeightKg += 0.6
        case "emergency-first-aid":
            copy.physics.gearWeightKg += 0.4
        case "off-road-exploration":
            copy.physics.crr = 0.0070
        case "family-friendly":
            copy.route.targetSpeedKmH = 19
            copy.route.urbanTrafficDelayMinutes = max(copy.route.urbanTrafficDelayMinutes, 12)
        case "eco-friendly-path":
            copy.route.targetSpeedKmH = 22
        case "urban-discovery":
            copy.route.urbanTrafficDelayMinutes = 14
        case "paceline-drafting":
            copy.route.targetSpeedKmH = 33
            copy.physics.cda = max(0.28, copy.physics.cda * 0.85)
        case "interval-training":
            copy.route.targetSpeedKmH = max(copy.route.targetSpeedKmH, 32)
        case "climbing-kom-hunt":
            copy.physics.gradientPercent = 4.2
        case "hydration-electrolytes":
            copy.route.targetSpeedKmH = max(copy.route.targetSpeedKmH, 31)
        case "fast-group-ride":
            copy.route.targetSpeedKmH = 34
        case "picnic-outing":
            copy.physics.gearWeightKg = max(copy.physics.gearWeightKg, 5.5)
        case "long-distance-endurance":
            copy.route.targetSpeedKmH = 24
            copy.office.targetGateArrivalTime = copy.ruleSettings?.ruleValue(forKey: "hotelCheckinDeadline")?.stringValue ?? "18:00"
        case "photography-spots":
            copy.physics.gearWeightKg = max(copy.physics.gearWeightKg, 5.0)
            copy.office.targetGateArrivalTime = copy.ruleSettings?.ruleValue(forKey: "goldenHourTarget")?.stringValue ?? "18:15"
        case "spa-wellness":
            copy.office.lockerRefuelMinutes = 20
        case "scenic-waterways":
            copy.route.targetSpeedKmH = 22
        case "bed-and-breakfast":
            copy.office.targetGateArrivalTime = "17:30"
        default:
            break
        }
        return copy
    }

    private static func revertChipPreset(chipId: String, on trip: TripProfile, mode: RideArchetype) -> TripProfile {
        var copy = trip
        let defaultSpeed: Double = switch mode {
        case .sport: 28
        case .commute: 24
        case .escapade: 21
        case .bikepacking: 20
        }
        let defaultArrival: String = switch mode {
        case .sport: "11:00"
        case .bikepacking: "18:00"
        case .escapade: "15:00"
        case .commute: "08:30"
        }

        switch chipId {
        case "bad-weather-prep":
            copy.physics.gearWeightKg = max(0, JSCompat.roundTo(copy.physics.gearWeightKg - 0.8, decimals: 2))
        case "hi-vis-vest":
            copy.physics.gearWeightKg = max(0, JSCompat.roundTo(copy.physics.gearWeightKg - 0.2, decimals: 2))
        case "solar-power-recharge":
            let bankMass = copy.ruleSettings?.ruleValue(forKey: "powerBankMassKg")?.numberValue ?? 0.6
            copy.physics.gearWeightKg = max(0, JSCompat.roundTo(copy.physics.gearWeightKg - bankMass, decimals: 2))
        case "emergency-first-aid":
            copy.physics.gearWeightKg = max(0, JSCompat.roundTo(copy.physics.gearWeightKg - 0.4, decimals: 2))
        case "bike-lane-priority":
            copy.route.urbanTrafficDelayMinutes = (copy.route.urbanTrafficDelayMinutes > 0 ? copy.route.urbanTrafficDelayMinutes : 6) + 2
        case "paceline-drafting":
            copy.physics.cda = JSCompat.roundTo(min(0.45, copy.physics.cda / 0.85), decimals: 3)
            copy.route.targetSpeedKmH = 28
        case "cargo-laptop-pack":
            let laptopMass = copy.ruleSettings?.ruleValue(forKey: "laptopCargoMassKg")?.numberValue ?? 3.5
            copy.physics.gearWeightKg = max(1.0, JSCompat.roundTo(copy.physics.gearWeightKg - laptopMass, decimals: 2))
        case "mountain-adventure":
            copy.physics.gearWeightKg = 8.0
            copy.physics.crr = 0.006
            copy.office.targetGateArrivalTime = defaultArrival
        case "speed-challenge":
            copy.physics.gearWeightKg = 8.0
            copy.physics.cda = 0.4
            copy.route.targetSpeedKmH = defaultSpeed
        case "bivouac-camp":
            copy.physics.gearWeightKg = 8.0
            copy.office.targetGateArrivalTime = defaultArrival
        case "picnic-outing", "photography-spots":
            copy.physics.gearWeightKg = 2.5
            if chipId == "photography-spots" {
                copy.office.targetGateArrivalTime = defaultArrival
            }
        case "hill-climb", "climbing-kom-hunt":
            copy.physics.gradientPercent = 0.5
        case "gravel-trail-master", "off-road-exploration":
            copy.physics.crr = 0.0055
        case "family-friendly", "urban-discovery":
            copy.route.urbanTrafficDelayMinutes = 8
            if chipId == "family-friendly" {
                copy.route.targetSpeedKmH = defaultSpeed
            }
        case "fitness-boost", "leisure-cruise", "scenic-route", "eco-friendly-path",
             "interval-training", "hydration-electrolytes", "fast-group-ride",
             "long-distance-endurance", "scenic-waterways":
            copy.route.targetSpeedKmH = defaultSpeed
            if chipId == "long-distance-endurance" {
                copy.office.targetGateArrivalTime = defaultArrival
            }
        case "shower-locker":
            copy.office.showerChangeMinutes = 0
            if mode == .commute {
                copy.office = syncCommuteGateArrivalFromShift(copy.office)
            }
        case "spa-wellness":
            copy.office.lockerRefuelMinutes = 10
        case "bed-and-breakfast":
            copy.office.targetGateArrivalTime = defaultArrival
        default:
            break
        }
        return copy
    }

    // MARK: - Chip Catalog Definitions

    private static let commuteChips: [ArchetypeChipDef] = [
        ArchetypeChipDef(
            id: "coffee-stop", labelEn: "Coffee stop", labelFr: "Pause café",
            archetype: .commute, iconName: "Coffee", colorTheme: .amber,
            descriptionEn: "Scheduled morning espresso pause along the commute corridor",
            descriptionFr: "Arrêt café matinal planifié le long du parcours",
            ruleTitleEn: "Coffee Stop & Cafe Pause",
            ruleTitleFr: "Pause café & arrêt sur le parcours",
            ruleDescriptionEn: "Incorporates a dedicated coffee shop dwell time into the reverse timeline countdown.",
            ruleDescriptionFr: "Intègre une durée d’arrêt café dédiée dans le compte à rebours de départ.",
            settingsFields: [
                ChipPresetSetting(id: "cafeName", labelEn: "Cafe stop location / name", labelFr: "Nom / lieu de la pause café", type: .text, defaultValue: .string("")),
                ChipPresetSetting(id: "coffeeDurationMin", labelEn: "Cafe stop duration (min)", labelFr: "Durée de la pause (min)", type: .number, defaultValue: .number(15), unit: "min"),
                ChipPresetSetting(id: "rationType", labelEn: "Morning fuel item", labelFr: "Collation matinale", type: .text, defaultValue: .string("")),
            ]
        ),
        ArchetypeChipDef(
            id: "night-ride", labelEn: "Night ride", labelFr: "Trajet nocturne",
            archetype: .commute, iconName: "Moon", colorTheme: .blue,
            descriptionEn: "Low-light safety prep with high-output lighting and reflective gear",
            descriptionFr: "Visibilité réduite, éclairage puissant et gilet haute visibilité",
            ruleTitleEn: "Night Riding & Lights",
            ruleTitleFr: "Sécurité de nuit & éclairage",
            ruleDescriptionEn: "Guides front and rear lights, reflective gear, and adds extra time for wet or dark roads.",
            ruleDescriptionFr: "Conseille un bon éclairage avant et arrière, un gilet réfléchissant et ajoute une marge pour la nuit.",
            settingsFields: [
                ChipPresetSetting(
                    id: "headlightLumens", labelEn: "Headlight output mode", labelFr: "Puissance feu avant",
                    type: .select, defaultValue: .string("800+ lm (High beam)"),
                    options: [
                        ChipSettingOption(value: "500 lm (City)", labelEn: "500 lm (Urban)", labelFr: "500 lm (Urbain)"),
                        ChipSettingOption(value: "800+ lm (High beam)", labelEn: "800+ lm (High beam)", labelFr: "800+ lm (Plein phare)"),
                        ChipSettingOption(value: "1200 lm (Unlit road)", labelEn: "1200 lm (Unlit road)", labelFr: "1200 lm (Route noire)"),
                    ]
                ),
                ChipPresetSetting(id: "nightCautionBufferMin", labelEn: "Night safety buffer (min)", labelFr: "Marge de sécurité nuit (min)", type: .number, defaultValue: .number(10), unit: "min"),
                ChipPresetSetting(id: "hiVisMandate", labelEn: "Recommended packing: Hi-vis reflective sash", labelFr: "Équipement conseillé : baudrier réfléchissant", type: .boolean, defaultValue: .bool(true)),
            ]
        ),
        ArchetypeChipDef(
            id: "fitness-boost", labelEn: "Fitness boost", labelFr: "Boost cardio / tempo",
            archetype: .commute, iconName: "Zap", colorTheme: .rose,
            descriptionEn: "High-intensity interval pacing to turn the commute into a quality training session",
            descriptionFr: "Allure soutenue tempo pour transformer le trajet en entraînement",
            ruleTitleEn: "Fitness Boost & Brisk Pace",
            ruleTitleFr: "Allure cardio & rythme soutenu",
            ruleDescriptionEn: "Elevates cruising speed targets and models sustained Zone 3 aerobic power output.",
            ruleDescriptionFr: "Augmente la vitesse de croisière cible et modélise une puissance Zone 3 soutenue.",
            settingsFields: [
                ChipPresetSetting(id: "targetWattsFloor", labelEn: "Target leg output (Watts)", labelFr: "Puissance cible aux jambes (W)", type: .number, defaultValue: .number(260), unit: "W"),
                ChipPresetSetting(id: "warmupDurationMin", labelEn: "Zone 1 warmup spin (min)", labelFr: "Échauffement Zone 1 (min)", type: .number, defaultValue: .number(10), unit: "min"),
            ]
        ),
        ArchetypeChipDef(
            id: "hill-climb", labelEn: "Hill climb", labelFr: "Passage de côtes",
            archetype: .commute, iconName: "Mountain", colorTheme: .orange,
            descriptionEn: "Steep bridge and ridge gradients factoring low-gear cadence",
            descriptionFr: "Côtes et dénivelés de pont avec braquet adapté",
            ruleTitleEn: "Hill Climb & Gradient Pacing",
            ruleTitleFr: "Allure en côte & dénivelé",
            ruleDescriptionEn: "Calibrates mechanical resistance on climbs and adds a climbing buffer to ensure zero gate tardiness.",
            ruleDescriptionFr: "Calibre la résistance mécanique en côte et ajoute une marge pour éviter tout retard au portillon.",
            settingsFields: [
                ChipPresetSetting(id: "targetVam", labelEn: "Target VAM (m/h)", labelFr: "VAM cible (m/h)", type: .number, defaultValue: .number(750), unit: "m/h"),
                ChipPresetSetting(id: "climbingBufferMin", labelEn: "Climb buffer (min)", labelFr: "Marge côte (min)", type: .number, defaultValue: .number(8), unit: "min"),
            ]
        ),
        ArchetypeChipDef(
            id: "shower-locker", labelEn: "Arrival Break & Shower", labelFr: "Collation & douche",
            archetype: .commute, iconName: "Droplets", colorTheme: .teal,
            descriptionEn: "Work shower, fresh work clothes and a quick recovery snack",
            descriptionFr: "Douche à l’arrivée, tenue civile et collation express",
            ruleTitleEn: "Shower & Recovery Break",
            ruleTitleFr: "Douche, tenue & collation",
            ruleDescriptionEn: "Opens post-ride recovery window and adds time for a hot shower and changing clothes.",
            ruleDescriptionFr: "Ouvre la fenêtre de récupération et planifie le temps de douche et changement de tenue.",
            settingsFields: [
                ChipPresetSetting(id: "showerMinutes", labelEn: "Shower & grooming duration (min)", labelFr: "Durée douche & toilette (min)", type: .number, defaultValue: .number(12), unit: "min"),
                ChipPresetSetting(id: "lockerRefuelMinutes", labelEn: "Arrival snack window (min)", labelFr: "Collation à l’arrivée (min)", type: .number, defaultValue: .number(10), unit: "min"),
            ]
        ),
        ArchetypeChipDef(
            id: "bad-weather-prep", labelEn: "Rain & Splash guard", labelFr: "Équipement pluie & garde-boue",
            archetype: .commute, iconName: "CloudRain", colorTheme: .sky,
            descriptionEn: "Wet weather readiness with full mudguards, waterproof booties and brake pad check",
            descriptionFr: "Protection pluie avec garde-boue intégraux, couvre-chaussures et patins vérifiés",
            ruleTitleEn: "Wet Weather & Splash Guard Readiness",
            ruleTitleFr: "Protection météo pluvieuse & garde-boue",
            ruleDescriptionEn: "Adds a wet pavement traction buffer and maintains waterproof shell pack readiness.",
            ruleDescriptionFr: "Ajoute une marge d’adhérence sur sol mouillé et recommande la veste imperméable.",
            settingsFields: [
                ChipPresetSetting(id: "wetRoadBufferMin", labelEn: "Wet road deceleration buffer (min)", labelFr: "Marge prudence sol mouillé (min)", type: .number, defaultValue: .number(6), unit: "min"),
            ]
        ),
        ArchetypeChipDef(
            id: "bike-lane-priority", labelEn: "Protected bike path", labelFr: "Piste cyclable protégée",
            archetype: .commute, iconName: "Shield", colorTheme: .emerald,
            descriptionEn: "100% segregated cycle tracks avoiding motor vehicle traffic congestion",
            descriptionFr: "Voies cyclables 100% sécurisées à l’écart des embouteillages",
            ruleTitleEn: "Protected Cycleways & Bike Paths",
            ruleTitleFr: "Pistes cyclables protégées",
            ruleDescriptionEn: "Prioritizes dedicated greenways and factors pedestrian crossing interactions.",
            ruleDescriptionFr: "Privilégie les voies vertes et intègre la cohabitation piétons.",
            settingsFields: [
                ChipPresetSetting(id: "segregatedTrackPct", labelEn: "Target segregated path ratio (%)", labelFr: "Part de pistes protégées (%)", type: .number, defaultValue: .number(90), unit: "%"),
            ]
        ),
        ArchetypeChipDef(
            id: "rush-hour-buffer", labelEn: "Rush hour buffer", labelFr: "Marge heure de pointe",
            archetype: .commute, iconName: "Clock", colorTheme: .purple,
            descriptionEn: "Extra cushion for bridge bottlenecks and urban gate security during peak 08:00–08:45 rush",
            descriptionFr: "Marge pour goulets d’étranglement et accès portillon en pleine heure de pointe",
            ruleTitleEn: "Peak Traffic Congestion Cushion",
            ruleTitleFr: "Marge de congestion heure de pointe",
            ruleDescriptionEn: "Adds deliberate timing margin to guarantee gate arrival even during maximum bridge transit density.",
            ruleDescriptionFr: "Garantit l’arrivée à la porte même en cas de saturation maximale du franchissement.",
            settingsFields: [
                ChipPresetSetting(id: "peakRushBufferMin", labelEn: "Peak hour buffer allowance (min)", labelFr: "Marge heure de pointe (min)", type: .number, defaultValue: .number(12), unit: "min"),
            ]
        ),
        ArchetypeChipDef(
            id: "cargo-laptop-pack", labelEn: "Laptop & office cargo", labelFr: "Sacoche ordi & bagages",
            archetype: .commute, iconName: "Briefcase", colorTheme: .lime,
            descriptionEn: "Carrying 15\" work laptop, charger, notebook and change of clothes in waterproof pannier",
            descriptionFr: "Transport ordinateur portable 15\", chargeur et tenue de rechange dans sacoche étanche",
            ruleTitleEn: "Office Cargo & Electronics Staging",
            ruleTitleFr: "Transport matériel informatique & sacoches",
            ruleDescriptionEn: "Factors laptop and business gear mass into total system rolling resistance.",
            ruleDescriptionFr: "Intègre la charge informatique et tenue dans la résistance au roulement.",
            settingsFields: [
                ChipPresetSetting(id: "laptopCargoMassKg", labelEn: "Computer & pack payload (kg)", labelFr: "Poids sacoche & ordinateur (kg)", type: .number, defaultValue: .number(3.5), unit: "kg"),
            ]
        ),
        ArchetypeChipDef(
            id: "hi-vis-vest", labelEn: "Yellow safety vest", labelFr: "Gilet haute visibilité",
            archetype: .commute, iconName: "Flashlight", colorTheme: .yellowVest,
            descriptionEn: "High-visibility yellow vest and reflective gear for low light",
            descriptionFr: "Gilet jaune haute visibilité et bandes réfléchissantes par faible luminosité",
            ruleTitleEn: "Yellow Safety Vest",
            ruleTitleFr: "Gilet jaune de sécurité",
            ruleDescriptionEn: "Wear a yellow vest and reflective ankle bands on dark stretches.",
            ruleDescriptionFr: "Portez un gilet jaune et des bandes réfléchissantes aux chevilles sur les sections sombres.",
            settingsFields: [
                ChipPresetSetting(id: "isoVestVerified", labelEn: "EN ISO 20471 yellow vest staged", labelFr: "Gilet jaune EN ISO 20471 prêt", type: .boolean, defaultValue: .bool(true)),
                ChipPresetSetting(id: "reflectiveAnkleBands", labelEn: "Reflective ankle straps packed", labelFr: "Serre-pantalons réfléchissants", type: .boolean, defaultValue: .bool(true)),
            ]
        ),
    ]

    private static let bikepackingChips: [ArchetypeChipDef] = [
        ArchetypeChipDef(
            id: "leisure-cruise", labelEn: "Leisure cruise", labelFr: "Croisière loisir",
            archetype: .bikepacking, iconName: "Sun", colorTheme: .emerald,
            descriptionEn: "Gentle cadence prioritizing recovery, scenery, and daylight cushion",
            descriptionFr: "Allure douce privilégiant la récupération et les pauses au soleil",
            ruleTitleEn: "Leisure Cruise & Stint Limits",
            ruleTitleFr: "Rythme loisir & durée des relais",
            ruleDescriptionEn: "Caps rolling speed and plans daylight safety intervals before camp pitching.",
            ruleDescriptionFr: "Conseille une vitesse modérée et planifie une marge diurne avant le montage du camp.",
            settingsFields: [
                ChipPresetSetting(id: "speedLimitKmH", labelEn: "Cruising speed cap (km/h)", labelFr: "Plafond vitesse de croisière (km/h)", type: .number, defaultValue: .number(20), unit: "km/h"),
                ChipPresetSetting(id: "maxContinuousRidingMin", labelEn: "Max stint without break (min)", labelFr: "Relais max sans pause (min)", type: .number, defaultValue: .number(75), unit: "min"),
            ]
        ),
        ArchetypeChipDef(
            id: "mountain-adventure", labelEn: "Mountain adventure", labelFr: "Aventure montagne",
            archetype: .bikepacking, iconName: "Mountain", colorTheme: .orange,
            descriptionEn: "High-altitude rough terrain with heavy luggage and bivouac curfew",
            descriptionFr: "Terrain alpin accidenté, sacoches complètes et couvre-feu bivouac",
            ruleTitleEn: "Mountain Expedition & Bivouac Curfew",
            ruleTitleFr: "Expédition montagne & couvre-feu bivouac",
            ruleDescriptionEn: "Accounts for loaded bikepacking packs, rough gravel rolling drag, and pre-dusk camp curfew.",
            ruleDescriptionFr: "Prend en compte les sacoches chargées, la résistance des chemins et l’installation avant la nuit.",
            settingsFields: [
                ChipPresetSetting(id: "bivouacCurfewTime", labelEn: "Bivouac camp pitch curfew", labelFr: "Heure limite montage bivouac", type: .time, defaultValue: .string("19:30")),
                ChipPresetSetting(id: "campBreakdownMin", labelEn: "Camp setup & gear pack-down (min)", labelFr: "Montage camp & sacoches (min)", type: .number, defaultValue: .number(30), unit: "min"),
            ]
        ),
        ArchetypeChipDef(
            id: "speed-challenge", labelEn: "Speed challenge", labelFr: "Défi vitesse",
            archetype: .bikepacking, iconName: "Timer", colorTheme: .rose,
            descriptionEn: "Ultra-distance endurance race pacing with minimal resupply stoppage",
            descriptionFr: "Allure ultra-distance type course avec arrêts ravitaillement réduits au minimum",
            ruleTitleEn: "Ultra-Distance Challenge Pace",
            ruleTitleFr: "Défi vitesse ultra-distance",
            ruleDescriptionEn: "Streamlines kit weight, trims bag CdA drag, and targets 10-minute resupply stops.",
            ruleDescriptionFr: "Allège la charge, optimise le profil des sacoches et vise des arrêts de 10 minutes.",
            settingsFields: [
                ChipPresetSetting(id: "maxResupplyStopMin", labelEn: "Max resupply stop duration (min)", labelFr: "Arrêt ravitaillement max (min)", type: .number, defaultValue: .number(10), unit: "min"),
                ChipPresetSetting(id: "targetPowerFloorWatts", labelEn: "Sustained endurance power floor (W)", labelFr: "Plancher de puissance (W)", type: .number, defaultValue: .number(210), unit: "W"),
            ]
        ),
        ArchetypeChipDef(
            id: "scenic-route", labelEn: "Scenic route", labelFr: "Route panoramique",
            archetype: .bikepacking, iconName: "Compass", colorTheme: .lime,
            descriptionEn: "Greenways and scenic vistas with scheduled photography and landmark intervals",
            descriptionFr: "Voies vertes et belvédères avec fenêtres de contemplation programmées",
            ruleTitleEn: "Scenic Route & Landmarks",
            ruleTitleFr: "Itinéraire panoramique & belvédères",
            ruleDescriptionEn: "Allocates deliberate timing buffers for photo stops and cultural sightseeing.",
            ruleDescriptionFr: "Alloue des marges dédiées aux prises de vue et aux visites remarquables.",
            settingsFields: [
                ChipPresetSetting(id: "photoStopsTotalMin", labelEn: "Photo stops total allowance (min)", labelFr: "Marge totale pauses photo (min)", type: .number, defaultValue: .number(30), unit: "min"),
            ]
        ),
        ArchetypeChipDef(
            id: "bivouac-camp", labelEn: "Wild bivouac", labelFr: "Bivouac sauvage",
            archetype: .bikepacking, iconName: "Tent", colorTheme: .amber,
            descriptionEn: "Self-sufficient overnight wild camping with leave-no-trace principles",
            descriptionFr: "Campement sauvage autonome avec respect strict de l’environnement",
            ruleTitleEn: "Wild Camping & Leave No Trace",
            ruleTitleFr: "Bivouac sauvage & zéro trace",
            ruleDescriptionEn: "Schedules shelter pitch time and ensures water filter purification supplies.",
            ruleDescriptionFr: "Planifie le montage de l’abri et vérifie les réserves de filtration d’eau.",
            settingsFields: [
                ChipPresetSetting(id: "bivouacCurfew", labelEn: "Camp pitch curfew", labelFr: "Heure limite bivouac", type: .time, defaultValue: .string("19:30")),
            ]
        ),
        ArchetypeChipDef(
            id: "resupply-points", labelEn: "Food & Water resupply", labelFr: "Ravitaillement eau & vivres",
            archetype: .bikepacking, iconName: "UtensilsCrossed", colorTheme: .blue,
            descriptionEn: "Planned village water fountains and bakery stops along remote sectors",
            descriptionFr: "Points d’eau et haltes boulangerie planifiés sur les secteurs isolés",
            ruleTitleEn: "Water & Bakery Resupply Strategy",
            ruleTitleFr: "Stratégie ravitaillement eau & boulangerie",
            ruleDescriptionEn: "Calculates water consumption intervals and stops every 35-45 km.",
            ruleDescriptionFr: "Calibre la consommation d’eau et prévoit des haltes tous les 35 à 45 km.",
            settingsFields: [
                ChipPresetSetting(id: "resupplyIntervalKm", labelEn: "Resupply waypoint interval (km)", labelFr: "Intervalle ravitaillement (km)", type: .number, defaultValue: .number(40), unit: "km"),
            ]
        ),
        ArchetypeChipDef(
            id: "gravel-trail-master", labelEn: "Off-grid trail sector", labelFr: "Sentier hors-piste",
            archetype: .bikepacking, iconName: "Navigation", colorTheme: .teal,
            descriptionEn: "Technical dirt tracks requiring tubeless repair darts and lower tire pressures",
            descriptionFr: "Pistes techniques de terre nécessitant mèches tubeless et basse pression",
            ruleTitleEn: "Unpaved Trails & Gravel",
            ruleTitleFr: "Secteur chemin de terre & gravel",
            ruleDescriptionEn: "Adjusts rolling friction for unpaved terrain and factors trail navigation buffers.",
            ruleDescriptionFr: "Adapte le roulement pour sol meuble et intègre la navigation sur sentier.",
            settingsFields: [
                ChipPresetSetting(id: "trailSectorBufferMin", labelEn: "Trail buffer (min)", labelFr: "Marge prudence sentier (min)", type: .number, defaultValue: .number(12), unit: "min"),
            ]
        ),
        ArchetypeChipDef(
            id: "solar-power-recharge", labelEn: "Power bank reserve", labelFr: "Batterie & réserve énergie",
            archetype: .bikepacking, iconName: "BatteryCharging", colorTheme: .purple,
            descriptionEn: "Carrying 20,000mAh external battery to keep GPS, front light and phone charged 48h+",
            descriptionFr: "Batterie externe 20 000 mAh pour garantir charge GPS, phare et téléphone sur 48h+",
            ruleTitleEn: "Electronics & Battery Backup",
            ruleTitleFr: "Autonomie électrique & GPS",
            ruleDescriptionEn: "Ensures electronic navigation redundancy across multi-day off-grid stretches.",
            ruleDescriptionFr: "Garantit l’alimentation du GPS et des feux en autonomie complète.",
            settingsFields: [
                ChipPresetSetting(id: "powerBankMassKg", labelEn: "Battery bank weight (kg)", labelFr: "Poids batterie de secours (kg)", type: .number, defaultValue: .number(0.6), unit: "kg"),
            ]
        ),
        ArchetypeChipDef(
            id: "emergency-first-aid", labelEn: "Emergency first aid kit", labelFr: "Trousse premiers secours",
            archetype: .bikepacking, iconName: "HeartPulse", colorTheme: .rose,
            descriptionEn: "Emergency trauma bandages, antiseptic, space blanket and satellite beacon check",
            descriptionFr: "Pansements compressifs, antiseptique, couverture de survie et balise satellite",
            ruleTitleEn: "Wilderness Medical Readiness",
            ruleTitleFr: "Secours & sécurité en milieu isolé",
            ruleDescriptionEn: "Verifies first aid kit supplies and emergency contact details.",
            ruleDescriptionFr: "Vérifie la trousse de secours et les contacts d’urgence.",
            settingsFields: [
                ChipPresetSetting(id: "medicalKitChecked", labelEn: "Wilderness first-aid kit verified", labelFr: "Trousse médicale vérifiée", type: .boolean, defaultValue: .bool(true)),
            ]
        ),
    ]

    private static let sportChips: [ArchetypeChipDef] = [
        ArchetypeChipDef(
            id: "off-road-exploration", labelEn: "Off-road exploration", labelFr: "Exploration hors-piste",
            archetype: .sport, iconName: "Navigation", colorTheme: .orange,
            descriptionEn: "Gravel tracks, forest trails and rough tarmac requiring tire pressure vigilance",
            descriptionFr: "Pistes gravel, chemins de terre et bitume dégradé nécessitant vigilance pneus",
            ruleTitleEn: "Off-Road & Gravel Tire Management",
            ruleTitleFr: "Gestion pneus gravel & hors-piste",
            ruleDescriptionEn: "Adjusts rolling resistance for unpaved sectors · Recommended packing: puncture repair kit.",
            ruleDescriptionFr: "Ajuste le Crr pour les pistes · Équipement conseillé : kit mèches tubeless prêt à l’emploi.",
            settingsFields: [
                ChipPresetSetting(id: "tirePressureBar", labelEn: "Gravel tire pressure (bar)", labelFr: "Pression des pneus gravel (bar)", type: .number, defaultValue: .number(2.6), unit: "bar"),
            ]
        ),
        ArchetypeChipDef(
            id: "family-friendly", labelEn: "Family-friendly", labelFr: "Sortie conviviale",
            archetype: .sport, iconName: "Smile", colorTheme: .emerald,
            descriptionEn: "Accessible group pace with frequent regroup pauses and traffic-free bike paths",
            descriptionFr: "Allure accessible en groupe avec regroupements fréquents et pistes sécurisées",
            ruleTitleEn: "Group & Family Regroup Pacing",
            ruleTitleFr: "Allure conviviale & regroupements",
            ruleDescriptionEn: "Caps maximum rolling speeds and schedules regroup intervals every 10–15 km.",
            ruleDescriptionFr: "Plafonne la vitesse de croisière et planifie des pauses de regroupement régulières.",
            settingsFields: [
                ChipPresetSetting(id: "speedCapKmH", labelEn: "Group pace ceiling (km/h)", labelFr: "Plafond vitesse peloton (km/h)", type: .number, defaultValue: .number(19), unit: "km/h"),
            ]
        ),
        ArchetypeChipDef(
            id: "eco-friendly-path", labelEn: "Eco-friendly path", labelFr: "Voie verte & éco",
            archetype: .sport, iconName: "Leaf", colorTheme: .lime,
            descriptionEn: "Nature reserve routes with zero single-use plastics and wildlife speed caps",
            descriptionFr: "Voies protégées avec zéro déchet plastique et respect de la faune",
            ruleTitleEn: "Zero-Waste & Ecological Greenway Rules",
            ruleTitleFr: "Règles éco-responsables & zéro déchet",
            ruleDescriptionEn: "Prioritizes reusable food packaging and respects 20 km/h shared path speed guidelines.",
            ruleDescriptionFr: "Privilégie les emballages réutilisables et adopte l’allure à 20 km/h en zone partagée.",
            settingsFields: [
                ChipPresetSetting(id: "sharedPathSpeedLimitKmH", labelEn: "Shared greenway speed limit (km/h)", labelFr: "Limitation voie partagée (km/h)", type: .number, defaultValue: .number(20), unit: "km/h"),
            ]
        ),
        ArchetypeChipDef(
            id: "urban-discovery", labelEn: "Urban discovery", labelFr: "Découverte urbaine",
            archetype: .sport, iconName: "Building2", colorTheme: .blue,
            descriptionEn: "City center crossings, pedestrian zones, and high-frequency traffic light buffers",
            descriptionFr: "Traversées urbaines, zones piétonnes et marge pour feux tricolores",
            ruleTitleEn: "City Streets & Pedestrian Zones",
            ruleTitleFr: "Traversée urbaine & feux",
            ruleDescriptionEn: "Factors city traffic stops · Recommended packing: sturdy bike lock.",
            ruleDescriptionFr: "Prend en compte les arrêts aux feux · Équipement conseillé : antivol de haute sécurité.",
            settingsFields: [
                ChipPresetSetting(id: "urbanTrafficBufferMin", labelEn: "Traffic light buffer (min)", labelFr: "Marge feux & intersections (min)", type: .number, defaultValue: .number(14), unit: "min"),
            ]
        ),
        ArchetypeChipDef(
            id: "paceline-drafting", labelEn: "Paceline & Drafting", labelFr: "Peloton & relais",
            archetype: .sport, iconName: "Users", colorTheme: .purple,
            descriptionEn: "Organized paceline rotation reducing aerodynamic drag by 15-20%",
            descriptionFr: "Rotation organisée en relais réduisant la traînée aéro de 15 à 20%",
            ruleTitleEn: "Paceline Dynamics & Drafting Benefit",
            ruleTitleFr: "Dynamique de peloton & relais",
            ruleDescriptionEn: "Applies aerodynamic savings from drafting in echelon formations at speed.",
            ruleDescriptionFr: "Applique le gain aérodynamique de l’aspiration en peloton à haute vitesse.",
            settingsFields: [
                ChipPresetSetting(id: "targetPacelineSpeedKmH", labelEn: "Paceline cruising speed (km/h)", labelFr: "Vitesse de croisière peloton (km/h)", type: .number, defaultValue: .number(33), unit: "km/h"),
            ]
        ),
        ArchetypeChipDef(
            id: "interval-training", labelEn: "Threshold intervals", labelFr: "Fractionné au seuil",
            archetype: .sport, iconName: "Flame2", colorTheme: .rose,
            descriptionEn: "Structured high-intensity sweetspot / VO2max intervals with high glycogen demand",
            descriptionFr: "Intervalles au seuil / VO2max avec forte dépense glycogénique",
            ruleTitleEn: "Interval Training & Power Surges",
            ruleTitleFr: "Entraînement par intervalles & watts cibles",
            ruleDescriptionEn: "Targets 300W+ repetitions and accelerates hourly carbohydrate burning model.",
            ruleDescriptionFr: "Cible des séries à 300W+ et accélère l’oxydation des glucides.",
            settingsFields: [
                ChipPresetSetting(id: "intervalWatts", labelEn: "Target interval wattage (W)", labelFr: "Puissance cible des séries (W)", type: .number, defaultValue: .number(310), unit: "W"),
            ]
        ),
        ArchetypeChipDef(
            id: "climbing-kom-hunt", labelEn: "KOM & Hill repeats", labelFr: "Chasse aux cols & KOM",
            archetype: .sport, iconName: "Trophy", colorTheme: .amber,
            descriptionEn: "Segment sprints, steep punchy climbs and sustained hill climbing efforts",
            descriptionFr: "Sprints sur segments, côtes raides et répétitions d’efforts en montée",
            ruleTitleEn: "Hill Climbing & Peak Power",
            ruleTitleFr: "Intensité en bosse & puissance de grimpe",
            ruleDescriptionEn: "Factors aggressive climbing power surges and pacing over category climbs.",
            ruleDescriptionFr: "Intègre les accélérations en côte et la gestion de puissance dans les cols.",
            settingsFields: [
                ChipPresetSetting(id: "komPeakWatts", labelEn: "Target climb power surge (W)", labelFr: "Puissance d’attaque en côte (W)", type: .number, defaultValue: .number(380), unit: "W"),
            ]
        ),
        ArchetypeChipDef(
            id: "hydration-electrolytes", labelEn: "Hydration & carb pacing", labelFr: "Hydratation & glucides adaptés",
            archetype: .sport, iconName: "Droplets", colorTheme: .teal,
            descriptionEn: "Personalized food and drink plan: hourly carbs & hydration matched to your pace",
            descriptionFr: "Plan d’alimentation personnalisé : glucides/h et hydratation adaptés à votre allure",
            ruleTitleEn: "Rider-Scaled Carbohydrate & Fluid Pacing",
            ruleTitleFr: "Apport glucidique horaire & hydratation calibrés",
            ruleDescriptionEn: "Calibrates hourly carb intake to your rider profile without stomach discomfort.",
            ruleDescriptionFr: "Adapte l’apport énergétique à votre profil cycliste sans surcharge digestive.",
            settingsFields: [
                ChipPresetSetting(id: "carbTargetGramHour", labelEn: "Target carb intake (g/h)", labelFr: "Cible glucides par heure (g/h)", type: .number, defaultValue: .number(60), unit: "g/h"),
            ]
        ),
        ArchetypeChipDef(
            id: "fast-group-ride", labelEn: "Grand Fondo pacing", labelFr: "Allure Gran Fondo",
            archetype: .sport, iconName: "BikeFast", colorTheme: .sky,
            descriptionEn: "High-tempo Saturday group training ride maintaining 33-36 km/h on flats",
            descriptionFr: "Entraînement de club à haute allure maintenant 33-36 km/h sur le plat",
            ruleTitleEn: "Fast Group Ride Pacing",
            ruleTitleFr: "Sortie rapide en club",
            ruleDescriptionEn: "Applies peloton pace standards and group safety turnaround checkpoints.",
            ruleDescriptionFr: "Applique les standards de vitesse de club et les consignes de sécurité.",
            settingsFields: [
                ChipPresetSetting(id: "pelotonAvgSpeedKmH", labelEn: "Peloton speed target (km/h)", labelFr: "Vitesse cible de peloton (km/h)", type: .number, defaultValue: .number(34), unit: "km/h"),
            ]
        ),
    ]

    private static let escapadeChips: [ArchetypeChipDef] = [
        ArchetypeChipDef(
            id: "historical-tour", labelEn: "Historical tour", labelFr: "Circuit historique",
            archetype: .escapade, iconName: "Landmark", colorTheme: .amber,
            descriptionEn: "Castles, heritage sites, and guided walking pauses along the route",
            descriptionFr: "Châteaux, monuments et visites à pied le long du parcours",
            ruleTitleEn: "Heritage & Sightseeing Stops",
            ruleTitleFr: "Visite patrimoine & châteaux",
            ruleDescriptionEn: "Allocates timing for cultural visits and requires verified bike parking.",
            ruleDescriptionFr: "Alloue du temps pour les visites culturelles et requiert un parking vélo surveillé.",
            settingsFields: [
                ChipPresetSetting(id: "monumentPauseMin", labelEn: "Monument visit pause (min)", labelFr: "Pause visite monument (min)", type: .number, defaultValue: .number(30), unit: "min"),
            ]
        ),
        ArchetypeChipDef(
            id: "picnic-outing", labelEn: "Picnic outing", labelFr: "Sortie pique-nique",
            archetype: .escapade, iconName: "Utensils", colorTheme: .orange,
            descriptionEn: "Scenic waterside lunch break with insulated pannier payload",
            descriptionFr: "Pause déjeuner au bord de l’eau avec sacoche isotherme chargée",
            ruleTitleEn: "Picnic & Meal Breaks",
            ruleTitleFr: "Pique-nique & repas au vert",
            ruleDescriptionEn: "Accounts for food payload mass and plans a 45-minute relaxation window.",
            ruleDescriptionFr: "Prend en compte le poids des victuailles et planifie une pause détente de 45 min.",
            settingsFields: [
                ChipPresetSetting(id: "picnicDurationMin", labelEn: "Picnic break duration (min)", labelFr: "Durée de la pause (min)", type: .number, defaultValue: .number(45), unit: "min"),
            ]
        ),
        ArchetypeChipDef(
            id: "long-distance-endurance", labelEn: "Long-distance endurance", labelFr: "Endurance longue distance",
            archetype: .escapade, iconName: "Gauge", colorTheme: .blue,
            descriptionEn: "Dawn departure to secure evening hotel check-in over 60+ km touring distances",
            descriptionFr: "Départ à l’aube pour rallier l’hôtel à l’heure sur plus de 60 km",
            ruleTitleEn: "Endurance Touring & Check-In Buffer",
            ruleTitleFr: "Endurance cyclotouriste & marge check-in",
            ruleDescriptionEn: "Supports steady cruising pace, hourly hydration pacing, and an early hotel check-in margin.",
            ruleDescriptionFr: "Favorise une allure régulière, des rappels hydratation et une marge d’arrivée sereine à l’hôtel.",
            settingsFields: [
                ChipPresetSetting(id: "hotelCheckinDeadline", labelEn: "Hotel reception cutoff time", labelFr: "Heure limite accueil hôtel", type: .time, defaultValue: .string("18:00")),
            ]
        ),
        ArchetypeChipDef(
            id: "photography-spots", labelEn: "Photography spots", labelFr: "Spots photo",
            archetype: .escapade, iconName: "Camera", colorTheme: .sky,
            descriptionEn: "Golden hour timing optimization with handlebar camera bag payload",
            descriptionFr: "Optimisation lumière dorée et charge sacoche photo sur guidon",
            ruleTitleEn: "Photography Stops & Golden Hour Sync",
            ruleTitleFr: "Spots photo & synchronisation heure dorée",
            ruleDescriptionEn: "Synchronizes route arrival with scenic evening light and factors camera gear mass.",
            ruleDescriptionFr: "Synchronise l’arrivée avec la lumière du soir et intègre le matériel photo.",
            settingsFields: [
                ChipPresetSetting(id: "goldenHourTarget", labelEn: "Golden hour target arrival", labelFr: "Heure dorée d’arrivée cible", type: .time, defaultValue: .string("18:15")),
            ]
        ),
        ArchetypeChipDef(
            id: "spa-wellness", labelEn: "Hotel spa & recovery", labelFr: "Spa hôtel & récupération",
            archetype: .escapade, iconName: "Sparkles", colorTheme: .purple,
            descriptionEn: "Post-ride thermal spa session, sauna and refreshing drinks",
            descriptionFr: "Séance spa thermal après sortie, sauna et réhydratation",
            ruleTitleEn: "Hotel Spa & Evening Recovery Staging",
            ruleTitleFr: "Détente spa hôtel & récupération",
            ruleDescriptionEn: "Guarantees arriving with plenty of time for evening thermal relaxation.",
            ruleDescriptionFr: "Garantit une arrivée confortable pour profiter des thermes en soirée.",
            settingsFields: [
                ChipPresetSetting(id: "spaSessionDurationMin", labelEn: "Spa recovery duration (min)", labelFr: "Durée détente spa (min)", type: .number, defaultValue: .number(45), unit: "min"),
            ]
        ),
        ArchetypeChipDef(
            id: "local-gastronomy", labelEn: "Wine & Gastronomy", labelFr: "Terroir & gastronomie",
            archetype: .escapade, iconName: "Wine", colorTheme: .rose,
            descriptionEn: "Scheduled evening culinary dining reservation and vineyard stops",
            descriptionFr: "Réservation dîner du terroir et étapes vignobles",
            ruleTitleEn: "Regional Gastronomy & Evening Reservation",
            ruleTitleFr: "Gastronomie de terroir & dîner",
            ruleDescriptionEn: "Schedules prompt check-in ahead of evening restaurant table reservations.",
            ruleDescriptionFr: "Planifie l’arrivée pour être à l’heure aux réservations du soir.",
            settingsFields: [
                ChipPresetSetting(id: "dinnerReservationTime", labelEn: "Dinner reservation time", labelFr: "Heure réservation dîner", type: .time, defaultValue: .string("19:45")),
            ]
        ),
        ArchetypeChipDef(
            id: "scenic-waterways", labelEn: "Canal & Coastline paths", labelFr: "Canaux & voies côtières",
            archetype: .escapade, iconName: "Waves", colorTheme: .teal,
            descriptionEn: "Cruising flat riverbanks, estuary towpaths and scenic ocean dykes",
            descriptionFr: "Randonnée le long des fleuves, berges fluviales et digues côtières",
            ruleTitleEn: "Waterway & Coastal Towpaths",
            ruleTitleFr: "Voies sur berges & littoral",
            ruleDescriptionEn: "Applies smooth low-friction towpath pacing and models scenic bridge vistas.",
            ruleDescriptionFr: "Calibre l’allure régulière sur chemins de halage et vues panoramiques.",
            settingsFields: [
                ChipPresetSetting(id: "waterwaySpeedCapKmH", labelEn: "Towpath cruising pace (km/h)", labelFr: "Allure de croisière halage (km/h)", type: .number, defaultValue: .number(22), unit: "km/h"),
            ]
        ),
        ArchetypeChipDef(
            id: "bed-and-breakfast", labelEn: "Charming B&B check-in", labelFr: "Accueil chambre d’hôtes",
            archetype: .escapade, iconName: "Bed", colorTheme: .lime,
            descriptionEn: "Personal greeting by local hosts with secured bike courtyard and regional breakfast",
            descriptionFr: "Accueil personnalisé chez l’habitant avec cour fermée et petit-déjeuner maison",
            ruleTitleEn: "Bed & Breakfast Arrival Staging",
            ruleTitleFr: "Accueil chambre d’hôtes & hébergement",
            ruleDescriptionEn: "Aligns arrival timing with host greeting windows and secure indoor courtyard lockup.",
            ruleDescriptionFr: "Planifie l’heure d’arrivée avec la fenêtre de remise des clés.",
            settingsFields: [
                ChipPresetSetting(id: "hostGreetingTime", labelEn: "Host check-in time", labelFr: "Heure d’accueil hôte", type: .time, defaultValue: .string("17:30")),
            ]
        ),
        ArchetypeChipDef(
            id: "cultural-audio-guide", labelEn: "Cultural audio tour", labelFr: "Guide audio & patrimoine",
            archetype: .escapade, iconName: "Headphones", colorTheme: .emerald,
            descriptionEn: "Listening to historical landmark stories and local architecture episodes en route",
            descriptionFr: "Écoute d’histoires du patrimoine et architecture locale au fil des étapes",
            ruleTitleEn: "Cultural Audio & Waypoint Listening",
            ruleTitleFr: "Parcours audio culturel & pauses patrimoine",
            ruleDescriptionEn: "Allocates timing buffers for audio tour stops and landmark exploration.",
            ruleDescriptionFr: "Prévoit des marges pour les arrêts audio et la découverte patrimoniale.",
            settingsFields: [
                ChipPresetSetting(id: "audioStopBufferMin", labelEn: "Audio stop allowance (min)", labelFr: "Temps d’écoute & découverte (min)", type: .number, defaultValue: .number(15), unit: "min"),
            ]
        ),
    ]
}
