import Foundation
import CadenceCore

public enum OvernightSpotKind: String, Codable, Sendable, CaseIterable, Equatable {
    case campsite
    case lodging
    case station
    case town
}

public struct OvernightSpot: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var name: String
    public var kind: OvernightSpotKind
    public var lat: Double
    public var lon: Double
    public var distanceFromCutKm: Double
    public var subtitle: String?

    public init(
        id: String,
        name: String,
        kind: OvernightSpotKind,
        lat: Double,
        lon: Double,
        distanceFromCutKm: Double,
        subtitle: String? = nil
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.lat = lat
        self.lon = lon
        self.distanceFromCutKm = distanceFromCutKm
        self.subtitle = subtitle
    }
}

public actor OvernightFinderService {
    private let locationService: LocationSearchService
    private let overpassService: OverpassCorridorService
    private let session: URLSession

    private var placeNameCache: [String: String] = [:]
    private var overnightCache: [String: [OvernightSpot]] = [:]

    public init(
        locationService: LocationSearchService = LocationSearchService(),
        overpassService: OverpassCorridorService = OverpassCorridorService(),
        session: URLSession = .shared
    ) {
        self.locationService = locationService
        self.overpassService = overpassService
        self.session = session
    }

    private static func coordCacheKey(lat: Double, lon: Double, precision: Int = 2) -> String {
        String(format: "%.\(precision)f,%.\(precision)f", lat, lon)
    }

    /// Cleans verbose street-level reverse geocoder results down to a concise village/town name
    /// suitable for stage titles (e.g. `"Rue de la Gare (Redon)" -> "Redon"`).
    public static func condensePlaceLabel(_ rawLabel: String) -> String {
        let trimmed = rawLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "" }
        if trimmed.range(of: #"^\d+\.\d+°[NS]"#, options: .regularExpression) != nil {
            return ""
        }

        if let parenRegex = try? NSRegularExpression(pattern: #"^(.+?)\s*\(([^)]+)\)$"#),
           let match = parenRegex.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed)),
           let leadRange = Range(match.range(at: 1), in: trimmed),
           let cityRange = Range(match.range(at: 2), in: trimmed) {
            let lead = String(trimmed[leadRange]).trimmingCharacters(in: .whitespacesAndNewlines)
            let city = String(trimmed[cityRange]).trimmingCharacters(in: .whitespacesAndNewlines)
            let looksLikeStreet =
                lead.range(of: #"^(rue|avenue|boulevard|chemin|impasse|all[ée]e|route|place|d\s?\d+|n\s?\d+|c\s?\d+|\d+\s)"#, options: [.regularExpression, .caseInsensitive]) != nil ||
                lead.range(of: #"\b(road|street|lane|ave|rd|st|way|drive)\b"#, options: [.regularExpression, .caseInsensitive]) != nil
            if looksLikeStreet && !city.isEmpty {
                return city
            }
            return (lead.count > 26 && !city.isEmpty) ? city : lead
        }

        if trimmed.contains(",") {
            let parts = trimmed.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            if parts.count >= 2 {
                let firstLooksLikeStreet = parts[0].range(of: #"^\d+|^(rue|avenue|route|chemin|bd|boulevard|d\s?\d+)"#, options: [.regularExpression, .caseInsensitive]) != nil
                return firstLooksLikeStreet ? parts[1] : parts[0]
            }
        }

        return trimmed
    }

    public func resolveCutTownName(lat: Double, lon: Double, lang: CadenceLang = .en) async -> String {
        let key = "\(lang.rawValue):\(Self.coordCacheKey(lat: lat, lon: lon, precision: 2))"
        if let cached = placeNameCache[key] {
            return cached
        }

        let raw = await locationService.reverseGeocodeLocation(lat: lat, lon: lon, lang: lang)
        let shortName = Self.condensePlaceLabel(raw)
        if !shortName.isEmpty {
            placeNameCache[key] = shortName
            return shortName
        }
        return ""
    }

    /// Searches Overpass + Photon in parallel within `radiusMeters` of a cut point for real bikepacking
    /// overnight anchors: campsites, hotels/hostels/guesthouses, railway stations, and towns.
    public func findOvernightSpotsNearCut(
        lat: Double,
        lon: Double,
        radiusMeters: Double = 9000
    ) async -> [OvernightSpot] {
        let key = "\(Self.coordCacheKey(lat: lat, lon: lon, precision: 2)):\(Int(radiusMeters.rounded()))"
        if let cached = overnightCache[key], !cached.isEmpty {
            return cached
        }

        let maxRadiusKm = max(5.0, radiusMeters / 1000.0)
        async let overpassTask = queryOverpassOvernightSpots(lat: lat, lon: lon, radiusMeters: radiusMeters)
        async let photonTask = queryPhotonOvernightSpots(lat: lat, lon: lon, maxRadiusKm: maxRadiusKm)

        let (overpassSpots, photonSpots) = await (overpassTask, photonTask)
        let ranked = Self.mergeAndRankSpots(overpassSpots + photonSpots)
        if !ranked.isEmpty {
            overnightCache[key] = ranked
        }
        return ranked
    }

    public static func mergeAndRankSpots(_ spots: [OvernightSpot]) -> [OvernightSpot] {
        var seenKeys = Set<String>()
        var deduped: [OvernightSpot] = []
        for spot in spots {
            let key = "\(spot.kind.rawValue):\(spot.name.lowercased())"
            if seenKeys.insert(key).inserted {
                deduped.append(spot)
            }
        }

        func weight(for kind: OvernightSpotKind) -> Double {
            switch kind {
            case .campsite: return 0.0
            case .town: return 0.4
            case .station: return 0.5
            case .lodging: return 0.8
            }
        }

        deduped.sort {
            ($0.distanceFromCutKm + weight(for: $0.kind)) < ($1.distanceFromCutKm + weight(for: $1.kind))
        }
        return Array(deduped.prefix(24))
    }

    // MARK: - Overpass & Photon Queries

    private func queryOverpassOvernightSpots(lat: Double, lon: Double, radiusMeters: Double) async -> [OvernightSpot] {
        let rCamp = Int(radiusMeters.rounded())
        let rHotel = Int((radiusMeters * 0.75).rounded())
        let latStr = String(format: "%.5f", lat)
        let lonStr = String(format: "%.5f", lon)

        let query = """
        [out:json][timeout:6];
        (
          node["tourism"="camp_site"](around:\(rCamp),\(latStr),\(lonStr));
          way["tourism"="camp_site"](around:\(rCamp),\(latStr),\(lonStr));
          node["tourism"="hotel"]["name"](around:\(rHotel),\(latStr),\(lonStr));
          node["tourism"="hostel"]["name"](around:\(rCamp),\(latStr),\(lonStr));
          node["tourism"="guest_house"]["name"](around:\(rHotel),\(latStr),\(lonStr));
          node["railway"="station"]["name"](around:\(rCamp),\(latStr),\(lonStr));
          node["place"~"^(city|town|village)$"]["name"](around:\(rCamp),\(latStr),\(lonStr));
        );
        out center 40;
        """

        guard let response = try? await overpassService.fetchOverpassWithFailover(query: query, timeoutSeconds: 5.5) else {
            return []
        }

        var spots: [OvernightSpot] = []
        for el in response.elements ?? [] {
            guard let ptLat = el.lat ?? el.center?.lat,
                  let ptLon = el.lon ?? el.center?.lon else {
                continue
            }
            let tags = el.tags ?? [:]
            let tourism = tags["tourism"] ?? ""
            let railway = tags["railway"] ?? ""
            let place = tags["place"] ?? ""

            let kind: OvernightSpotKind
            let defaultName: String
            if tourism == "camp_site" || tourism == "caravan_site" {
                kind = .campsite
                defaultName = "Camping"
            } else if tourism == "hotel" || tourism == "hostel" || tourism == "guest_house" {
                kind = .lodging
                defaultName = "Lodging"
            } else if railway == "station" {
                kind = .station
                defaultName = "Train Station"
            } else if !place.isEmpty {
                kind = .town
                defaultName = ""
            } else {
                kind = .town
                defaultName = ""
            }

            let name = (tags["name"] ?? defaultName).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { continue }

            let distKm = JSCompat.roundTo(GpxSlicerEngine.haversineKm(lat, lon, ptLat, ptLon), decimals: 1)
            let subtitle = tags["addr:city"] ?? tags["operator"]
            spots.append(OvernightSpot(
                id: "\(el.type ?? "n")/\(el.id)",
                name: name,
                kind: kind,
                lat: ptLat,
                lon: ptLon,
                distanceFromCutKm: distKm,
                subtitle: subtitle
            ))
        }
        return spots
    }

    private func queryPhotonOvernightSpots(lat: Double, lon: Double, maxRadiusKm: Double) async -> [OvernightSpot] {
        let queries: [(q: String, kind: OvernightSpotKind)] = [
            ("camping", .campsite),
            ("hotel", .lodging),
            ("gare", .station),
        ]

        return await withTaskGroup(of: [OvernightSpot].self) { group in
            for item in queries {
                group.addTask { [session] in
                    await Self.fetchPhotonQuery(
                        query: item.q,
                        defaultKind: item.kind,
                        lat: lat,
                        lon: lon,
                        maxRadiusKm: maxRadiusKm,
                        session: session
                    )
                }
            }
            var collected: [OvernightSpot] = []
            for await batch in group {
                collected.append(contentsOf: batch)
            }
            return collected
        }
    }

    private static func fetchPhotonQuery(
        query: String,
        defaultKind: OvernightSpotKind,
        lat: Double,
        lon: Double,
        maxRadiusKm: Double,
        session: URLSession
    ) async -> [OvernightSpot] {
        var components = URLComponents(string: "https://photon.komoot.io/api/")
        components?.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "lat", value: String(format: "%.5f", lat)),
            URLQueryItem(name: "lon", value: String(format: "%.5f", lon)),
            URLQueryItem(name: "limit", value: "8"),
        ]
        guard let url = components?.url else { return [] }

        var request = URLRequest(url: url)
        request.timeoutInterval = 3.2
        request.setValue("Cadence-iOS/1.0", forHTTPHeaderField: "User-Agent")

        guard let (data, response) = try? await session.data(for: request),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              let decoded = try? JSONDecoder().decode(PhotonFeatureCollection.self, from: data) else {
            return []
        }

        var list: [OvernightSpot] = []
        for feature in decoded.features {
            guard feature.geometry.coordinates.count >= 2 else { continue }
            let ptLon = feature.geometry.coordinates[0]
            let ptLat = feature.geometry.coordinates[1]
            let distKm = JSCompat.roundTo(GpxSlicerEngine.haversineKm(lat, lon, ptLat, ptLon), decimals: 1)
            guard distKm <= maxRadiusKm else { continue }

            let props = feature.properties
            let osmKey = props.osmKey ?? ""
            let osmVal = props.osmValue ?? ""

            let resolvedKind: OvernightSpotKind
            if osmVal == "camp_site" || osmVal == "caravan_site" {
                resolvedKind = .campsite
            } else if osmVal == "station" || osmVal == "halt" || osmKey == "railway" {
                resolvedKind = .station
            } else if ["hotel", "hostel", "guest_house", "motel", "chalet"].contains(osmVal) {
                resolvedKind = .lodging
            } else if osmKey == "place" {
                resolvedKind = .town
            } else {
                resolvedKind = defaultKind
            }

            let rawName = props.name ?? props.city ?? props.locality ?? ""
            let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { continue }

            let osmIdPart = props.osmId.map { String($0) } ?? String(format: "%.4f_%.4f", ptLat, ptLon)
            let id = "photon/\(props.osmType ?? "n")/\(osmIdPart)"
            let subtitle = (props.city != nil && props.city != name) ? props.city : nil

            list.append(OvernightSpot(
                id: id,
                name: name,
                kind: resolvedKind,
                lat: ptLat,
                lon: ptLon,
                distanceFromCutKm: distKm,
                subtitle: subtitle
            ))
        }
        return list
    }
}

private struct PhotonFeatureCollection: Decodable {
    let features: [PhotonFeature]
}

private struct PhotonFeature: Decodable {
    let geometry: PhotonGeometry
    let properties: PhotonProperties
}

private struct PhotonGeometry: Decodable {
    let coordinates: [Double]
}

private struct PhotonProperties: Decodable {
    let osmType: String?
    let osmId: Int64?
    let osmKey: String?
    let osmValue: String?
    let name: String?
    let city: String?
    let locality: String?

    enum CodingKeys: String, CodingKey {
        case osmType = "osm_type"
        case osmId = "osm_id"
        case osmKey = "osm_key"
        case osmValue = "osm_value"
        case name
        case city
        case locality
    }
}
