import SwiftUI
import CadenceCore
import CadenceDesignSystem

@main
struct CadenceApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var appState = CadenceAppState.shared

    init() {
        CadenceFonts.registerFontsIfNeeded()
        // Touch shared app state immediately at process launch so LiveActivityIntent taps
        // route cleanly even during a headless background cold-launch.
        _ = CadenceAppState.shared
    }

    var body: some Scene {
        WindowGroup {
            RootNavigationView()
                .environment(appState)
                .preferredColorScheme(appState.preferredColorScheme)
                .onOpenURL { url in
                    appState.handleIncomingURL(url)
                }
                .task {
                    await appState.bootstrap()
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        Task { await appState.handleSceneBecameActive() }
                    } else if newPhase == .background || newPhase == .inactive {
                        appState.handleSceneDidEnterBackground()
                    }
                }
        }
    }
}

private struct RootNavigationView: View {
    @Environment(CadenceAppState.self) private var appState

    var body: some View {
        @Bindable var state = appState

        NavigationStack(path: $state.navigationPath) {
            HomeView()
                .navigationDestination(for: AppDestination.self) { destination in
                    switch destination {
                    case .ridePlan(let tripId):
                        if let trip = appState.trips.first(where: { $0.id == tripId }) {
                            RidePlanView(trip: trip)
                        } else {
                            ContentUnavailableView(
                                appState.lang == .fr ? "Trajet introuvable" : "Ride not found",
                                systemImage: "bicycle"
                            )
                        }
                    case .settings:
                        SettingsView()
                    case .multiTool(let initialTab):
                        CyclingMultiToolView(initialTab: initialTab)
                    case .ridePassport(let initialTripId):
                        RidePassportView(initialTripId: initialTripId)
                    }
                }
        }
        .sheet(item: $state.activeSheet) { sheet in
            switch sheet {
            case .onboarding:
                OnboardingFlowView()
            case .garage:
                RiderBikeSpecsSheet()
            case .tripSwitcher:
                TripSwitcherSheet()
            case .quickRideBuilder:
                QuickRideBuilderSheet()
            case .weatherConditions:
                WeatherForecastSheet()
            case .tripSetup:
                if let active = appState.activeTrip {
                    ConfiguratorView(trip: active)
                } else {
                    QuickRideBuilderSheet()
                }
            case .longRouteChoice:
                if let pending = appState.pendingLongRouteTrip ?? appState.activeTrip {
                    LongRouteChoiceSheet(
                        trip: pending,
                        onCutForMe: { suggestedDays in
                            appState.slicerInitialDays = suggestedDays
                            appState.activeSheet = .stageSlicer
                        },
                        onFineTune: {
                            appState.activeTripId = pending.id
                            appState.pendingLongRouteTrip = nil
                            appState.activeSheet = .tripSetup
                        },
                        onKeepSingleDay: {
                            appState.pendingLongRouteTrip = nil
                            appState.activeSheet = nil
                            appState.navigationPath.append(.ridePlan(tripId: pending.id))
                        }
                    )
                }
            case .stageSlicer:
                if let target = appState.pendingLongRouteTrip ?? appState.activeTrip {
                    GpxStageSlicerView(
                        trip: target,
                        initialDays: appState.slicerInitialDays,
                        onApply: { updatedTrip in
                            Task {
                                await appState.saveTrip(updatedTrip)
                                appState.pendingLongRouteTrip = nil
                                appState.slicerInitialDays = nil
                                appState.activeSheet = nil
                                if !appState.navigationPath.contains(where: {
                                    if case .ridePlan(let id) = $0 { return id == updatedTrip.id }
                                    return false
                                }) {
                                    appState.navigationPath.append(.ridePlan(tripId: updatedTrip.id))
                                }
                            }
                        }
                    )
                }
            case .exportSheet:
                if let active = appState.activeTrip {
                    UnifiedExportSheet(
                        trip: active,
                        riderSpecs: appState.riderSpecs,
                        amenities: appState.activeTripAmenities,
                        lang: appState.lang
                    )
                }
            case .shareStudio:
                if let active = appState.activeTrip {
                    ShareTelemetryStudioView(
                        trip: active,
                        riderSpecs: appState.riderSpecs,
                        lang: appState.lang
                    )
                }
            case .printRideSheet:
                if let active = appState.activeTrip {
                    PrintPreviewSheet(
                        trip: active,
                        riderSpecs: appState.riderSpecs,
                        amenities: appState.activeTripAmenities,
                        lang: appState.lang,
                        initialMode: .rideSheet
                    )
                }
            case .printStemSticker:
                if let active = appState.activeTrip {
                    PrintPreviewSheet(
                        trip: active,
                        riderSpecs: appState.riderSpecs,
                        amenities: appState.activeTripAmenities,
                        lang: appState.lang,
                        initialMode: .stemSticker
                    )
                }
            }
        }
        .fullScreenCover(isPresented: $state.isLiveRidePresented) {
            if let liveRide = appState.activeLiveRide {
                LiveRideModeView(session: liveRide) {
                    appState.endLiveRide()
                }
            }
        }
        .overlay(alignment: .bottom) {
            VStack(spacing: 8) {
                if let liveRide = appState.activeLiveRide, !appState.isLiveRidePresented, !liveRide.isFinished {
                    Button {
                        CadenceHaptics.selection()
                        appState.isLiveRidePresented = true
                    } label: {
                        HStack(spacing: 10) {
                            Circle()
                                .fill(CadenceColors.hex("#111111"))
                                .frame(width: 8, height: 8)
                            Text(
                                appState.lang == .fr
                                    ? "Sortie en cours · \(String(format: "%.1f", liveRide.remainingKm)) km restants"
                                    : "Live Ride active · \(String(format: "%.1f", liveRide.remainingKm)) km left"
                            )
                            .font(CadenceFonts.font(size: 13, weight: .bold, voice: .rounded, relativeTo: .caption, tabular: true))
                            .foregroundStyle(CadenceColors.hex("#111111"))
                            .lineLimit(1)
                            Spacer()
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(CadenceColors.hex("#111111"))
                        }
                        .padding(.horizontal, 16)
                        .frame(height: 44)
                        .background(CadenceColors.volt)
                        .clipShape(Capsule())
                        .shadow(color: .black.opacity(0.25), radius: 12, x: 0, y: 6)
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                    .padding(.horizontal, 16)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                if let toast = appState.incomingImportToast {
                    IncomingImportToastBanner(
                        toast: toast,
                        lang: appState.lang,
                        onCustomize: { appState.openConfiguratorFromImportToast() },
                        onDismiss: { appState.dismissIncomingImportToast() }
                    )
                    .padding(.horizontal, 16)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .padding(.bottom, 12)
        }
        .animation(CadenceMotion.standardSpring, value: appState.incomingImportToast)
        .animation(CadenceMotion.standardSpring, value: appState.isLiveRidePresented)
        .alert(
            appState.lang == .fr ? "Importation impossible" : "Import failed",
            isPresented: Binding(
                get: { appState.incomingImportErrorAlert != nil },
                set: { if !$0 { appState.incomingImportErrorAlert = nil } }
            )
        ) {
            Button("OK", role: .cancel) {
                appState.incomingImportErrorAlert = nil
            }
        } message: {
            Text(appState.incomingImportErrorAlert ?? "")
        }
    }
}

private struct IncomingImportToastBanner: View {
    let toast: IncomingImportToast
    let lang: CadenceLang
    let onCustomize: () -> Void
    let onDismiss: () -> Void

    private var isFr: Bool { lang == .fr }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(CadenceColors.beaconGreen)

            VStack(alignment: .leading, spacing: 2) {
                Text(isFr ? "Trace importée" : "Route loaded")
                    .font(CadenceFonts.font(size: 13.5, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                    .foregroundStyle(CadenceColors.ink)
                    .lineLimit(1)
                Text("\(toast.tripName) · \(Int(toast.distanceKm.rounded())) km")
                    .font(CadenceFonts.font(size: 12, weight: .medium, voice: .sharp, relativeTo: .caption))
                    .foregroundStyle(CadenceColors.inkSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                onCustomize()
            } label: {
                Text(isFr ? "Ajuster" : "Customize")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(CadenceColors.hex("#111111"))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 13)
                    .frame(height: 34)
                    .background(CadenceColors.volt)
                    .clipShape(Capsule())
            }
            .buttonStyle(CadencePressScaleButtonStyle())

            Button {
                onDismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(CadenceColors.inkMuted)
                    .frame(width: 26, height: 26)
                    .background(CadenceColors.pod)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isFr ? "Fermer" : "Dismiss")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(CadenceColors.card)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(CadenceColors.hairlineStrong, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.22), radius: 16, x: 0, y: 8)
        .gesture(
            DragGesture(minimumDistance: 12)
                .onEnded { value in
                    if value.translation.height > 20 {
                        onDismiss()
                    }
                }
        )
    }
}
