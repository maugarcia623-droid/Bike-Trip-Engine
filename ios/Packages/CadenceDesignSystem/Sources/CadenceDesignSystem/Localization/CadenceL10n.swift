import Foundation
import CadenceCore

/// Lightweight, thread-safe reader for the compiled `Localizable.xcstrings` (`en.lproj` / `fr.lproj`)
/// bundled inside `CadenceDesignSystem`. Supports deterministic in-app EN/FR language switching
/// as well as `{placeholder}` interpolation.
public enum CadenceL10n {
    private static let catalog: [String: [String: String]] = {
        var byLang: [String: [String: String]] = [:]
        for langCode in ["en", "fr"] {
            if let lprojURL = Bundle.module.url(forResource: langCode, withExtension: "lproj"),
               let lprojBundle = Bundle(url: lprojURL),
               let stringsURL = lprojBundle.url(forResource: "Localizable", withExtension: "strings"),
               let data = try? Data(contentsOf: stringsURL),
               let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: String] {
                byLang[langCode] = plist
            } else if let stringsURL = Bundle.module.url(
                forResource: "Localizable",
                withExtension: "strings",
                subdirectory: "\(langCode).lproj"
            ),
            let data = try? Data(contentsOf: stringsURL),
            let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: String] {
                byLang[langCode] = plist
            }
        }

        var merged: [String: [String: String]] = [:]
        let allKeys = Set(byLang["en"]?.keys.map { $0 } ?? [])
            .union(byLang["fr"]?.keys.map { $0 } ?? [])
        merged.reserveCapacity(allKeys.count)

        for key in allKeys {
            var entry: [String: String] = [:]
            if let enVal = byLang["en"]?[key] { entry["en"] = enVal }
            if let frVal = byLang["fr"]?[key] { entry["fr"] = frVal }
            merged[key] = entry
        }
        return merged
    }()

    /// Total number of localization keys loaded from the compiled string catalog.
    public static var keyCount: Int {
        catalog.count
    }

    /// Resolves a localized string by key for `lang` (defaults to `.en` if nil or missing),
    /// replacing any `{placeholder}` tokens with values from `args`.
    public static func string(
        _ key: String,
        lang: CadenceLang? = nil,
        args: [String: String] = [:]
    ) -> String {
        let resolvedLang = lang ?? .en
        let langCode = resolvedLang == .fr ? "fr" : "en"

        var template = catalog[key]?[langCode]
            ?? catalog[key]?["en"]
            ?? Bundle.module.localizedString(forKey: key, value: key, table: nil)

        if !args.isEmpty {
            for (argKey, argValue) in args {
                template = template.replacingOccurrences(of: "{\(argKey)}", with: argValue)
            }
        }
        return template
    }
}
