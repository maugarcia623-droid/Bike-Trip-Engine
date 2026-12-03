import Foundation
import CadenceCore

/// Pure RFC 7946 GeoJSON builders for MapLibre `MLNShapeSource` layers.
/// Note: GeoJSON coordinates are always `[longitude, latitude]`.
public enum MapGeoJSONBuilder {
    // MARK: - GeoJSON Serialization Primitives

    private static func encodeFeatureCollection(_ features: [[String: Any]]) throws -> Data {
        let collection: [String: Any] = [
            "type": "FeatureCollection",
            "features": features,
        ]
        return try JSONSerialization.data(withJSONObject: collection, options: [.sortedKeys])
    }

    private static func geoJSONCoords(_ coords: [LatLon]) -> [[Double]] {
        coords.map { [$0.lon, $0.lat] }
    }

    // MARK: - Route Base Polyline

    public static func routeFeatureCollection(coordinates: [LatLon]) throws -> Data {
        guard coordinates.count >= 2 else {
            return try encodeFeatureCollection([])
        }
        let feature: [String: Any] = [
            "type": "Feature",
            "properties": [
                "kind": "route-base",
            ],
            "geometry": [
                "type": "LineString",
                "coordinates": geoJSONCoords(coordinates),
            ],
        ]
        return try encodeFeatureCollection([feature])
    }

    // MARK: - Colored Multi-Stage Polylines

    public static func coloredPolylinesFeatureCollection(polylines: [MapColoredPolyline]) throws -> Data {
        let features: [[String: Any]] = polylines.compactMap { line in
            guard line.coordinates.count >= 2 else { return nil }
            return [
                "type": "Feature",
                "properties": [
                    "id": line.id,
                    "colorHex": line.colorHex,
                    "lineWidth": line.lineWidth,
                    "opacity": line.opacity,
                ],
                "geometry": [
                    "type": "LineString",
                    "coordinates": geoJSONCoords(line.coordinates),
                ],
            ]
        }
        return try encodeFeatureCollection(features)
    }

    // MARK: - Color-Coded OSM Surface Segments

    public static func surfaceSegmentsFeatureCollection(
        segments: [SurfaceSegment],
        theme: CadenceMapTheme
    ) throws -> Data {
        let features: [[String: Any]] = segments.compactMap { segment in
            guard segment.coordinates.count >= 2 else { return nil }
            let colorHex = CadenceMapPalette.surfaceHex(for: segment.type, theme: theme)
            let lineWidth: Double = segment.type == .paved ? 3.8 : 4.4
            return [
                "type": "Feature",
                "properties": [
                    "id": segment.id,
                    "surfaceType": segment.type.rawValue,
                    "colorHex": colorHex,
                    "lineWidth": lineWidth,
                    "startKm": segment.startKm,
                    "endKm": segment.endKm,
                    "distanceKm": segment.distanceKm,
                    "technicality": segment.technicality.rawValue,
                ],
                "geometry": [
                    "type": "LineString",
                    "coordinates": geoJSONCoords(segment.coordinates),
                ],
            ]
        }
        return try encodeFeatureCollection(features)
    }

    // MARK: - 60fps Elevation-Scrub Highlight & Cursor

    public static func scrubHighlightFeatureCollection(
        scrub: MapScrubHighlight?,
        theme: CadenceMapTheme
    ) throws -> Data {
        guard let scrub else {
            return try encodeFeatureCollection([])
        }
        let colors = CadenceMapPalette.routeColors(for: theme)
        var features: [[String: Any]] = []

        if scrub.subSegmentCoordinates.count >= 2 {
            features.append([
                "type": "Feature",
                "properties": [
                    "kind": "scrub-segment",
                    "colorHex": colors.scrubSegmentHex,
                ],
                "geometry": [
                    "type": "LineString",
                    "coordinates": geoJSONCoords(scrub.subSegmentCoordinates),
                ],
            ])
        }

        var pointProps: [String: Any] = [
            "kind": "scrub-cursor",
            "distanceKm": scrub.distanceKm,
            "colorHex": colors.scrubSegmentHex,
            "haloHex": colors.scrubHaloHex,
        ]
        if let ele = scrub.elevationMeters {
            pointProps["elevationMeters"] = ele
        }
        if let grade = scrub.gradePct {
            pointProps["gradePct"] = grade
        }

        features.append([
            "type": "Feature",
            "properties": pointProps,
            "geometry": [
                "type": "Point",
                "coordinates": [scrub.coordinate.lon, scrub.coordinate.lat],
            ],
        ])

        return try encodeFeatureCollection(features)
    }

    /// Interpolates the exact map coordinate and surrounding highlight window for an elevation-chart scrub distance.
    public static func interpolateScrubHighlight(
        routeCoordinates: [LatLon],
        elevationProfile: [ElevationProfilePoint]? = nil,
        atDistanceKm targetKm: Double,
        windowKm: Double = 1.2
    ) -> MapScrubHighlight? {
        guard routeCoordinates.count >= 2 else { return nil }

        // Build cumulative haversine distances along routeCoordinates
        var cumKm: [Double] = [0.0]
        cumKm.reserveCapacity(routeCoordinates.count)
        for idx in 1..<routeCoordinates.count {
            let step = haversineKm(routeCoordinates[idx - 1], routeCoordinates[idx])
            cumKm.append(cumKm[idx - 1] + step)
        }
        let totalKm = cumKm.last ?? 0.0
        guard totalKm > 0 else {
            return MapScrubHighlight(coordinate: routeCoordinates[0], distanceKm: 0)
        }

        let clampedKm = max(0.0, min(totalKm, targetKm))

        // Locate segment containing clampedKm
        var segIdx = 0
        for idx in 1..<cumKm.count {
            if cumKm[idx] >= clampedKm {
                segIdx = idx - 1
                break
            }
            segIdx = idx - 1
        }

        let d0 = cumKm[segIdx]
        let d1 = cumKm[min(segIdx + 1, cumKm.count - 1)]
        let frac = (d1 > d0) ? (clampedKm - d0) / (d1 - d0) : 0.0
        let a = routeCoordinates[segIdx]
        let b = routeCoordinates[min(segIdx + 1, routeCoordinates.count - 1)]
        let interpolated = LatLon(
            lat: a.lat + (b.lat - a.lat) * frac,
            lon: a.lon + (b.lon - a.lon) * frac
        )

        // Extract highlight sub-segment within ±(windowKm / 2)
        let halfWindow = max(0.1, windowKm / 2.0)
        let winStart = max(0.0, clampedKm - halfWindow)
        let winEnd = min(totalKm, clampedKm + halfWindow)
        var subCoords: [LatLon] = []
        for idx in 0..<routeCoordinates.count {
            if cumKm[idx] >= winStart && cumKm[idx] <= winEnd {
                subCoords.append(routeCoordinates[idx])
            }
        }
        if subCoords.count < 2 {
            subCoords = [a, b]
        }

        // Match nearest elevation profile point if provided
        var eleM: Double?
        var gradePct: Double?
        if let profile = elevationProfile, !profile.isEmpty {
            if let nearest = profile.min(by: { abs($0.distKm - clampedKm) < abs($1.distKm - clampedKm) }) {
                eleM = nearest.eleM
                gradePct = nearest.gradePct
            }
        }

        return MapScrubHighlight(
            coordinate: interpolated,
            distanceKm: clampedKm,
            elevationMeters: eleM,
            gradePct: gradePct,
            subSegmentCoordinates: subCoords
        )
    }

    // MARK: - Prioritized ETA-Aware Resupply POIs

    public static func resupplyPinsFeatureCollection(
        pins: [MapResupplyPin],
        theme: CadenceMapTheme
    ) throws -> Data {
        // Sort ascending by priority so higher-priority pins render on top in MapLibre
        let sorted = pins.sorted { lhs, rhs in
            let pL = CadenceMapPalette.poiPriority(
                category: lhs.amenity.category,
                openStatus: lhs.openStatus,
                isPinned: lhs.isPinned
            )
            let pR = CadenceMapPalette.poiPriority(
                category: rhs.amenity.category,
                openStatus: rhs.openStatus,
                isPinned: rhs.isPinned
            )
            if pL != pR { return pL < pR }
            return lhs.amenity.routeKm < rhs.amenity.routeKm
        }

        let features: [[String: Any]] = sorted.map { pin in
            let colorHex = CadenceMapPalette.poiColorHex(
                category: pin.amenity.category,
                openStatus: pin.openStatus,
                isPinned: pin.isPinned,
                theme: theme
            )
            let priority = CadenceMapPalette.poiPriority(
                category: pin.amenity.category,
                openStatus: pin.openStatus,
                isPinned: pin.isPinned
            )
            var props: [String: Any] = [
                "id": pin.amenity.id,
                "name": pin.amenity.name,
                "category": pin.amenity.category.rawValue,
                "subType": pin.amenity.subType,
                "openStatus": pin.openStatus.rawValue,
                "colorHex": colorHex,
                "isPinned": pin.isPinned,
                "isSelected": pin.isSelected,
                "priority": priority,
                "routeKm": pin.amenity.routeKm,
                "detourMeters": pin.amenity.detourMeters,
            ]
            if let eta = pin.etaHHMM {
                props["etaHHMM"] = eta
            }
            return [
                "type": "Feature",
                "properties": props,
                "geometry": [
                    "type": "Point",
                    "coordinates": [pin.amenity.lon, pin.amenity.lat],
                ],
            ]
        }

        return try encodeFeatureCollection(features)
    }

    // MARK: - Stage Boundaries & Start/Finish Pennants

    public static func stageMarkersFeatureCollection(
        markers: [MapStageMarker],
        theme: CadenceMapTheme
    ) throws -> Data {
        let colors = CadenceMapPalette.routeColors(for: theme)
        let features: [[String: Any]] = markers.map { marker in
            let fillHex: String
            let textHex: String
            let strokeHex: String
            let radius: Double
            let label: String
            switch marker.kind {
            case .start:
                fillHex = "#10B981"
                textHex = "#FFFFFF"
                strokeHex = theme == .oledDark ? "#161618" : "#FFFFFF"
                radius = 7.5
                label = ""
            case .finish:
                fillHex = "#EF4444"
                textHex = "#FFFFFF"
                strokeHex = theme == .oledDark ? "#161618" : "#FFFFFF"
                radius = 7.5
                label = ""
            case .waypoint:
                fillHex = colors.voltAccentHex
                textHex = colors.inkHex
                strokeHex = colors.inkHex
                radius = 9.0
                label = marker.label
            case .stageBoundary:
                fillHex = marker.customFillHex ?? (theme == .oledDark ? "#161618" : "#111111")
                textHex = "#F2F455"
                strokeHex = "#F2F455"
                radius = marker.isHighlighted ? 12.0 : 10.0
                label = marker.label
            case .cutMarker:
                fillHex = marker.customFillHex ?? "#111111"
                textHex = "#FFFFFF"
                strokeHex = marker.isHighlighted ? "#F2F455" : "#FFFFFF"
                radius = marker.isHighlighted ? 13.0 : 10.5
                label = marker.label
            case .overnightSpot:
                fillHex = marker.customFillHex ?? "#10B981"
                textHex = "#FFFFFF"
                strokeHex = theme == .oledDark ? "#161618" : "#FFFFFF"
                radius = marker.isHighlighted ? 8.5 : 6.5
                label = ""
            }

            var props: [String: Any] = [
                "id": marker.id,
                "kind": marker.kind.rawValue,
                "label": label,
                "fillHex": fillHex,
                "textHex": textHex,
                "strokeHex": strokeHex,
                "radius": radius,
            ]
            if let day = marker.dayNumber {
                props["dayNumber"] = day
            }
            return [
                "type": "Feature",
                "properties": props,
                "geometry": [
                    "type": "Point",
                    "coordinates": [marker.coordinate.lon, marker.coordinate.lat],
                ],
            ]
        }

        return try encodeFeatureCollection(features)
    }

    // MARK: - Haversine Helper

    public static func haversineKm(_ a: LatLon, _ b: LatLon) -> Double {
        let earthRadiusKm = 6371.0
        let dLat = (b.lat - a.lat) * .pi / 180.0
        let dLon = (b.lon - a.lon) * .pi / 180.0
        let lat1 = a.lat * .pi / 180.0
        let lat2 = b.lat * .pi / 180.0
        let sinLat = sin(dLat / 2.0)
        let sinLon = sin(dLon / 2.0)
        let h = sinLat * sinLat + cos(lat1) * cos(lat2) * sinLon * sinLon
        return 2.0 * earthRadiusKm * asin(min(1.0, sqrt(max(0.0, h))))
    }
}
