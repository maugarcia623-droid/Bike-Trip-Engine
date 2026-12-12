#if os(iOS) && canImport(MapLibre)
import SwiftUI
import UIKit
import CoreLocation
@preconcurrency import MapLibre
import CadenceCore

/// 60fps Metal-rendered MapLibre Native cycling map with Coordinator diffing,
/// color-coded OSM surface overlays, elevation-scrub highlight, ETA-aware resupply POIs,
/// and start/finish/stage boundary badges.
public struct CadenceMapView: UIViewRepresentable {
    public let state: MapRenderState
    public let styleProvider: CadenceMapStyleProvider
    public let edgePadding: UIEdgeInsets
    public let showsMapChrome: Bool
    public let isInteractive: Bool
    public let onSelectAmenity: ((String?) -> Void)?
    public let onSelectMarker: ((String) -> Void)?
    public let onTapCoordinate: ((LatLon) -> Void)?

    public init(
        state: MapRenderState,
        styleProvider: CadenceMapStyleProvider = CadenceMapStyleProvider(),
        edgePadding: UIEdgeInsets = UIEdgeInsets(top: 44, left: 32, bottom: 44, right: 32),
        showsMapChrome: Bool = true,
        isInteractive: Bool = true,
        onSelectAmenity: ((String?) -> Void)? = nil,
        onSelectMarker: ((String) -> Void)? = nil,
        onTapCoordinate: ((LatLon) -> Void)? = nil
    ) {
        self.state = state
        self.styleProvider = styleProvider
        self.edgePadding = edgePadding
        self.showsMapChrome = showsMapChrome
        self.isInteractive = isInteractive
        self.onSelectAmenity = onSelectAmenity
        self.onSelectMarker = onSelectMarker
        self.onTapCoordinate = onTapCoordinate
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(
            styleProvider: styleProvider,
            edgePadding: edgePadding,
            onSelectAmenity: onSelectAmenity,
            onSelectMarker: onSelectMarker,
            onTapCoordinate: onTapCoordinate
        )
    }

    public func makeUIView(context: Context) -> MLNMapView {
        let styleURL = try? styleProvider.resolvedStyleURL(for: state.theme)
        let mapView = MLNMapView(frame: .zero, styleURL: styleURL)
        mapView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        mapView.delegate = context.coordinator
        mapView.backgroundColor = state.theme == .oledDark
            ? .black
            : UIColor(red: 229 / 255, green: 227 / 255, blue: 221 / 255, alpha: 1)
        mapView.logoView.isHidden = !showsMapChrome
        mapView.logoView.alpha = 0.25
        mapView.attributionButton.isHidden = !showsMapChrome
        mapView.attributionButton.alpha = 0.32
        mapView.attributionButton.tintColor = .secondaryLabel
        mapView.compassView.compassVisibility = .adaptive
        mapView.showsUserLocation = false
        mapView.allowsScrolling = isInteractive
        mapView.allowsZooming = isInteractive
        mapView.allowsRotating = isInteractive
        mapView.allowsTilting = false

        let tapGesture = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleMapTap(_:))
        )
        for existing in mapView.gestureRecognizers ?? [] where existing is UITapGestureRecognizer {
            tapGesture.require(toFail: existing)
        }
        mapView.addGestureRecognizer(tapGesture)

        context.coordinator.requestedTheme = state.theme
        context.coordinator.pendingState = state
        return mapView
    }

    public func updateUIView(_ mapView: MLNMapView, context: Context) {
        mapView.allowsScrolling = isInteractive
        mapView.allowsZooming = isInteractive
        mapView.allowsRotating = isInteractive
        context.coordinator.onSelectAmenity = onSelectAmenity
        context.coordinator.onSelectMarker = onSelectMarker
        context.coordinator.onTapCoordinate = onTapCoordinate
        context.coordinator.edgePadding = edgePadding
        context.coordinator.apply(state: state, to: mapView)
    }

    // MARK: - Layer & Source Identifiers

    private enum IDs {
        static let routeSource = "cadence-route-source"
        static let routeCasingLayer = "cadence-route-casing-layer"
        static let routeBaseLayer = "cadence-route-base-layer"

        static let stagePolylinesSource = "cadence-stage-polylines-source"
        static let stagePolylinesLayer = "cadence-stage-polylines-layer"

        static let surfaceSource = "cadence-surface-source"
        static let surfacePavedLayer = "cadence-surface-paved-layer"
        static let surfaceGravelLayer = "cadence-surface-gravel-layer"
        static let surfaceSingletrackLayer = "cadence-surface-singletrack-layer"

        static let scrubSource = "cadence-scrub-source"
        static let scrubLineLayer = "cadence-scrub-line-layer"
        static let scrubHaloLayer = "cadence-scrub-halo-layer"
        static let scrubDotLayer = "cadence-scrub-dot-layer"

        static let poiSource = "cadence-poi-source"
        static let poiCircleLayer = "cadence-poi-circle-layer"
        static let poiLabelLayer = "cadence-poi-label-layer"

        static let markerSource = "cadence-stage-marker-source"
        static let markerCircleLayer = "cadence-stage-marker-circle-layer"
        static let markerLabelLayer = "cadence-stage-marker-label-layer"
    }

    // MARK: - Coordinator (Diffing + Tap Hit-Testing)

    @MainActor
    public final class Coordinator: NSObject, @preconcurrency MLNMapViewDelegate {
        private let styleProvider: CadenceMapStyleProvider
        var edgePadding: UIEdgeInsets
        var onSelectAmenity: ((String?) -> Void)?
        var onSelectMarker: ((String) -> Void)?
        var onTapCoordinate: ((LatLon) -> Void)?

        var pendingState: MapRenderState?
        var requestedTheme: CadenceMapTheme?
        private var renderedState: MapRenderState?
        private var styleLoaded = false
        private var needsCameraFitAfterLayout = false

        init(
            styleProvider: CadenceMapStyleProvider,
            edgePadding: UIEdgeInsets,
            onSelectAmenity: ((String?) -> Void)?,
            onSelectMarker: ((String) -> Void)?,
            onTapCoordinate: ((LatLon) -> Void)?
        ) {
            self.styleProvider = styleProvider
            self.edgePadding = edgePadding
            self.onSelectAmenity = onSelectAmenity
            self.onSelectMarker = onSelectMarker
            self.onTapCoordinate = onTapCoordinate
        }

        private func fitCameraSafely(bounds: MapCoordinateBounds, on mapView: MLNMapView, animated: Bool, attempt: Int = 0) {
            let size = mapView.bounds.size
            guard size.width >= 40, size.height >= 40 else {
                guard attempt < 8 else { return }
                needsCameraFitAfterLayout = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self, weak mapView] in
                    guard let self, let mapView, self.needsCameraFitAfterLayout else { return }
                    self.fitCameraSafely(bounds: bounds, on: mapView, animated: false, attempt: attempt + 1)
                }
                return
            }
            needsCameraFitAfterLayout = false

            // Ensure combined edge insets never collapse the drawable rect to <= 60pt
            let maxVInset = max(8, (size.height - 80) * 0.85)
            let totalV = edgePadding.top + edgePadding.bottom
            let vScale = totalV > maxVInset && totalV > 0 ? (maxVInset / totalV) : 1.0
            let maxHInset = max(8, (size.width - 80) * 0.85)
            let totalH = edgePadding.left + edgePadding.right
            let hScale = totalH > maxHInset && totalH > 0 ? (maxHInset / totalH) : 1.0

            let safePadding = UIEdgeInsets(
                top: edgePadding.top * vScale,
                left: edgePadding.left * hScale,
                bottom: edgePadding.bottom * vScale,
                right: edgePadding.right * hScale
            )

            let mlnBounds = MLNCoordinateBounds(
                sw: CLLocationCoordinate2D(latitude: bounds.southWest.lat, longitude: bounds.southWest.lon),
                ne: CLLocationCoordinate2D(latitude: bounds.northEast.lat, longitude: bounds.northEast.lon)
            )
            mapView.setVisibleCoordinateBounds(
                mlnBounds,
                edgePadding: safePadding,
                animated: animated,
                completionHandler: nil
            )
        }

        func apply(state: MapRenderState, to mapView: MLNMapView) {
            let diff = MapStateDiffer.diff(from: renderedState, to: state)
            let themeMismatch = requestedTheme != state.theme
            guard diff.hasAnyChange || themeMismatch else { return }

            pendingState = state

            if themeMismatch || (diff.styleChanged && renderedState != nil) {
                requestedTheme = state.theme
                styleLoaded = false
                mapView.backgroundColor = state.theme == .oledDark
                    ? .black
                    : UIColor(red: 229 / 255, green: 227 / 255, blue: 221 / 255, alpha: 1)
                if let url = try? styleProvider.resolvedStyleURL(for: state.theme) {
                    mapView.styleURL = url
                }
                return
            }

            guard styleLoaded, let style = mapView.style else {
                return
            }

            applyDiff(diff, state: state, to: style, mapView: mapView)
            renderedState = state
        }

        public func mapView(_ mapView: MLNMapView, didFinishLoading style: MLNStyle) {
            styleLoaded = true
            guard let state = pendingState else { return }
            installLayersIfNeeded(on: style, theme: state.theme)
            let fullDiff = MapStateDiffer.diff(from: nil, to: state)
            applyDiff(fullDiff, state: state, to: style, mapView: mapView)
            renderedState = state
        }

        @objc func handleMapTap(_ gesture: UITapGestureRecognizer) {
            guard let mapView = gesture.view as? MLNMapView else { return }
            let point = gesture.location(in: mapView)
            if let onSelectMarker {
                let markerFeatures = mapView.visibleFeatures(
                    at: point,
                    styleLayerIdentifiers: [IDs.markerCircleLayer, IDs.markerLabelLayer]
                )
                if let first = markerFeatures.first, let id = first.attribute(forKey: "id") as? String {
                    onSelectMarker(id)
                    return
                }
            }
            let features = mapView.visibleFeatures(
                at: point,
                styleLayerIdentifiers: [IDs.poiCircleLayer, IDs.poiLabelLayer]
            )
            if let first = features.first, let id = first.attribute(forKey: "id") as? String {
                onSelectAmenity?(id)
            } else {
                onSelectAmenity?(nil)
                if let onTapCoordinate {
                    let coord = mapView.convert(point, toCoordinateFrom: mapView)
                    onTapCoordinate(LatLon(lat: coord.latitude, lon: coord.longitude))
                }
            }
        }

        // MARK: - Source & Layer Setup

        private func installLayersIfNeeded(on style: MLNStyle, theme: CadenceMapTheme) {
            let colors = CadenceMapPalette.routeColors(for: theme)

            // 1. Base route casing + fallback polyline
            if style.source(withIdentifier: IDs.routeSource) == nil {
                let source = MLNShapeSource(identifier: IDs.routeSource, shape: nil, options: nil)
                style.addSource(source)

                let casing = MLNLineStyleLayer(identifier: IDs.routeCasingLayer, source: source)
                casing.lineColor = NSExpression(forConstantValue: UIColor(hex: colors.casingHex))
                casing.lineWidth = NSExpression(forConstantValue: theme == .oledDark ? 7.5 : 6.0)
                casing.lineOpacity = NSExpression(forConstantValue: theme == .oledDark ? 0.65 : 0.85)
                casing.lineCap = NSExpression(forConstantValue: "round")
                casing.lineJoin = NSExpression(forConstantValue: "round")
                style.addLayer(casing)

                let baseLine = MLNLineStyleLayer(identifier: IDs.routeBaseLayer, source: source)
                baseLine.lineColor = NSExpression(forConstantValue: UIColor(hex: colors.baseLineHex))
                baseLine.lineWidth = NSExpression(forConstantValue: 3.6)
                baseLine.lineCap = NSExpression(forConstantValue: "round")
                baseLine.lineJoin = NSExpression(forConstantValue: "round")
                style.addLayer(baseLine)
            }

            // 1b. Multi-stage colored polylines (Stage Slicer / Tour Overview)
            if style.source(withIdentifier: IDs.stagePolylinesSource) == nil {
                let source = MLNShapeSource(identifier: IDs.stagePolylinesSource, shape: nil, options: nil)
                style.addSource(source)

                let stageLines = MLNLineStyleLayer(identifier: IDs.stagePolylinesLayer, source: source)
                stageLines.lineColor = NSExpression(forKeyPath: "colorHex")
                stageLines.lineWidth = NSExpression(forKeyPath: "lineWidth")
                stageLines.lineOpacity = NSExpression(forKeyPath: "opacity")
                stageLines.lineCap = NSExpression(forConstantValue: "round")
                stageLines.lineJoin = NSExpression(forConstantValue: "round")
                style.addLayer(stageLines)
            }

            // 2. Color-coded OSM surface segments
            if style.source(withIdentifier: IDs.surfaceSource) == nil {
                let source = MLNShapeSource(identifier: IDs.surfaceSource, shape: nil, options: nil)
                style.addSource(source)

                let paved = MLNLineStyleLayer(identifier: IDs.surfacePavedLayer, source: source)
                paved.predicate = NSPredicate(format: "surfaceType == %@", "paved")
                paved.lineColor = NSExpression(forConstantValue: UIColor(hex: colors.pavedHex))
                paved.lineWidth = NSExpression(forConstantValue: 3.8)
                paved.lineCap = NSExpression(forConstantValue: "round")
                paved.lineJoin = NSExpression(forConstantValue: "round")
                style.addLayer(paved)

                let gravel = MLNLineStyleLayer(identifier: IDs.surfaceGravelLayer, source: source)
                gravel.predicate = NSPredicate(format: "surfaceType == %@", "gravel")
                gravel.lineColor = NSExpression(forConstantValue: UIColor(hex: colors.gravelHex))
                gravel.lineWidth = NSExpression(forConstantValue: 4.4)
                gravel.lineDashPattern = NSExpression(forConstantValue: [2.2, 1.4])
                gravel.lineCap = NSExpression(forConstantValue: "round")
                gravel.lineJoin = NSExpression(forConstantValue: "round")
                style.addLayer(gravel)

                let singletrack = MLNLineStyleLayer(identifier: IDs.surfaceSingletrackLayer, source: source)
                singletrack.predicate = NSPredicate(format: "surfaceType == %@", "singletrack")
                singletrack.lineColor = NSExpression(forConstantValue: UIColor(hex: colors.singletrackHex))
                singletrack.lineWidth = NSExpression(forConstantValue: 4.4)
                singletrack.lineDashPattern = NSExpression(forConstantValue: [1.0, 1.4])
                singletrack.lineCap = NSExpression(forConstantValue: "round")
                singletrack.lineJoin = NSExpression(forConstantValue: "round")
                style.addLayer(singletrack)
            }

            // 3. 60fps elevation-scrub highlight sub-segment + cursor dot
            if style.source(withIdentifier: IDs.scrubSource) == nil {
                let source = MLNShapeSource(identifier: IDs.scrubSource, shape: nil, options: nil)
                style.addSource(source)

                let scrubLine = MLNLineStyleLayer(identifier: IDs.scrubLineLayer, source: source)
                scrubLine.predicate = NSPredicate(format: "kind == %@", "scrub-segment")
                scrubLine.lineColor = NSExpression(forConstantValue: UIColor(hex: colors.scrubSegmentHex))
                scrubLine.lineWidth = NSExpression(forConstantValue: 6.0)
                scrubLine.lineCap = NSExpression(forConstantValue: "round")
                scrubLine.lineJoin = NSExpression(forConstantValue: "round")
                style.addLayer(scrubLine)

                let scrubHalo = MLNCircleStyleLayer(identifier: IDs.scrubHaloLayer, source: source)
                scrubHalo.predicate = NSPredicate(format: "kind == %@", "scrub-cursor")
                scrubHalo.circleRadius = NSExpression(forConstantValue: 10.0)
                scrubHalo.circleColor = NSExpression(forConstantValue: UIColor(hex: colors.scrubHaloHex))
                style.addLayer(scrubHalo)

                let scrubDot = MLNCircleStyleLayer(identifier: IDs.scrubDotLayer, source: source)
                scrubDot.predicate = NSPredicate(format: "kind == %@", "scrub-cursor")
                scrubDot.circleRadius = NSExpression(forConstantValue: 6.5)
                scrubDot.circleColor = NSExpression(forConstantValue: UIColor(hex: colors.scrubSegmentHex))
                style.addLayer(scrubDot)
            }

            // 4. Prioritized ETA-aware resupply POIs
            if style.source(withIdentifier: IDs.poiSource) == nil {
                let source = MLNShapeSource(identifier: IDs.poiSource, shape: nil, options: nil)
                style.addSource(source)

                let circle = MLNCircleStyleLayer(identifier: IDs.poiCircleLayer, source: source)
                circle.circleRadius = NSExpression(
                    format: "TERNARY(isSelected == YES, 8.5, TERNARY(isPinned == YES, 7.0, 5.2))"
                )
                circle.circleColor = NSExpression(forKeyPath: "colorHex")
                circle.circleStrokeColor = NSExpression(
                    forConstantValue: theme == .oledDark ? UIColor(hex: "#161618") : UIColor.white
                )
                circle.circleStrokeWidth = NSExpression(forConstantValue: 1.6)
                style.addLayer(circle)

                let label = MLNSymbolStyleLayer(identifier: IDs.poiLabelLayer, source: source)
                label.text = NSExpression(forKeyPath: "name")
                label.textFontNames = NSExpression(forConstantValue: ["Noto Sans Regular"])
                label.textFontSize = NSExpression(forConstantValue: 10.5)
                label.textOffset = NSExpression(forConstantValue: NSValue(cgVector: CGVector(dx: 0, dy: 1.4)))
                label.textColor = NSExpression(
                    forConstantValue: theme == .oledDark ? UIColor.white : UIColor(hex: "#18181B")
                )
                label.textHaloColor = NSExpression(
                    forConstantValue: theme == .oledDark ? UIColor.black : UIColor.white
                )
                label.textHaloWidth = NSExpression(forConstantValue: 1.4)
                label.minimumZoomLevel = 12.0
                style.addLayer(label)
            }

            // 5. Start / finish pennants & multi-day stage boundary badges
            if style.source(withIdentifier: IDs.markerSource) == nil {
                let source = MLNShapeSource(identifier: IDs.markerSource, shape: nil, options: nil)
                style.addSource(source)

                let circle = MLNCircleStyleLayer(identifier: IDs.markerCircleLayer, source: source)
                circle.circleRadius = NSExpression(forKeyPath: "radius")
                circle.circleColor = NSExpression(forKeyPath: "fillHex")
                circle.circleStrokeColor = NSExpression(forKeyPath: "strokeHex")
                circle.circleStrokeWidth = NSExpression(forConstantValue: 2.2)
                style.addLayer(circle)

                let label = MLNSymbolStyleLayer(identifier: IDs.markerLabelLayer, source: source)
                label.text = NSExpression(forKeyPath: "label")
                label.textFontNames = NSExpression(forConstantValue: ["Noto Sans Regular"])
                label.textFontSize = NSExpression(forConstantValue: 9.5)
                label.textColor = NSExpression(forKeyPath: "textHex")
                label.textAllowsOverlap = NSExpression(forConstantValue: true)
                style.addLayer(label)
            }
        }

        // MARK: - Incremental Diff Application

        private func applyDiff(
            _ diff: MapStateDiff,
            state: MapRenderState,
            to style: MLNStyle,
            mapView: MLNMapView
        ) {
            if diff.routeChanged,
               let source = style.source(withIdentifier: IDs.routeSource) as? MLNShapeSource,
               let data = try? MapGeoJSONBuilder.routeFeatureCollection(coordinates: state.routeCoordinates),
               let shape = try? MLNShape(data: data, encoding: String.Encoding.utf8.rawValue) {
                source.shape = shape
            }

            if diff.stagePolylinesChanged,
               let source = style.source(withIdentifier: IDs.stagePolylinesSource) as? MLNShapeSource,
               let data = try? MapGeoJSONBuilder.coloredPolylinesFeatureCollection(polylines: state.stagePolylines),
               let shape = try? MLNShape(data: data, encoding: String.Encoding.utf8.rawValue) {
                source.shape = shape
            }

            if diff.surfaceChanged,
               let source = style.source(withIdentifier: IDs.surfaceSource) as? MLNShapeSource,
               let data = try? MapGeoJSONBuilder.surfaceSegmentsFeatureCollection(
                   segments: state.surfaceSegments,
                   theme: state.theme
               ),
               let shape = try? MLNShape(data: data, encoding: String.Encoding.utf8.rawValue) {
                source.shape = shape
            }

            if diff.scrubChanged,
               let source = style.source(withIdentifier: IDs.scrubSource) as? MLNShapeSource,
               let data = try? MapGeoJSONBuilder.scrubHighlightFeatureCollection(
                   scrub: state.scrubHighlight,
                   theme: state.theme
               ),
               let shape = try? MLNShape(data: data, encoding: String.Encoding.utf8.rawValue) {
                source.shape = shape
            }

            if diff.poisChanged,
               let source = style.source(withIdentifier: IDs.poiSource) as? MLNShapeSource,
               let data = try? MapGeoJSONBuilder.resupplyPinsFeatureCollection(
                   pins: state.resupplyPins,
                   theme: state.theme
               ),
               let shape = try? MLNShape(data: data, encoding: String.Encoding.utf8.rawValue) {
                source.shape = shape
            }

            if diff.markersChanged,
               let source = style.source(withIdentifier: IDs.markerSource) as? MLNShapeSource,
               let data = try? MapGeoJSONBuilder.stageMarkersFeatureCollection(
                   markers: state.stageMarkers,
                   theme: state.theme
               ),
               let shape = try? MLNShape(data: data, encoding: String.Encoding.utf8.rawValue) {
                source.shape = shape
            }

            let fitCoords = state.routeCoordinates.isEmpty
                ? state.stagePolylines.flatMap(\.coordinates)
                : state.routeCoordinates
            if diff.cameraFitChanged,
               let bounds = MapCoordinateBounds.enclosing(fitCoords) {
                fitCameraSafely(bounds: bounds, on: mapView, animated: renderedState != nil)
            }
        }
    }
}

// MARK: - UIColor Hex Helper

private extension UIColor {
    convenience init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        let r = CGFloat((value >> 16) & 0xFF) / 255.0
        let g = CGFloat((value >> 8) & 0xFF) / 255.0
        let b = CGFloat(value & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b, alpha: 1.0)
    }
}

#endif
