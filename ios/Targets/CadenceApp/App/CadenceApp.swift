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
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var navPillNamespace

    private var isOnHome: Bool {
        appState.navigationPath.isEmpty
    }

    private var isOnRidePlan: Bool {
        if case .ridePlan = appState.navigationPath.last {
            return true
        }
        return false
    }

    private var showFloatingNav: Bool {
        isOnHome || isOnRidePlan
    }

    var body: some View {
        @Bindable var state = appState

        ZStack(alignment: .bottom) {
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

            if showFloatingNav {
                floatingBottomNavBar
                    .padding(.horizontal, 18)
                    .padding(.bottom, 10)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .cadenceAnimation(CadenceMotion.standardSpring, value: showFloatingNav)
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

    // MARK: - Floating Bottom Pill Navigation Bar

    private var floatingBottomNavBar: some View {
        let isFr = appState.lang == .fr
        let yellowVest = CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest)

        return HStack(spacing: 6) {
            navPillButton(
                title: isFr ? "Accueil" : "Home",
                systemImage: "house.fill",
                isActive: isOnHome,
                yellowVest: yellowVest
            ) {
                guard !isOnHome else { return }
                Task { @MainActor in CadenceHaptics.selection() }
                if reduceMotion {
                    appState.navigationPath = []
                } else {
                    withAnimation(CadenceMotion.snappySpring) {
                        appState.navigationPath = []
                    }
                }
            }

            navPillButton(
                title: isFr ? "Ton vélo" : "Your bike",
                systemImage: "bicycle",
                isActive: false,
                yellowVest: yellowVest
            ) {
                Task { @MainActor in CadenceHaptics.selection() }
                appState.activeSheet = .garage
            }

            navPillButton(
                title: isFr ? "Plan" : "Ride plan",
                systemImage: "point.topleft.down.curvedto.point.bottomright.up",
                isActive: isOnRidePlan,
                yellowVest: yellowVest
            ) {
                guard !isOnRidePlan, let active = appState.activeTrip else { return }
                Task { @MainActor in CadenceHaptics.selection() }
                if reduceMotion {
                    appState.navigationPath = [.ridePlan(tripId: active.id)]
                } else {
                    withAnimation(CadenceMotion.snappySpring) {
                        appState.navigationPath = [.ridePlan(tripId: active.id)]
                    }
                }
            }
        }
        .padding(6)
        .background {
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay(
                    Capsule()
                        .fill(CadenceColors.card.opacity(colorScheme == .dark ? 0.78 : 0.86))
                )
        }
        .overlay(
            Capsule()
                .strokeBorder(
                    colorScheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.07),
                    lineWidth: 1
                )
        )
        .shadow(
            color: Color.black.opacity(colorScheme == .dark ? 0.45 : 0.12),
            radius: 18,
            x: 0,
            y: 8
        )
    }

    private func navPillButton(
        title: String,
        systemImage: String,
        isActive: Bool,
        yellowVest: ChipPaletteTokens,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.system(size: 13.5, weight: .semibold))
                    .symbolRenderingMode(.hierarchical)
                Text(title)
                    .cadenceFont(.chip)
                    .lineLimit(1)
            }
            .foregroundStyle(isActive ? yellowVest.primary : CadenceColors.inkSecondary)
            .padding(.horizontal, 14)
            .frame(minHeight: 40)
            .background {
                if isActive {
                    Capsule()
                        .fill(yellowVest.surface)
                        .overlay(
                            Capsule()
                                .strokeBorder(yellowVest.selectedRing, lineWidth: 1.5)
                        )
                        .matchedGeometryEffect(id: "floating-nav-pill", in: navPillNamespace)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(CadencePressScaleButtonStyle())
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }
}

private struct MultiToolPlaceholderView: View {
    @Environment(CadenceAppState.self) private var appState

    private var isFr: Bool { appState.lang == .fr }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                CadenceCard(
                    title: isFr ? "Boîte à outils vélo" : "Cycling Multi-Tool",
                    subtitle: isFr
                        ? "Les 7 calculateurs rapides autonomes arrivent dans la prochaine étape."
                        : "Standalone quick calculators arrive in the next milestone.",
                    headerIcon: {
                        Image(systemName: "wrench.and.screwdriver.fill")
                    }
                ) {
                    VStack(alignment: .leading, spacing: 12) {
                        CadenceInsightText(
                            headline: isFr
                                ? "Tous tes calculs sont déjà actifs dans chaque plan de sortie."
                                : "Every calculator is already live inside your Ride plans.",
                            detail: isFr
                                ? "Ouvre ta prochaine sortie pour régler pression pneus, nutrition, vent et éclairage."
                                : "Open any ride plan to dial in tyre pressure, fuel, wind impact, and daylight."
                        )

                        if let active = appState.activeTrip {
                            YellowVestButton(
                                isFr ? "Ouvrir \(active.name)" : "Open \(active.name)",
                                systemImage: "arrow.right",
                                fullWidth: true
                            ) {
                                appState.navigationPath = [.ridePlan(tripId: active.id)]
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(CadenceColors.canvas)
        .navigationTitle(isFr ? "Multi-Outils" : "Multi-Tool")
    }
}
