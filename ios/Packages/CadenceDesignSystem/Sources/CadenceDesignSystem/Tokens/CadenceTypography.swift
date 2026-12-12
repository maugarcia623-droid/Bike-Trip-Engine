import SwiftUI
import CoreText
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Dual-voice Allo Variable typography mode:
/// - `rounded`: `ROND = 100` with dotted zeroes (`cv05`) for metrics, headers, chips, and badges.
/// - `sharp`: `ROND = 0` with slashed zeroes (`zero`) for body copy, checklists, and form inputs.
public enum CadenceFontVoice: String, Sendable, CaseIterable {
    case rounded
    case sharp
}

/// Semantic typography scale mapping Cadence's design hierarchy to Dynamic Type text styles.
public enum CadenceTextStyle: Sendable {
    case kpiHero
    case kpi
    case cardTitle
    case cardSubtitle
    case sectionHeading
    case body
    case caption
    case eyebrow
    case chip
}

/// Registers and resolves Cadence's bundled `AlloVariable.ttf` (SIL OFL 1.1) with full
/// Dynamic Type scaling and OpenType feature parity (`ss03`, `cv03`, `cv05`/`zero`, `clig`).
public enum CadenceFonts {
    public static var bundledFontURL: URL? {
        Bundle.module.url(forResource: "AlloVariable", withExtension: "ttf", subdirectory: "Fonts")
            ?? Bundle.module.url(forResource: "AlloVariable", withExtension: "ttf")
    }

    private static let _registrationResult: Bool = {
        guard let url = bundledFontURL else { return false }
        var error: Unmanaged<CFError>?
        let success = CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error)
        if success {
            return true
        }
        // Already registered in the current process is treated as success
        if let err = error?.takeRetainedValue(),
           CFErrorGetCode(err) == CTFontManagerError.alreadyRegistered.rawValue {
            return true
        }
        return false
    }()

    /// Font family name matching the `nameID=1` table entry inside `AlloVariable.ttf`.
    public static let alloFamilyName = "Allo Variable"

    @discardableResult
    public static func registerFontsIfNeeded() -> Bool {
        _registrationResult
    }

    /// Resolves the actual CoreText family name produced for a given voice/weight — useful in unit tests
    /// to verify that `Allo Variable` is loaded rather than silently falling back to Helvetica.
    public static func resolvedFamilyName(
        size: CGFloat = 17,
        weight: Font.Weight = .bold,
        voice: CadenceFontVoice = .rounded
    ) -> String {
        guard registerFontsIfNeeded() else { return "System" }
        let ctFont = makeCTFont(size: size, weight: weight, voice: voice)
        return CTFontCopyFamilyName(ctFont) as String
    }

    /// Resolves the active CoreText variation axes (`wght`, `ROND`, `opsz`) for verification.
    public static func resolvedVariationAxes(
        size: CGFloat = 17,
        weight: Font.Weight = .bold,
        voice: CadenceFontVoice = .rounded,
        tabular: Bool = false
    ) -> [String: Double] {
        guard registerFontsIfNeeded() else { return [:] }
        let ctFont = makeCTFont(size: size, weight: weight, voice: voice, tabular: tabular)
        guard let dict = CTFontCopyVariation(ctFont) as? [NSNumber: Double] else { return [:] }
        var result: [String: Double] = [:]
        for (key, value) in dict {
            let tag = key.uint32Value
            let chars: [UInt8] = [
                UInt8((tag >> 24) & 0xFF),
                UInt8((tag >> 16) & 0xFF),
                UInt8((tag >> 8) & 0xFF),
                UInt8(tag & 0xFF),
            ]
            if let name = String(bytes: chars, encoding: .ascii) {
                result[name] = value
            }
        }
        return result
    }

    public static func font(
        size: CGFloat,
        weight: Font.Weight = .regular,
        voice: CadenceFontVoice = .rounded,
        relativeTo textStyle: Font.TextStyle = .body,
        tabular: Bool = false
    ) -> Font {
        guard registerFontsIfNeeded() else {
            return .system(textStyle, design: voice == .rounded ? .rounded : .default).weight(weight)
        }

        let scaledSize: CGFloat
        #if canImport(UIKit)
        scaledSize = UIFontMetrics(forTextStyle: uiTextStyle(textStyle)).scaledValue(for: size)
        #else
        scaledSize = size
        #endif

        let ctFont = makeCTFont(size: scaledSize, weight: weight, voice: voice, tabular: tabular)

        #if canImport(UIKit)
        return Font(ctFont as UIFont)
        #elseif canImport(AppKit)
        return Font(ctFont as NSFont)
        #else
        return .custom(alloFamilyName, size: scaledSize, relativeTo: textStyle)
        #endif
    }

    /// Fixed-size CoreText Allo Variable font (unaffected by Dynamic Type) for pixel-exact
    /// graphics renderers such as 1080×1920 Share Studio cards and real-scale PDFs.
    public static func fixedCTFont(
        size: CGFloat,
        weight: Font.Weight = .regular,
        voice: CadenceFontVoice = .rounded,
        tabular: Bool = false
    ) -> CTFont {
        _ = registerFontsIfNeeded()
        return makeCTFont(size: size, weight: weight, voice: voice, tabular: tabular)
    }

    #if canImport(UIKit)
    /// Fixed-size UIFont backed by Allo Variable for CoreGraphics / UIKit text rendering.
    public static func fixedUIFont(
        size: CGFloat,
        weight: Font.Weight = .regular,
        voice: CadenceFontVoice = .rounded,
        tabular: Bool = false
    ) -> UIFont {
        guard registerFontsIfNeeded() else {
            let uiWeight: UIFont.Weight = {
                switch weight {
                case .ultraLight: return .ultraLight
                case .thin: return .thin
                case .light: return .light
                case .regular: return .regular
                case .medium: return .medium
                case .semibold: return .semibold
                case .bold: return .bold
                case .heavy: return .heavy
                case .black: return .black
                default: return .regular
                }
            }()
            let base = UIFont.systemFont(ofSize: size, weight: uiWeight)
            if voice == .rounded, let desc = base.fontDescriptor.withDesign(.rounded) {
                return UIFont(descriptor: desc, size: size)
            }
            return base
        }
        return makeCTFont(size: size, weight: weight, voice: voice, tabular: tabular) as UIFont
    }
    #endif

    // MARK: - CoreText Variable Axes & OpenType Features

    private static func fourCC(_ s: String) -> NSNumber {
        var result: UInt32 = 0
        for byte in s.utf8.prefix(4) {
            result = (result << 8) | UInt32(byte)
        }
        return NSNumber(value: result)
    }

    private static func makeCTFont(
        size: CGFloat,
        weight: Font.Weight,
        voice: CadenceFontVoice,
        tabular: Bool = false
    ) -> CTFont {
        let descriptor = makeAlloDescriptor(size: size, weight: weight, voice: voice, tabular: tabular)
        return CTFontCreateWithFontDescriptor(descriptor, size, nil)
    }

    private static func makeAlloDescriptor(
        size: CGFloat,
        weight: Font.Weight,
        voice: CadenceFontVoice,
        tabular: Bool = false
    ) -> CTFontDescriptor {
        let numericWeight = numericFontWeight(weight, voice: voice)
        let rondValue: Double = voice == .rounded ? 100.0 : 0.0
        let opszValue: Double = min(32.0, max(9.0, Double(size)))

        let variations: [NSNumber: Double] = [
            fourCC("wght"): numericWeight,
            fourCC("ROND"): rondValue,
            fourCC("opsz"): opszValue,
        ]

        // Enable OpenType stylistic sets: ss03 (open 4/6/9), cv03 (tailed l), cv05/zero, clig
        let typeKey = kCTFontFeatureTypeIdentifierKey as String
        let selectorKey = kCTFontFeatureSelectorIdentifierKey as String
        var featureSettings: [[String: Any]] = [
            [
                typeKey: kStylisticAlternativesType,
                selectorKey: kStylisticAltThreeOnSelector,
            ],
            [
                typeKey: kCharacterAlternativesType,
                selectorKey: 3, // cv03 tailed lowercase l
            ],
            [
                typeKey: kLigaturesType,
                selectorKey: kContextualLigaturesOnSelector,
            ],
        ]

        if voice == .rounded {
            featureSettings.append([
                typeKey: kCharacterAlternativesType,
                selectorKey: 5, // cv05 dotted zeroes
            ])
        } else {
            featureSettings.append([
                typeKey: kTypographicExtrasType,
                selectorKey: kSlashedZeroOnSelector, // zero slashed zeroes
            ])
        }

        if tabular {
            featureSettings.append([
                typeKey: kNumberSpacingType,
                selectorKey: kMonospacedNumbersSelector,
            ])
        }

        let attrs: [CFString: Any] = [
            kCTFontFamilyNameAttribute: alloFamilyName,
            kCTFontVariationAttribute: variations,
            kCTFontFeatureSettingsAttribute: featureSettings,
        ]
        return CTFontDescriptorCreateWithAttributes(attrs as CFDictionary)
    }

    private static func numericFontWeight(_ weight: Font.Weight, voice: CadenceFontVoice) -> Double {
        let base: Double = {
            switch weight {
            case .ultraLight: return 200
            case .thin: return 100
            case .light: return 300
            case .regular: return 400
            case .medium: return 500
            case .semibold: return 600
            case .bold: return 700
            case .heavy: return 800
            case .black: return 900
            default: return 400
            }
        }()
        // Rounded terminals (ROND=100) appear visually lighter in CoreText than on the web;
        // stepping up one weight grade matches the web's font-semibold / font-bold / font-extrabold hierarchy.
        guard voice == .rounded else { return base }
        if base >= 800 { return min(900, base + 50) }
        return min(900, base + 100)
    }

    #if canImport(UIKit)
    private static func uiTextStyle(_ style: Font.TextStyle) -> UIFont.TextStyle {
        switch style {
        case .largeTitle: return .largeTitle
        case .title: return .title1
        case .title2: return .title2
        case .title3: return .title3
        case .headline: return .headline
        case .subheadline: return .subheadline
        case .callout: return .callout
        case .footnote: return .footnote
        case .caption: return .caption1
        case .caption2: return .caption2
        default: return .body
        }
    }
    #elseif canImport(AppKit)
    private static func nsWeight(_ weight: Font.Weight) -> NSFont.Weight {
        switch weight {
        case .ultraLight: return .ultraLight
        case .thin: return .thin
        case .light: return .light
        case .regular: return .regular
        case .medium: return .medium
        case .semibold: return .semibold
        case .bold: return .bold
        case .heavy: return .heavy
        case .black: return .black
        default: return .regular
        }
    }
    #endif
}

public extension View {
    /// Applies Cadence's Allo Variable font hierarchy with Dynamic Type scaling and optional tabular numerals.
    @ViewBuilder
    func cadenceFont(
        _ style: CadenceTextStyle,
        voice: CadenceFontVoice? = nil,
        tabular: Bool = true
    ) -> some View {
        let spec: (size: CGFloat, weight: Font.Weight, defaultVoice: CadenceFontVoice, rel: Font.TextStyle, tracking: CGFloat) = {
            switch style {
            case .kpiHero: return (36, .bold, .rounded, .largeTitle, -0.9)
            case .kpi: return (22, .bold, .rounded, .title2, -0.4)
            case .cardTitle: return (17, .semibold, .rounded, .headline, -0.25)
            case .cardSubtitle: return (13, .regular, .sharp, .subheadline, 0)
            case .sectionHeading: return (14.5, .semibold, .rounded, .subheadline, -0.15)
            case .body: return (14, .regular, .sharp, .body, 0)
            case .caption: return (12, .medium, .sharp, .caption, 0)
            case .eyebrow: return (10.5, .semibold, .rounded, .caption2, 0.4)
            case .chip: return (12, .semibold, .rounded, .caption, 0.05)
            }
        }()

        let resolvedFont = CadenceFonts.font(
            size: spec.size,
            weight: spec.weight,
            voice: voice ?? spec.defaultVoice,
            relativeTo: spec.rel,
            tabular: tabular
        )

        self.font(resolvedFont).tracking(spec.tracking)
    }
}
