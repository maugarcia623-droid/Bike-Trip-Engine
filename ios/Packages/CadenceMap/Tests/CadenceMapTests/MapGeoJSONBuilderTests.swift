import Foundation
import Testing
import CadenceCore
@testable import CadenceMap

@Suite("Map GeoJSON Builders")
struct MapGeoJSONBuilderTests {
    @Test("Route polyline GeoJSON encodes RFC 7946 [lon, lat] coordinates")
    func routeGeoJSONOrder() throws {
        let data = try MapGeoJSONBuilder.routeFeatureCollection(coordinates: [
            LatLon(lat: 48.8566, lon: 2.3522),
            LatLon(lat: 48.8606, lon: 2.3376),
        ])
        let obj = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(obj["type"] as? String == "FeatureCollection")
        let features = try #require(obj["features"] as? [[String: Any]])
        #expect(features.count == 1)
        let geom = try #require(features[0]["geometry"] as? [String: Any])
        #expect(geom["type"] as? String == "LineString")
        let coords = try #require(geom["coordinates"] as? [[Double]])
        #expect(coords[0] == [2.3522, 48.8566])
        #expect(coords[1] == [2.3376, 48.8606])
    }

    @Test("Elevation scrub interpolation locates midpoint coordinate, elevation, and sub-segment")
    func scrubInterpolation() throws {
        let route = [
            LatLon(lat: 48.00, lon: 2.00),
            LatLon(lat: 48.05, lon: 2.00),
            LatLon(lat: 48.10, lon: 2.00),
        ]
        let profile = [
            ElevationProfilePoint(distKm: 0.0, eleM: 120, gradePct: 0.5),
            ElevationProfilePoint(distKm: 5.56, eleM: 260, gradePct: 4.2),
            ElevationProfilePoint(distKm: 11.12, eleM: 180, gradePct: -2.0),
        ]

        let scrub = try #require(MapGeoJSONBuilder.interpolateScrubHighlight(
            routeCoordinates: route,
            elevationProfile: profile,
            atDistanceKm: 5.56,
            windowKm: 2.0
        ))
        #expect(abs(scrub.coordinate.lat - 48.05) < 0.002)
        #expect(scrub.elevationMeters == 260)
        #expect(scrub.gradePct == 4.2)
        #expect(scrub.subSegmentCoordinates.count >= 2)

        let geoData = try MapGeoJSONBuilder.scrubHighlightFeatureCollection(scrub: scrub, theme: .oledDark)
        let geoObj = try #require(JSONSerialization.jsonObject(with: geoData) as? [String: Any])
        let features = try #require(geoObj["features"] as? [[String: Any]])
        #expect(features.count == 2)
    }

    @Test("Resupply POIs are prioritized and colored by ETA open/closing/closed status")
    func resupplyPinPriorityAndColors() throws {
        let closedBakery = MapResupplyPin(
            amenity: StageAmenity(
                id: "bakery-closed",
                category: .food,
                subType: "bakery",
                name: "Boulangerie Fermée",
                lat: 48.85,
                lon: 2.35,
                routeKm: 12.0,
                detourMeters: 40
            ),
            etaHHMM: "19:45",
            openStatus: .closed
        )
        let openBakery = MapResupplyPin(
            amenity: StageAmenity(
                id: "bakery-open",
                category: .food,
                subType: "bakery",
                name: "Boulangerie Ouverte",
                lat: 48.86,
                lon: 2.36,
                routeKm: 18.0,
                detourMeters: 25
            ),
            etaHHMM: "09:15",
            openStatus: .open
        )
        let pinnedWater = MapResupplyPin(
            amenity: StageAmenity(
                id: "water-pinned",
                category: .water,
                subType: "drinking_water",
                name: "Fontaine Mairie",
                lat: 48.87,
                lon: 2.37,
                routeKm: 25.0,
                detourMeters: 10
            ),
            etaHHMM: "10:00",
            openStatus: .unknown,
            isPinned: true
        )

        let data = try MapGeoJSONBuilder.resupplyPinsFeatureCollection(
            pins: [pinnedWater, closedBakery, openBakery],
            theme: .tarmacLight
        )
        let obj = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let features = try #require(obj["features"] as? [[String: Any]])
        #expect(features.count == 3)

        // Ascending priority order so highest priority (pinned water) renders last / on top
        let ids = features.compactMap { ($0["properties"] as? [String: Any])?["id"] as? String }
        #expect(ids == ["bakery-closed", "bakery-open", "water-pinned"])

        let closedProps = try #require(features[0]["properties"] as? [String: Any])
        let openProps = try #require(features[1]["properties"] as? [String: Any])
        let pinnedProps = try #require(features[2]["properties"] as? [String: Any])
        #expect(closedProps["colorHex"] as? String == "#E11D48")
        #expect(openProps["colorHex"] as? String == "#10B981")
        #expect(pinnedProps["colorHex"] as? String == "#F2F455")
        #expect(openProps["etaHHMM"] as? String == "09:15")
    }
}
