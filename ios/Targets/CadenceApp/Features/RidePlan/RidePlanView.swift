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
        .onChange(of: trip.id) { _, _ in
            let vm = RidePlanViewModel(trip: trip, appState: appState)
            viewModel = vm
            Task {
                await vm.refreshCorridorAmenities()
            }
        }
    }
}

private struct RidePlanContentView: View {
    @Environment(CadenceAppState.self) private var appState
    @Bindable var viewModel: RidePlanViewModel
    private var isFr: Bool { viewModel.lang == .fr }

    var body: some View {
        ScrollViewReader { proxy in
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
                .padding(.top, 4)
                .padding(.bottom, 108)
            }
        }
        .background(CadenceColors.canvas)
        .navigationTitle(isFr ? "Plan de sortie" : "Ride plan")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    appState.activeSheet = .tripSwitcher
                } label: {
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(CadenceColors.ink)
                }
                .accessibilityLabel(isFr ? "Changer de sortie" : "Switch trip")
            }
        }
    }
}
