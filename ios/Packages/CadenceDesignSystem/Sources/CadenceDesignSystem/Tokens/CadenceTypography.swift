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

    @discardableResult
    public static func registerFontsIfNeeded() -> Bool {
        _registrationResult
    }

    public static func font(
        size: CGFloat,
        weight: Font.Weight = .regular,
        voice: CadenceFontVoice = .rounded,
        relativeTo textStyle: Font.TextStyle = .body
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

        let descriptor = makeAlloDescriptor(size: scaledSize, weight: weight, voice: voice)

        #if canImport(UIKit)
        let uiFont = UIFont(descriptor: descriptor, size: scaledSize)
        return Font(uiFont)
        #elseif canImport(AppKit)
        let nsFont = NSFont(descriptor: descriptor, size: scaledSize)
            ?? NSFont.systemFont(ofSize: scaledSize, weight: nsWeight(weight))
        return Font(nsFont)
        #else
        return .custom("Allo", size: scaledSize, relativeTo: textStyle)
        #endif
    }

    // MARK: - CoreText Variable Axes & OpenType Features

    private static func fourCC(_ s: String) -> NSNumber {
        var result: UInt32 = 0
        for byte in s.utf8.prefix(4) {
            result = (result << 8) | UInt32(byte)
        }
        return NSNumber(value: result)
    }

    private static func makeAlloDescriptor(
        size: CGFloat,
        weight: Font.Weight,
        voice: CadenceFontVoice
    ) -> CTFontDescriptor {
        let numericWeight = numericFontWeight(weight)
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
                typeKey: kNumberCaseType,
                selectorKey: 0,
            ])
        }

        let attrs: [CFString: Any] = [
            kCTFontFamilyNameAttribute: "Allo",
            kCTFontVariationAttribute: variations,
            kCTFontFeatureSettingsAttribute: featureSettings,
        ]
        return CTFontDescriptorCreateWithAttributes(attrs as CFDictionary)
    }

    private static func numericFontWeight(_ weight: Font.Weight) -> Double {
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
        let spec: (size: CGFloat, weight: Font.Weight, defaultVoice: CadenceFontVoice, rel: Font.TextStyle) = {
            switch style {
            case .kpiHero: return (32, .bold, .rounded, .largeTitle)
            case .kpi: return (26, .semibold, .rounded, .title)
            case .cardTitle: return (17, .semibold, .rounded, .headline)
            case .cardSubtitle: return (13, .regular, .sharp, .subheadline)
            case .sectionHeading: return (15, .bold, .rounded, .subheadline)
            case .body: return (14, .regular, .sharp, .body)
            case .caption: return (12, .medium, .sharp, .caption)
            case .eyebrow: return (10, .bold, .rounded, .caption2)
            case .chip: return (12, .bold, .rounded, .caption)
            }
        }()

        let resolvedFont = CadenceFonts.font(
            size: spec.size,
            weight: spec.weight,
            voice: voice ?? spec.defaultVoice,
            relativeTo: spec.rel
        )

        if tabular {
            self.font(resolvedFont).monospacedDigit()
        } else {
            self.font(resolvedFont)
        }
    }
}
