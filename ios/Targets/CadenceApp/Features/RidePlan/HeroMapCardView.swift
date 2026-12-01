import SwiftUI
import CadenceCore
import CadenceMap
import CadenceDesignSystem

public struct HeroMapCardView: View {
    @Bindable var viewModel: RidePlanViewModel
    @Environment(\.colorScheme) private var colorScheme

    @State private var showFullscreenMap = false
    @State private var showPacePopover = false
    @State private var showTimePopover = false

    private var isFr: Bool { viewModel.lang == .fr }

    private var mapTheme: CadenceMapTheme {
        colorScheme == .dark ? .oledDark : .tarmacLight
    }

    public var body: some View {
        ConcentricCard(padding: 12) {
            VStack(spacing: 12) {
                // Interactive MapLibre Canvas
                ZStack(alignment: .topTrailing) {
                    CadenceMapView(
                        state: viewModel.mapRenderState(for: mapTheme),
                        onSelectAmenity: { amenityId in
                            viewModel.selectedAmenityId = amenityId
                            if amenityId != nil {
                                viewModel.selectedTab = .fuel
                            }
                        }
                    )
                    .frame(height: 240)
                    .clipShape(RoundedRectangle(cornerRadius: CadenceGeometry.podRadius, style: .continuous))

                    HStack(spacing: 8) {
                        offlinePackButton
                        Button {
                            showFullscreenMap = true
                        } label: {
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(CadenceColors.ink)
                                .frame(width: 40, height: 40)
                                .background(CadenceColors.card.opacity(0.92))
                                .clipShape(Circle())
                        }
                        .accessibilityLabel(isFr ? "Agrandir la carte" : "Fullscreen map")
                    }
                    .padding(10)
                }

                // 3 Live-Editable Summary Pills (Time, Route, Pace)
                HStack(spacing: 8) {
                    Button {
                        showTimePopover = true
                    } label: {
                        summaryPill(
                            label: isFr ? "DÉPART" : "LEAVE BY",
                            value: viewModel.timeline.hardDepartureTime
                        )
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                    .popover(isPresented: $showTimePopover) {
                        timeEditorPopover
                            .presentationCompactAdaptation(.popover)
                    }

                    summaryPill(
                        label: isFr ? "PARCOURS" : "ROUTE",
                        value: "\(Int(viewModel.trip.route.distanceKm.rounded())) km"
                    )

                    Button {
                        showPacePopover = true
                    } label: {
                        summaryPill(
                            label: isFr ? "ALLURE" : "PACE",
                            value: String(format: "%.1f km/h", viewModel.physics.effectiveSpeedKmH)
                        )
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                    .popover(isPresented: $showPacePopover) {
                        paceEditorPopover
                            .presentationCompactAdaptation(.popover)
                    }
                }

                // Interactive Elevation Scrub Strip synced 1:1 with CadenceMapView
                if let profile = viewModel.trip.route.elevationProfile, !profile.isEmpty {
                    ElevationTerrainStripView(
                        profile: profile,
                        totalDistanceKm: viewModel.trip.route.distanceKm,
                        compact: true,
                        scrubDistanceKm: viewModel.scrubDistanceKm,
                        onScrubDistanceKm: { km in
                            viewModel.scrubDistanceKm = km
                        }
                    )
                }
            }
        }
        .fullScreenCover(isPresented: $showFullscreenMap) {
            ZStack(alignment: .topTrailing) {
                CadenceMapView(
                    state: viewModel.mapRenderState(for: mapTheme),
                    onSelectAmenity: { viewModel.selectedAmenityId = $0 }
                )
                .ignoresSafeArea()

                Button {
                    showFullscreenMap = false
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(CadenceColors.ink)
                        .frame(width: 44, height: 44)
                        .background(CadenceColors.card.opacity(0.92))
                        .clipShape(Circle())
                }
                .padding(16)
            }
        }
    }

    private var offlinePackButton: some View {
        Button {
            Task { await viewModel.downloadOfflinePack() }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: viewModel.offlineResult != nil ? "checkmark.icloud.fill" : "arrow.down.circle.fill")
                    .font(.system(size: 13, weight: .bold))
                if viewModel.isDownloadingOffline, let prog = viewModel.offlineProgress {
                    Text("\(Int((prog.overallFraction * 100).rounded()))%")
                        .cadenceFont(.eyebrow)
                } else if viewModel.offlineResult != nil {
                    Text(isFr ? "Hors ligne" : "Offline Ready")
                        .cadenceFont(.eyebrow)
                }
            }
            .foregroundStyle(viewModel.offlineResult != nil ? CadenceColors.beaconGreen : CadenceColors.ink)
            .padding(.horizontal, 10)
            .frame(minWidth: 40, minHeight: 40)
            .background(CadenceColors.card.opacity(0.92))
            .clipShape(Capsule())
        }
        .accessibilityLabel(isFr ? "Télécharger pour hors ligne" : "Download offline map")
    }

    private func summaryPill(label: String, value: String) -> some View {
        ConcentricPod(padding: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .cadenceFont(.eyebrow)
                    .foregroundStyle(CadenceColors.inkMuted)
                Text(value)
                    .cadenceFont(.sectionHeading)
                    .foregroundStyle(CadenceColors.ink)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var paceEditorPopover: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(isFr ? "Allure cible" : "Target speed")
                .cadenceFont(.sectionHeading)
            Text(String(format: "%.1f km/h · %d W", viewModel.trip.route.targetSpeedKmH, Int(viewModel.physics.legWatts.rounded())))
                .cadenceFont(.caption, voice: .rounded)
                .foregroundStyle(CadenceColors.inkSecondary)
            PelotonSlider(
                value: Binding(
                    get: { viewModel.trip.route.targetSpeedKmH },
                    set: { viewModel.updateTargetSpeed($0) }
                ),
                in: 14...42,
                step: 0.5,
                label: "Target speed"
            )
            .frame(width: 240)
        }
        .padding(16)
    }

    private var timeEditorPopover: some View {
        let presets = ["06:30", "07:00", "07:30", "08:00", "08:30", "09:00", "10:00"]
        return VStack(alignment: .leading, spacing: 10) {
            Text(isFr ? "Heure de départ" : "Departure time")
                .cadenceFont(.sectionHeading)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 8)], spacing: 8) {
                ForEach(presets, id: \.self) { hhmm in
                    CadenceChip(hhmm, theme: .yellowVest, isSelected: viewModel.trip.departureTime == hhmm) {
                        viewModel.updateDepartureTime(hhmm)
                        showTimePopover = false
                    }
                }
            }
            .frame(width: 240)
        }
        .padding(16)
    }
}
