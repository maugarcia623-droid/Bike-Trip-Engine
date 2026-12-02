import SwiftUI
import CadenceCore
import CadenceDesignSystem

public struct RidePlanView: View {
    @Environment(CadenceAppState.self) private var appState
    @State private var viewModel: RidePlanViewModel?

    private let trip: TripProfile

    public init(trip: TripProfile) {
        self.trip = trip
    }

    public var body: some View {
        Group {
            if let vm = viewModel {
                RidePlanContentView(viewModel: vm)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(CadenceColors.canvas)
            }
        }
        .onAppear {
            if viewModel == nil {
                let vm = RidePlanViewModel(trip: trip, appState: appState)
                if let tabRaw = appState.initialRidePlanTabRaw,
                   let tab = RidePlanTab(rawValue: tabRaw) {
                    vm.selectedTab = tab
                    appState.initialRidePlanTabRaw = nil
                }
                viewModel = vm
                Task {
                    await vm.refreshCorridorAmenities()
                }
            }
        }
        .onChange(of: trip) { _, updated in
            if let vm = viewModel {
                vm.trip = updated
            }
        }
    }
}

private struct RidePlanContentView: View {
    @Environment(CadenceAppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: RidePlanViewModel
    private var isFr: Bool { viewModel.lang == .fr }

    var body: some View {
        ScrollViewReader { proxy in
            VStack(spacing: 0) {
                // Exact Web Mobile Top Header: [← Home]  Ride plan  [sliders] [M]
                mobileRidePlanTopBar
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 8)
                    .background(CadenceColors.canvas)

                ScrollView {
                    LazyVStack(spacing: 16, pinnedViews: [.sectionHeaders]) {
                        // Layer 1: Full-Bleed Hero Map + Bento KPIs + Ride Brief + Optional Partner Sync
                        VStack(spacing: 16) {
                            HeroMapCardView(viewModel: viewModel)
                            RideBriefCardView(viewModel: viewModel) { targetTab in
                                withAnimation(CadenceMotion.snappySpring) {
                                    viewModel.selectedTab = targetTab
                                    proxy.scrollTo("layer2-anchor", anchor: .top)
                                }
                            }
                            if viewModel.showPartnerSync {
                                PartnerSyncCardView(viewModel: viewModel)
                            }
                        }

                        // Layer 2: Sticky Segmented Switcher + 3 Tabs
                        Section {
                            switch viewModel.selectedTab {
                            case .schedule:
                                ScheduleChecklistTabView(viewModel: viewModel)
                            case .fuel:
                                FuelResupplyTabView(viewModel: viewModel)
                            case .weather:
                                WeatherEffortTabView(viewModel: viewModel)
                            }
                        } header: {
                            CadenceSegmentedControl(
                                selection: $viewModel.selectedTab,
                                options: RidePlanTab.allCases,
                                titleProvider: { tab in
                                    switch tab {
                                    case .schedule: return isFr ? "Horaire" : "Schedule"
                                    case .fuel: return isFr ? "Ravitaillement" : "Fuel"
                                    case .weather: return isFr ? "Météo & Effort" : "Weather"
                                    }
                                }
                            )
                            .id("layer2-anchor")
                            .padding(.vertical, 6)
                            .background(CadenceColors.canvas.opacity(0.96))
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 2)
                    .padding(.bottom, 32)
                }
            }
        }
        .background(CadenceColors.canvas)
        .navigationBarHidden(true)
    }

    private var mobileRidePlanTopBar: some View {
        let initials: String = {
            let trimmed = (appState.userProfile.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if let first = trimmed.first { return String(first).uppercased() }
            return "M"
        }()

        return HStack(spacing: 10) {
            Button {
                Task { @MainActor in CadenceHaptics.selection() }
                dismiss()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "arrow.left")
                        .font(.system(size: 12.5, weight: .semibold))
                    Text(isFr ? "Accueil" : "Home")
                        .font(CadenceFonts.font(size: 13, weight: .semibold, voice: .rounded, relativeTo: .caption))
                }
                .foregroundStyle(CadenceColors.ink)
                .padding(.horizontal, 14)
                .frame(height: 38)
                .background(CadenceColors.card)
                .clipShape(Capsule())
            }
            .buttonStyle(CadencePressScaleButtonStyle())

            Spacer()

            Text(isFr ? "Plan de sortie" : "Ride plan")
                .font(CadenceFonts.font(size: 15, weight: .semibold, voice: .rounded, relativeTo: .subheadline))
                .foregroundStyle(CadenceColors.ink)

            Spacer()

            // Trip Setup button
            Button {
                Task { @MainActor in CadenceHaptics.selection() }
                appState.activeTripId = viewModel.trip.id
                appState.activeSheet = .tripSetup
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(CadenceColors.ink)
                    .frame(width: 38, height: 38)
                    .background(CadenceColors.card)
                    .clipShape(Circle())
            }
            .buttonStyle(CadencePressScaleButtonStyle())
            .accessibilityLabel(isFr ? "Configurer la sortie" : "Trip setup")

            // Profile / Bike / Switcher Menu
            Menu {
                Button {
                    appState.activeSheet = .garage
                } label: {
                    Label(isFr ? "Mon vélo & réglages" : "Your bike & specs", systemImage: "bicycle")
                }
                Button {
                    appState.activeSheet = .tripSwitcher
                } label: {
                    Label(isFr ? "Changer de sortie" : "Switch ride", systemImage: "arrow.left.arrow.right")
                }
                Divider()
                Button {
                    appState.navigationPath.append(.settings)
                } label: {
                    Label(isFr ? "Réglages" : "Settings", systemImage: "gearshape")
                }
            } label: {
                ZStack(alignment: .bottomTrailing) {
                    ZStack {
                        Circle()
                            .fill(CadenceColors.card)
                        Text(initials)
                            .font(CadenceFonts.font(size: 13, weight: .bold, voice: .rounded, relativeTo: .caption))
                            .foregroundStyle(CadenceColors.ink)
                    }
                    .frame(width: 38, height: 38)

                    if !appState.hasCompletedOnboarding {
                        Circle()
                            .fill(CadenceColors.beaconRed)
                            .frame(width: 9, height: 9)
                            .overlay(Circle().strokeBorder(CadenceColors.canvas, lineWidth: 1.5))
                    }
                }
            }
            .accessibilityLabel(isFr ? "Profil et vélo" : "Profile and bike")
        }
    }
}
