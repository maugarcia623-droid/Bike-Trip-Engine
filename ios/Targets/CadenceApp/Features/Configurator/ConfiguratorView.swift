import SwiftUI
import CadenceCore
import CadenceDesignSystem

/// Full 4-section Trip Configurator replacing the slim starter sheet.
public struct ConfiguratorView: View {
    @Environment(CadenceAppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var vm: ConfiguratorViewModel?

    private let trip: TripProfile

    public init(trip: TripProfile) {
        self.trip = trip
    }

    private var isFr: Bool { appState.lang == .fr }

    public var body: some View {
        NavigationStack {
            Group {
                if let vm {
                    configuratorContent(vm: vm)
                } else {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(CadenceColors.canvas)
                }
            }
            .navigationTitle(isFr ? "Configuration sortie" : "Trip setup")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(isFr ? "Annuler" : "Cancel") {
                        dismiss()
                    }
                    .foregroundStyle(CadenceColors.ink)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isFr ? "Enregistrer" : "Save") {
                        Task {
                            await vm?.saveChanges()
                            dismiss()
                        }
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(CadenceColors.ink)
                }
            }
        }
        .onAppear {
            if vm == nil {
                vm = ConfiguratorViewModel(trip: trip, appState: appState)
            }
        }
    }

    @ViewBuilder
    private func configuratorContent(vm: ConfiguratorViewModel) -> some View {
        @Bindable var model = vm

        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 14) {
                    // Section 1: Route & Stages
                    ConfiguratorRouteSection(vm: vm)

                    // Section 2: Stops & Overnight + 37 Archetype Chips
                    ConfiguratorStopsRulesSection(vm: vm)

                    // Section 3: Fuel & Packing Rules
                    ConfiguratorFuelSection(vm: vm)

                    // Section 4: Pacing & Advanced Physics
                    ConfiguratorPhysicsSection(vm: vm)
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }

            stickyRolloutBar(vm: vm)
        }
        .background(CadenceColors.canvas)
        .sheet(isPresented: $model.showStageSlicerSheet) {
            GpxStageSlicerView(
                trip: vm.draft,
                initialDays: vm.slicerSeedDays,
                onApply: { updated in
                    vm.applySlicedTrip(updated)
                }
            )
        }
    }

    private func stickyRolloutBar(vm: ConfiguratorViewModel) -> some View {
        let physics = vm.physics
        let timeline = vm.timeline
        let movingMins = max(1, Int((physics.movingTimeSeconds / 60.0).rounded()))

        let statusTheme: LayeredTokenTheme = switch physics.goStatus {
        case "GO": .emerald
        case "CAUTION": .amber
        default: .rose
        }

        return VStack(spacing: 10) {
            HStack(spacing: 10) {
                CadenceBadge(physics.goStatus, theme: statusTheme, size: .sm)

                VStack(alignment: .leading, spacing: 1) {
                    Text("\(timeline.hardDepartureTime) → \(timeline.gateArrivalTime)")
                        .font(CadenceFonts.font(size: 14, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                        .foregroundStyle(CadenceColors.ink)
                    Text("\(StageManagerEngine.formatDurationHoursMins(Double(movingMins))) · \(String(format: "%.1f", physics.effectiveSpeedKmH)) km/h")
                        .cadenceFont(.caption, voice: .rounded)
                        .foregroundStyle(CadenceColors.inkMuted)
                }

                Spacer()

                Text("\(Int(physics.legWatts.rounded())) W")
                    .font(CadenceFonts.font(size: 14, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                    .foregroundStyle(CadenceColors.inkSecondary)
            }

            YellowVestButton(
                isFr ? "Enregistrer et mettre à jour" : "Save & update plan",
                systemImage: "checkmark",
                fullWidth: true
            ) {
                Task {
                    await vm.saveChanges()
                    dismiss()
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(CadenceColors.card)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(CadenceColors.hairline)
                .frame(height: 1)
        }
    }
}
