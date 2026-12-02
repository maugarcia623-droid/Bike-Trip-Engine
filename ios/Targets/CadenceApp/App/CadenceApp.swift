import SwiftUI
import CadenceCore
import CadenceDesignSystem

@main
struct CadenceApp: App {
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
                    TripSetupSheet(trip: active)
                } else {
                    QuickRideBuilderSheet()
                }
            }
        }
    }
}
