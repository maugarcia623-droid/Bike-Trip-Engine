import Foundation

/// Navigation destinations pushed onto the root `NavigationStack`.
public enum AppDestination: Hashable, Sendable {
    case ridePlan(tripId: String)
    case settings
    case multiToolPlaceholder
}

/// Modal sheets presented from Home or Settings.
public enum ActiveSheet: String, Identifiable, Sendable {
    case onboarding
    case garage
    case tripSwitcher
    case quickRideBuilder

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
        case .light: return "Warm Tarmac Light"
        case .dark: return "OLED Dark"
        }
    }

    public var labelFr: String {
        switch self {
        case .system: return "Système"
        case .light: return "Tarmac Clair"
        case .dark: return "Sombre OLED"
        }
    }
}

/// Cloud sync indicator state for the top bar beacon.
public enum SyncBadgeState: Sendable, Equatable {
    case local
    case syncing
    case synced
}
