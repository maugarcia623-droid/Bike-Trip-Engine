import SwiftUI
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
                    case .multiToolPlaceholder:
                        MultiToolPlaceholderView()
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
            }
        }
    }
}

private struct MultiToolPlaceholderView: View {
    @Environment(CadenceAppState.self) private var appState

    var body: some View {
        ScrollView {
            CadenceCard(
                title: appState.lang == .fr ? "Boîte à outils vélo" : "Cycling Multi-Tool",
                subtitle: appState.lang == .fr
                    ? "Les 7 calculateurs rapides arrivent dans la prochaine étape."
                    : "All 7 quick cycling calculators arrive in the next milestone.",
                headerIcon: {
                    Image(systemName: "wrench.and.screwdriver.fill")
                }
            ) {
                CadenceInsightText(
                    headline: appState.lang == .fr
                        ? "Tous tes calculs sont déjà actifs dans chaque plan de sortie."
                        : "All calculators are already active inside every Ride plan.",
                    detail: appState.lang == .fr
                        ? "Ouvre une sortie pour ajuster ta pression, ta nutrition, ton vent et ta météo."
                        : "Open any ride to tune tyre pressure, nutrition, wind impact, and daylight."
                )
            }
            .padding(16)
        }
        .background(CadenceColors.canvas)
        .navigationTitle(appState.lang == .fr ? "Multi-Outils" : "Multi-Tool")
    }
}
