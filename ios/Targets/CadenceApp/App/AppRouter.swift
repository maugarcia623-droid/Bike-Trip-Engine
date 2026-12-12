import Foundation

/// Interactive Cycling Multi-Tool tabs matching `src/components/tools/FreeWebToolsView.tsx`.
public enum MultiToolTab: String, CaseIterable, Identifiable, Hashable, Sendable {
    case tyrePressure = "tyre-pressure"
    case flipLoop = "flip-my-loop"
    case fuelPlan = "fuel-plan"
    case waterBakery = "water-bakery"
    case whatToWear = "what-to-wear"
    case leaveBy = "leave-by"
    case stemSticker = "stem-sticker"

    public var id: String { rawValue }
}

/// Navigation destinations pushed onto the root `NavigationStack`.
public enum AppDestination: Hashable, Sendable {
    case ridePlan(tripId: String)
    case settings
    case multiTool(initialTab: MultiToolTab?)
    case ridePassport(initialTripId: String?)
}

/// Modal sheets presented from Home or Ride Plan.
public enum ActiveSheet: String, Identifiable, Sendable {
    case onboarding
    case garage
    case tripSwitcher
    case quickRideBuilder
    case weatherConditions
    case tripSetup
    case longRouteChoice
    case stageSlicer
    case exportSheet
    case shareStudio
    case printRideSheet
    case printStemSticker

    public var id: String { rawValue }
}

/// User-selectable color appearance override.
public enum CadenceAppearanceMode: String, CaseIterable, Identifiable, Sendable {
    case system
    case light
    case dark

    public var id: String { rawValue }

    public var labelEn: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    public var labelFr: String {
        switch self {
        case .system: return "Système"
        case .light: return "Clair"
        case .dark: return "Sombre"
        }
    }
}

/// Cloud sync indicator state for the top bar beacon.
public enum SyncBadgeState: Sendable, Equatable {
    case local
    case syncing
    case synced
}
