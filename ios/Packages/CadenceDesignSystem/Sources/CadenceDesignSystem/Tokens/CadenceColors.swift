import SwiftUI
import CadenceCore
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Light + OLED Dark hex pair for programmatic contrast audits and fallback resolution.
public struct CadenceColorPair: Sendable, Equatable {
    public let lightHex: String
    public let darkHex: String

    public init(lightHex: String, darkHex: String) {
        self.lightHex = lightHex
        self.darkHex = darkHex
    }
}

/// WCAG 2.1 relative luminance and contrast ratio calculator.
public enum CadenceColorContrast {
    public static func rgbComponents(from hex: String) -> (r: Double, g: Double, b: Double)? {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        guard cleaned.count == 6, let value = UInt64(cleaned, radix: 16) else { return nil }
        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >> 8) & 0xFF) / 255.0
        let b = Double(value & 0xFF) / 255.0
        return (r, g, b)
    }

    public static func relativeLuminance(hex: String) -> Double? {
        guard let (r, g, b) = rgbComponents(from: hex) else { return nil }
        func linearize(_ c: Double) -> Double {
            c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linearize(r) + 0.7152 * linearize(g) + 0.0722 * linearize(b)
    }

    public static func contrastRatio(hex1: String, hex2: String) -> Double? {
        guard let l1 = relativeLuminance(hex: hex1),
              let l2 = relativeLuminance(hex: hex2)
        else { return nil }
        let lighter = max(l1, l2)
        let darker = min(l1, l2)
        return (lighter + 0.05) / (darker + 0.05)
    }
}

/// Semantic Peloton & Tarmac colors backed by `Colors.xcassets` in `Bundle.module`.
public enum CadenceColors {
    // MARK: - Surface Elevation Hierarchy
    public static let canvas = Color("CadenceCanvas", bundle: .module)
    public static let well = Color("CadenceWell", bundle: .module)
    public static let card = Color("CadenceCard", bundle: .module)
    public static let pod = Color("CadencePod", bundle: .module)
    public static let chip = Color("CadenceChip", bundle: .module)
    public static let chipHover = Color("CadenceChipHover", bundle: .module)
    public static let elevated = Color("CadenceElevated", bundle: .module)

    // MARK: - Ink & Typography Hierarchy
    public static let ink = Color("CadenceInk", bundle: .module)
    public static let inkSecondary = Color("CadenceInkSecondary", bundle: .module)
    public static let inkMuted = Color("CadenceInkMuted", bundle: .module)
    public static let inkInverse = Color("CadenceInkInverse", bundle: .module)

    // MARK: - Brand Volt & Yellow-Vest
    public static let volt = Color("CadenceVolt", bundle: .module)
    public static let voltDim = Color("CadenceVoltDim", bundle: .module)
    public static let voltLime = Color("CadenceVoltLime", bundle: .module)

    // MARK: - Beacons
    public static let beaconGreen = Color("CadenceBeaconGreen", bundle: .module)
    public static let beaconAmber = Color("CadenceBeaconAmber", bundle: .module)
    public static let beaconRed = Color("CadenceBeaconRed", bundle: .module)

    // MARK: - Asphalt & Road Graphic Strokes
    public static let laneDash = Color("CadenceLaneDash", bundle: .module)
    public static let laneDashStrong = Color("CadenceLaneDashStrong", bundle: .module)
    public static let tarmacHatch = Color("CadenceTarmacHatch", bundle: .module)
    public static let tarmacHatchBorder = Color("CadenceTarmacHatchBorder", bundle: .module)

    // MARK: - Precision Hairline Rims (Light Tarmac & OLED Dark)
    public static let hairline = adaptive(
        lightHex: "#111111", lightAlpha: 0.06,
        darkHex: "#FFFFFF", darkAlpha: 0.085
    )
    public static let hairlineSubtle = adaptive(
        lightHex: "#111111", lightAlpha: 0.045,
        darkHex: "#FFFFFF", darkAlpha: 0.06
    )
    public static let hairlineStrong = adaptive(
        lightHex: "#111111", lightAlpha: 0.11,
        darkHex: "#FFFFFF", darkAlpha: 0.13
    )
    public static let dividerHairline = adaptive(
        lightHex: "#111111", lightAlpha: 0.07,
        darkHex: "#FFFFFF", darkAlpha: 0.08
    )

    // MARK: - Exact Hex Pairs (for contrast verification & Canvas rendering)
    public static let semanticPairs: [String: CadenceColorPair] = [
        "canvas": CadenceColorPair(lightHex: "#E5E3DD", darkHex: "#000000"),
        "well": CadenceColorPair(lightHex: "#DBD8D1", darkHex: "#0D0D0F"),
        "card": CadenceColorPair(lightHex: "#FFFFFF", darkHex: "#161618"),
        "pod": CadenceColorPair(lightHex: "#F4F3EF", darkHex: "#202023"),
        "chip": CadenceColorPair(lightHex: "#EBE9E3", darkHex: "#2C2C30"),
        "ink": CadenceColorPair(lightHex: "#111111", darkHex: "#F5F5F7"),
        "inkSecondary": CadenceColorPair(lightHex: "#3D3C38", darkHex: "#A8A8AE"),
        "inkMuted": CadenceColorPair(lightHex: "#66645E", darkHex: "#84848C"),
        "inkInverse": CadenceColorPair(lightHex: "#FFFFFF", darkHex: "#0C0C0E"),
        "volt": CadenceColorPair(lightHex: "#F2F455", darkHex: "#F2F455"),
        "voltText": CadenceColorPair(lightHex: "#4D5200", darkHex: "#4D5200"),
    ]

    public static func adaptive(
        lightHex: String,
        lightAlpha: Double = 1.0,
        darkHex: String,
        darkAlpha: Double = 1.0
    ) -> Color {
        let light = CadenceColorContrast.rgbComponents(from: lightHex) ?? (0, 0, 0)
        let dark = CadenceColorContrast.rgbComponents(from: darkHex) ?? (1, 1, 1)

        #if canImport(UIKit)
        return Color(uiColor: UIColor { traits in
            if traits.userInterfaceStyle == .dark {
                return UIColor(red: dark.r, green: dark.g, blue: dark.b, alpha: darkAlpha)
            }
            return UIColor(red: light.r, green: light.g, blue: light.b, alpha: lightAlpha)
        })
        #elseif canImport(AppKit)
        return Color(nsColor: NSColor(name: nil) { appearance in
            let match = appearance.bestMatch(from: [.darkAqua, .aqua])
            if match == .darkAqua {
                return NSColor(srgbRed: dark.r, green: dark.g, blue: dark.b, alpha: darkAlpha)
            }
            return NSColor(srgbRed: light.r, green: light.g, blue: light.b, alpha: lightAlpha)
        })
        #else
        return Color(red: light.r, green: light.g, blue: light.b, opacity: lightAlpha)
        #endif
    }

    public static func hex(_ hex: String, alpha: Double = 1.0) -> Color {
        let c = CadenceColorContrast.rgbComponents(from: hex) ?? (0, 0, 0)
        return Color(red: c.r, green: c.g, blue: c.b, opacity: alpha)
    }
}

// MARK: - 10-Palette + Greyscale Layered Token Matrix

public enum LayeredTokenTheme: String, Codable, Sendable, CaseIterable, Hashable {
    case amber
    case blue
    case purple
    case emerald
    case orange
    case teal
    case lime
    case sky
    case rose
    case yellowVest = "yellow-vest"
    case greyscale

    public init(_ chipTheme: ChipTheme) {
        switch chipTheme {
        case .amber: self = .amber
        case .blue: self = .blue
        case .purple: self = .purple
        case .emerald: self = .emerald
        case .orange: self = .orange
        case .teal: self = .teal
        case .lime: self = .lime
        case .sky: self = .sky
        case .rose: self = .rose
        case .yellowVest: self = .yellowVest
        }
    }
}

public struct ChipPaletteTokens: Sendable {
    public let surface: Color
    public let primary: Color
    public let selectedRing: Color
    public let dot: Color

    public let surfaceHex: CadenceColorPair
    public let primaryHex: CadenceColorPair
    public let selectedRingHex: CadenceColorPair

    public init(
        lightSurface: String,
        lightSurfaceAlpha: Double = 1.0,
        darkSurface: String,
        darkSurfaceAlpha: Double = 0.40,
        lightPrimary: String,
        darkPrimary: String,
        lightRing: String,
        darkRing: String
    ) {
        self.surface = CadenceColors.adaptive(
            lightHex: lightSurface,
            lightAlpha: lightSurfaceAlpha,
            darkHex: darkSurface,
            darkAlpha: darkSurfaceAlpha
        )
        self.primary = CadenceColors.adaptive(lightHex: lightPrimary, darkHex: darkPrimary)
        self.selectedRing = CadenceColors.adaptive(lightHex: lightRing, darkHex: darkRing)
        self.dot = self.selectedRing
        self.surfaceHex = CadenceColorPair(lightHex: lightSurface, darkHex: darkSurface)
        self.primaryHex = CadenceColorPair(lightHex: lightPrimary, darkHex: darkPrimary)
        self.selectedRingHex = CadenceColorPair(lightHex: lightRing, darkHex: darkRing)
    }
}

public enum CadenceChipTokens {
    public static func tokens(for theme: LayeredTokenTheme) -> ChipPaletteTokens {
        switch theme {
        case .amber:
            return ChipPaletteTokens(
                lightSurface: "#FFFBEB", darkSurface: "#451A03",
                lightPrimary: "#92400E", darkPrimary: "#FCD34D",
                lightRing: "#F59E0B", darkRing: "#FBBF24"
            )
        case .blue:
            return ChipPaletteTokens(
                lightSurface: "#EFF6FF", darkSurface: "#172554",
                lightPrimary: "#1D4ED8", darkPrimary: "#93C5FD",
                lightRing: "#2563EB", darkRing: "#3B82F6"
            )
        case .purple:
            return ChipPaletteTokens(
                lightSurface: "#FAF5FF", darkSurface: "#3B0764",
                lightPrimary: "#7E22CE", darkPrimary: "#D8B4FE",
                lightRing: "#9333EA", darkRing: "#C084FC"
            )
        case .emerald:
            return ChipPaletteTokens(
                lightSurface: "#ECFDF5", darkSurface: "#022C22",
                lightPrimary: "#047857", darkPrimary: "#6EE7B7",
                lightRing: "#059669", darkRing: "#10B981"
            )
        case .orange:
            return ChipPaletteTokens(
                lightSurface: "#FFF7ED", darkSurface: "#431407",
                lightPrimary: "#C2410C", darkPrimary: "#FDBA74",
                lightRing: "#F97316", darkRing: "#FB923C"
            )
        case .teal:
            return ChipPaletteTokens(
                lightSurface: "#F0FDFA", darkSurface: "#042F2E",
                lightPrimary: "#115E59", darkPrimary: "#5EEAD4",
                lightRing: "#0D9488", darkRing: "#2DD4BF"
            )
        case .lime:
            return ChipPaletteTokens(
                lightSurface: "#F7FEE7", darkSurface: "#1A2E05",
                lightPrimary: "#3F6212", darkPrimary: "#BEF264",
                lightRing: "#65A30D", darkRing: "#A3E635"
            )
        case .sky:
            return ChipPaletteTokens(
                lightSurface: "#F0F9FF", darkSurface: "#082F49",
                lightPrimary: "#0369A1", darkPrimary: "#7DD3FC",
                lightRing: "#0EA5E9", darkRing: "#38BDF8"
            )
        case .rose:
            return ChipPaletteTokens(
                lightSurface: "#FFF1F2", darkSurface: "#4C0519",
                lightPrimary: "#BE123C", darkPrimary: "#FDA4AF",
                lightRing: "#F43F5E", darkRing: "#FB7185"
            )
        case .yellowVest:
            return ChipPaletteTokens(
                lightSurface: "#FAFFCB", darkSurface: "#1F2203", darkSurfaceAlpha: 0.70,
                lightPrimary: "#4D5200", darkPrimary: "#DFFF00",
                lightRing: "#A3B300", darkRing: "#DFFF00"
            )
        case .greyscale:
            return ChipPaletteTokens(
                lightSurface: "#F4F4F5", darkSurface: "#27272A", darkSurfaceAlpha: 0.70,
                lightPrimary: "#52525B", darkPrimary: "#D4D4D8",
                lightRing: "#71717A", darkRing: "#A1A1AA"
            )
        }
    }

    public static func tokens(for chipTheme: ChipTheme) -> ChipPaletteTokens {
        tokens(for: LayeredTokenTheme(chipTheme))
    }
}
