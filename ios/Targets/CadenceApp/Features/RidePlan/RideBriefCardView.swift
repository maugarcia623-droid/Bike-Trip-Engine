import SwiftUI
import CadenceCore
import CadenceDesignSystem

public struct RideBriefCardView: View {
    @Bindable var viewModel: RidePlanViewModel
    private var isFr: Bool { viewModel.lang == .fr }

    public var body: some View {
        let readiness = viewModel.readiness

        CadenceCard(
            title: isFr ? "Résumé de sortie" : "Ride brief",
            subtitle: readiness.summary,
            badge: {
                CadenceBadge(
                    readiness.label,
                    theme: readiness.level == "good-to-go" ? .emerald : (readiness.level == "worth-tweak" ? .amber : .rose),
                    size: .sm
                )
            }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    ReadinessGaugeView(
                        score: readiness.score,
                        level: readiness.level,
                        label: readiness.label,
                        size: 98
                    )

                    VStack(alignment: .leading, spacing: 8) {
                        if let lift = readiness.topLift {
                            CadenceInsightText(
                                headline: lift.tip,
                                detail: "+\(lift.gain) pts",
                                compact: true
                            )
                        } else {
                            CadenceInsightText(
                                headline: isFr ? "Tout est calé pour rouler." : "Everything looks dialed for this ride.",
                                detail: "\(viewModel.timeline.hardDepartureTime) -> \(viewModel.timeline.gateArrivalTime)",
                                compact: true
                            )
                        }
                    }
                }

                // 3 Quick Tab-Jump Pills
                HStack(spacing: 8) {
                    CadenceChip(
                        isFr ? "Horaire" : "Schedule",
                        theme: .sky,
                        systemImage: "clock.fill",
                        isSelected: viewModel.selectedTab == .schedule
                    ) {
                        viewModel.selectedTab = .schedule
                    }
                    CadenceChip(
                        isFr ? "Ravitaillement" : "Fuel",
                        theme: .orange,
                        systemImage: "drop.fill",
                        isSelected: viewModel.selectedTab == .fuel
                    ) {
                        viewModel.selectedTab = .fuel
                    }
                    CadenceChip(
                        isFr ? "Météo" : "Weather",
                        theme: .teal,
                        systemImage: "wind",
                        isSelected: viewModel.selectedTab == .weather
                    ) {
                        viewModel.selectedTab = .weather
                    }
                }

                LaneDivider()

                // Bottom Bar: Partner Share + Offline Status
                HStack(spacing: 10) {
                    YellowVestButton(
                        isFr ? "Partager" : "Share with partner",
                        systemImage: "person.2.fill",
                        fullWidth: true
                    ) {
                        viewModel.showPartnerSync.toggle()
                        Task {
                            _ = await viewModel.createPartnerShareLink()
                        }
                    }
                }
            }
        }
    }
}
