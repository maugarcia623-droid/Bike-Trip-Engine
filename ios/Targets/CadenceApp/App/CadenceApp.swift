import SwiftUI
import CadenceCore
import CadenceDesignSystem

@main
struct CadenceApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var appState = CadenceAppState()

    init() {
        CadenceFonts.registerFontsIfNeeded()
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
    }
}
