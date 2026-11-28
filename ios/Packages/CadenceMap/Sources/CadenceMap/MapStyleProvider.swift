import Foundation

/// Optional overrides for the vector tile source or MapLibre style URLs
/// (for example, pointing to a self-hosted Cloudflare R2 PMTiles / TileJSON endpoint).
public struct CadenceMapStyleConfiguration: Sendable, Equatable {
    public var vectorTileSourceURL: URL?
    public var glyphsURLTemplate: String?
    public var customLightStyleURL: URL?
    public var customDarkStyleURL: URL?

    public init(
        vectorTileSourceURL: URL? = nil,
        glyphsURLTemplate: String? = nil,
        customLightStyleURL: URL? = nil,
        customDarkStyleURL: URL? = nil
    ) {
        self.vectorTileSourceURL = vectorTileSourceURL
        self.glyphsURLTemplate = glyphsURLTemplate
        self.customLightStyleURL = customLightStyleURL
        self.customDarkStyleURL = customDarkStyleURL
    }

    public static let `default` = CadenceMapStyleConfiguration()
}

public enum CadenceMapStyleError: Error, Sendable, Equatable {
    case missingBundledStyle(String)
    case invalidStyleJSON(String)
    case missingRequiredField(String)
}

/// Loads, validates, and optionally rewrites Cadence's bundled MapLibre GL Style v8 files.
public struct CadenceMapStyleProvider: Sendable {
    public let configuration: CadenceMapStyleConfiguration

    public init(configuration: CadenceMapStyleConfiguration = .default) {
        self.configuration = configuration
    }

    /// Returns the raw bundled style JSON data for the requested theme, applying any configured
    /// tile source or glyphs URL overrides.
    public func styleJSONData(for theme: CadenceMapTheme) throws -> Data {
        let filename = theme.bundledStyleFilename
        guard let url = Bundle.module.url(forResource: filename, withExtension: "json") else {
            throw CadenceMapStyleError.missingBundledStyle(filename)
        }

        let rawData = try Data(contentsOf: url)
        guard var root = try JSONSerialization.jsonObject(with: rawData) as? [String: Any] else {
            throw CadenceMapStyleError.invalidStyleJSON("Root JSON object expected for \(filename)")
        }

        try Self.validateStyleObject(root, name: filename)

        var mutated = false
        if let customTileURL = configuration.vectorTileSourceURL,
           var sources = root["sources"] as? [String: Any],
           var primarySource = sources["openmaptiles"] as? [String: Any] {
            primarySource["url"] = customTileURL.absoluteString
            sources["openmaptiles"] = primarySource
            root["sources"] = sources
            mutated = true
        }

        if let customGlyphs = configuration.glyphsURLTemplate, !customGlyphs.isEmpty {
            root["glyphs"] = customGlyphs
            mutated = true
        }

        if !mutated {
            return rawData
        }
        return try JSONSerialization.data(withJSONObject: root, options: [.sortedKeys])
    }

    /// Resolves a style URL suitable for `MLNMapView` and `MLNOfflineStorage`.
    /// When no custom remote style URL is configured, returns either the direct bundled file URL
    /// or a materialized local file URL containing the overridden tile source.
    public func resolvedStyleURL(
        for theme: CadenceMapTheme,
        cacheDirectory: URL? = nil
    ) throws -> URL {
        switch theme {
        case .tarmacLight:
            if let custom = configuration.customLightStyleURL { return custom }
        case .oledDark:
            if let custom = configuration.customDarkStyleURL { return custom }
        }

        if configuration.vectorTileSourceURL == nil && configuration.glyphsURLTemplate == nil {
            guard let bundled = Bundle.module.url(
                forResource: theme.bundledStyleFilename,
                withExtension: "json"
            ) else {
                throw CadenceMapStyleError.missingBundledStyle(theme.bundledStyleFilename)
            }
            return bundled
        }

        let data = try styleJSONData(for: theme)
        let dir = cacheDirectory ?? FileManager.default.temporaryDirectory
            .appendingPathComponent("CadenceMapStyles", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let targetURL = dir.appendingPathComponent("\(theme.bundledStyleFilename)-custom.json")
        try data.write(to: targetURL, options: .atomic)
        return targetURL
    }

    /// Validates that a decoded MapLibre style JSON conforms to the required v8 schema fields.
    public static func validateStyleObject(_ root: [String: Any], name: String) throws {
        guard let version = root["version"] as? Int, version == 8 else {
            throw CadenceMapStyleError.missingRequiredField("\(name): version == 8")
        }
        guard let sources = root["sources"] as? [String: Any], !sources.isEmpty else {
            throw CadenceMapStyleError.missingRequiredField("\(name): sources")
        }
        guard let layers = root["layers"] as? [[String: Any]], !layers.isEmpty else {
            throw CadenceMapStyleError.missingRequiredField("\(name): layers")
        }
        let hasBackground = layers.contains { ($0["type"] as? String) == "background" }
        guard hasBackground else {
            throw CadenceMapStyleError.missingRequiredField("\(name): background layer")
        }
    }
}
