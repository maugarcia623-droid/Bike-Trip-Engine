import Foundation
import Testing
import CadenceCore
@testable import CadenceMap

@Suite("Multi-Stage Map & Cut Markers")
struct MultiStageMapTests {
    @Test("coloredPolylinesFeatureCollection encodes stage colors and widths")
    func coloredPolylinesGeoJSON() throws {
        let lines = [
            MapColoredPolyline(
                id: "stage-1",
                coordinates: [LatLon(lat: 48.0, lon: 2.0), LatLon(lat: 48.1, lon: 2.1)],
                colorHex: "#10B981",
                lineWidth: 5.0
            ),
            MapColoredPolyline(
                id: "stage-2",
                coordinates: [LatLon(lat: 48.1, lon: 2.1), LatLon(lat: 48.2, lon: 2.2)],
                colorHex: "#3B82F6",
                lineWidth: 4.6
            ),
        ]
        let data = try MapGeoJSONBuilder.coloredPolylinesFeatureCollection(polylines: lines)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let features = json?["features"] as? [[String: Any]]
        #expect(features?.count == 2)
        let props0 = features?[0]["properties"] as? [String: Any]
        #expect(props0?["colorHex"] as? String == "#10B981")
        #expect(props0?["lineWidth"] as? Double == 5.0)
    }

    @Test("cutMarker and overnightSpot markers encode highlight radius and custom fills")
    func cutAndOvernightMarkersGeoJSON() throws {
        let markers = [
            MapStageMarker(
                id: "cut-0",
                kind: .cutMarker,
                label: "N1",
                dayNumber: 1,
                coordinate: LatLon(lat: 48.1, lon: 2.1),
                customFillHex: "#10B981",
                isHighlighted: true
            ),
            MapStageMarker(
                id: "spot-1",
                kind: .overnightSpot,
                label: "Camping",
                coordinate: LatLon(lat: 48.12, lon: 2.11),
                customFillHex: "#059669",
                isHighlighted: false
            ),
        ]
        let data = try MapGeoJSONBuilder.stageMarkersFeatureCollection(markers: markers, theme: .tarmacLight)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let features = json?["features"] as? [[String: Any]]
        #expect(features?.count == 2)
        let cutProps = features?[0]["properties"] as? [String: Any]
        #expect(cutProps?["label"] as? String == "N1")
        #expect(cutProps?["radius"] as? Double == 13.0)
        #expect(cutProps?["strokeHex"] as? String == "#F2F455")
        let spotProps = features?[1]["properties"] as? [String: Any]
        #expect(spotProps?["radius"] as? Double == 6.5)
    }

    @Test("MapStateDiffer detects stagePolylinesChanged independently")
    func diffDetectsStagePolylines() {
        let a = MapRenderState(
            theme: .tarmacLight,
            stagePolylines: [MapColoredPolyline(id: "s1", coordinates: [LatLon(lat: 48, lon: 2), LatLon(lat: 48.1, lon: 2.1)], colorHex: "#10B981")]
        )
        let b = MapRenderState(
            theme: .tarmacLight,
            stagePolylines: [MapColoredPolyline(id: "s1", coordinates: [LatLon(lat: 48, lon: 2), LatLon(lat: 48.2, lon: 2.2)], colorHex: "#10B981")]
        )
        let diff = MapStateDiffer.diff(from: a, to: b)
        #expect(diff.stagePolylinesChanged == true)
        #expect(diff.routeChanged == false)
    }
}
