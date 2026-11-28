import Foundation
import Testing
import CadenceCore
@testable import CadenceMap

@Suite("Map Styles & State Diffing")
struct MapStyleAndDiffTests {
    @Test("Bundled Light and OLED Dark styles load and validate as MapLibre GL Style v8")
    func bundledStylesValidate() throws {
        let provider = CadenceMapStyleProvider()

        let lightData = try provider.styleJSONData(for: .tarmacLight)
        let lightObj = try #require(JSONSerialization.jsonObject(with: lightData) as? [String: Any])
        #expect(lightObj["version"] as? Int == 8)
        let lightLayers = try #require(lightObj["layers"] as? [[String: Any]])
        let lightBg = try #require(lightLayers.first { ($0["id"] as? String) == "background" })
        let lightPaint = try #require(lightBg["paint"] as? [String: Any])
        #expect(lightPaint["background-color"] as? String == "#E5E3DD")

        let darkData = try provider.styleJSONData(for: .oledDark)
        let darkObj = try #require(JSONSerialization.jsonObject(with: darkData) as? [String: Any])
        #expect(darkObj["version"] as? Int == 8)
        let darkLayers = try #require(darkObj["layers"] as? [[String: Any]])
        let darkBg = try #require(darkLayers.first { ($0["id"] as? String) == "background" })
        let darkPaint = try #require(darkBg["paint"] as? [String: Any])
        #expect(darkPaint["background-color"] as? String == "#000000")
    }

    @Test("Custom tile source URL override rewrites openmaptiles source and materializes file")
    func customTileSourceOverride() throws {
        let customTileURL = try #require(URL(string: "https://tiles.ridecadence.cc/pmtiles/europe.json"))
        let provider = CadenceMapStyleProvider(configuration: CadenceMapStyleConfiguration(
            vectorTileSourceURL: customTileURL,
            glyphsURLTemplate: "https://tiles.ridecadence.cc/fonts/{fontstack}/{range}.pbf"
        ))

        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("CadenceMapStyleTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let resolvedURL = try provider.resolvedStyleURL(for: .oledDark, cacheDirectory: tempDir)
        let data = try Data(contentsOf: resolvedURL)
        let root = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let sources = try #require(root["sources"] as? [String: Any])
        let primary = try #require(sources["openmaptiles"] as? [String: Any])
        #expect(primary["url"] as? String == customTileURL.absoluteString)
        #expect(root["glyphs"] as? String == "https://tiles.ridecadence.cc/fonts/{fontstack}/{range}.pbf")
    }

    @Test("MapStateDiffer isolates elevation scrub updates with zero polyline thrashing")
    func stateDifferIsolatesScrub() {
        let coords = [LatLon(48.8566, 2.3522), LatLon(48.8700, 2.3800)]
        let baseState = MapRenderState(
            theme: .tarmacLight,
            routeCoordinates: coords,
            scrubHighlight: MapScrubHighlight(coordinate: coords[0], distanceKm: 0.0),
            cameraFitToken: 1
        )
        var scrubbedState = baseState
        scrubbedState.scrubHighlight = MapScrubHighlight(coordinate: coords[1], distanceKm: 2.5)

        let diff = MapStateDiffer.diff(from: baseState, to: scrubbedState)
        #expect(diff.hasAnyChange == true)
        #expect(diff.scrubChanged == true)
        #expect(diff.styleChanged == false)
        #expect(diff.routeChanged == false)
        #expect(diff.surfaceChanged == false)
        #expect(diff.poisChanged == false)
        #expect(diff.markersChanged == false)
        #expect(diff.cameraFitChanged == false)

        let noOpDiff = MapStateDiffer.diff(from: scrubbedState, to: scrubbedState)
        #expect(noOpDiff.hasAnyChange == false)
    }

    @Test("buildStageMarkers generates start, finish, waypoints, and multi-day stage boundaries")
    func stageMarkersFromTrip() {
        let day1 = TripStage(
            id: "day-1",
            dayNumber: 1,
            departureDate: "2026-06-10",
            departureTime: "07:30",
            route: RouteParams(distanceKm: 110, coordinates: [LatLon(48.85, 2.35), LatLon(49.10, 2.60)]),
            office: OfficeConstraints(),
            weather: WeatherCondition()
        )
        let day2 = TripStage(
            id: "day-2",
            dayNumber: 2,
            departureDate: "2026-06-11",
            departureTime: "08:00",
            route: RouteParams(distanceKm: 95, coordinates: [LatLon(49.10, 2.60), LatLon(49.40, 2.90)]),
            office: OfficeConstraints(),
            weather: WeatherCondition()
        )
        let trip = TripProfile(
            id: "tour-1",
            name: "Paris to Coast",
            tag: "bikepacking",
            route: RouteParams(
                distanceKm: 205,
                coordinates: [LatLon(48.85, 2.35), LatLon(49.10, 2.60), LatLon(49.40, 2.90)],
                waypoints: [RouteWaypoint(id: "w1", name: "Chantilly", coordinates: LatLon(49.19, 2.47))]
            ),
            stages: [day1, day2]
        )

        let markers = MapRenderState.buildStageMarkers(from: trip)
        #expect(markers.contains { $0.kind == .start && $0.label == "START" })
        #expect(markers.contains { $0.kind == .finish && $0.label == "FINISH" })
        #expect(markers.contains { $0.kind == .waypoint && $0.label == "1" })
        #expect(markers.contains { $0.kind == .stageBoundary && $0.label == "D1" })
    }
}
