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
                viewModel = vm
                Task {
                    await vm.refreshCorridorAmenities()
                }
            }
        }
    }
}

private struct RidePlanContentView: View {
    @Bindable var viewModel: RidePlanViewModel
    private var isFr: Bool { viewModel.lang == .fr }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 16, pinnedViews: [.sectionHeaders]) {
                // Layer 1: Hero Map + Ride Brief + Optional Partner Sync
                VStack(spacing: 16) {
                    HeroMapCardView(viewModel: viewModel)
                    RideBriefCardView(viewModel: viewModel)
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
                    .padding(.vertical, 6)
                    .background(CadenceColors.canvas.opacity(0.96))
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .background(CadenceColors.canvas)
        .navigationTitle(viewModel.trip.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}
