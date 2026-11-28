import Foundation
import CadenceCore

/// Visual map theme matching Cadence's Peloton & Tarmac Light and OLED Dark modes.
public enum CadenceMapTheme: String, Codable, Sendable, CaseIterable, Hashable {
    case tarmacLight = "tarmac-light"
    case oledDark = "oled-dark"

    public var bundledStyleFilename: String {
        switch self {
        case .tarmacLight: return "cadence-tarmac-light"
        case .oledDark: return "cadence-oled-dark"
        }
    }
}

/// Semantic hex palette for map overlays, surface lines, elevation scrub cursor,
/// start/finish yellow-vest pennants, and ETA-aware resupply POI markers.
public enum CadenceMapPalette {
    public struct RouteColors: Sendable, Equatable {
        public let casingHex: String
        public let baseLineHex: String
        public let pavedHex: String
        public let gravelHex: String
        public let singletrackHex: String
        public let scrubSegmentHex: String
        public let scrubHaloHex: String
        public let voltAccentHex: String
        public let inkHex: String
    }

    public static func routeColors(for theme: CadenceMapTheme) -> RouteColors {
        switch theme {
        case .tarmacLight:
            return RouteColors(
                casingHex: "#111111",
                baseLineHex: "#0284C7",
                pavedHex: "#0284C7",
                gravelHex: "#D97706",
                singletrackHex: "#E11D48",
                scrubSegmentHex: "#F2F455",
                scrubHaloHex: "#111111",
                voltAccentHex: "#F2F455",
                inkHex: "#111111"
            )
        case .oledDark:
            return RouteColors(
                casingHex: "#0B132B",
                baseLineHex: "#38BDF8",
                pavedHex: "#38BDF8",
                gravelHex: "#F59E0B",
                singletrackHex: "#FB7185",
                scrubSegmentHex: "#F2F455",
                scrubHaloHex: "#000000",
                voltAccentHex: "#F2F455",
                inkHex: "#111111"
            )
        }
    }

    public static func surfaceHex(for surface: SurfaceType, theme: CadenceMapTheme) -> String {
        let colors = routeColors(for: theme)
        switch surface {
        case .paved: return colors.pavedHex
        case .gravel: return colors.gravelHex
        case .singletrack: return colors.singletrackHex
        }
    }

    /// Returns the marker fill hex color for a resupply POI, prioritizing ETA opening status
    /// for bakeries/food/shops while keeping water/cemetery/bailout immediately recognizable.
    public static func poiColorHex(
        category: AmenityCategory,
        openStatus: ArrivalOpenStatus,
        isPinned: Bool,
        theme: CadenceMapTheme
    ) -> String {
        if isPinned {
            return "#F2F455"
        }

        // ETA-aware coloring for time-sensitive stops (bakeries, cafes, bike shops, essentials)
        if category == .food || category == .mechanix || category == .essentials {
            switch openStatus {
            case .open:
                return theme == .oledDark ? "#34D399" : "#10B981"
            case .closingSoon:
                return theme == .oledDark ? "#FBBF24" : "#D97706"
            case .closed:
                return theme == .oledDark ? "#FB7185" : "#E11D48"
            case .unknown:
                break
            }
        }

        switch category {
        case .water:
            return theme == .oledDark ? "#38BDF8" : "#0284C7"
        case .cemetery:
            return theme == .oledDark ? "#818CF8" : "#4F46E5"
        case .food:
            return theme == .oledDark ? "#FB923C" : "#EA580C"
        case .mechanix:
            return theme == .oledDark ? "#94A3B8" : "#475569"
        case .essentials:
            return theme == .oledDark ? "#2DD4BF" : "#0D9488"
        case .bailout:
            return theme == .oledDark ? "#A78BFA" : "#7C3AED"
        }
    }

    /// Priority rank for symbol layering / overlap sorting (higher renders on top).
    public static func poiPriority(category: AmenityCategory, openStatus: ArrivalOpenStatus, isPinned: Bool) -> Int {
        if isPinned { return 100 }
        let base: Int
        switch category {
        case .water: base = 80
        case .cemetery: base = 70
        case .food: base = 60
        case .bailout: base = 50
        case .mechanix: base = 40
        case .essentials: base = 30
        }
        switch openStatus {
        case .open: return base + 8
        case .closingSoon: return base + 4
        case .unknown: return base
        case .closed: return max(5, base - 20)
        }
    }
}
