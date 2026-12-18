import SwiftUI
import CadenceCore
import CadenceDesignSystem

public struct PartnerSyncCardView: View {
    @Environment(CadenceAppState.self) private var appState
    @Bindable var viewModel: RidePlanViewModel
    @State private var partnerPaceKmH: Double = 23.0

    private var isFr: Bool { viewModel.lang == .fr }

    public var body: some View {
        let senderSpeed = max(10.0, viewModel.physics.effectiveSpeedKmH)
        let senderHours = viewModel.trip.route.distanceKm / senderSpeed
        let partnerHours = viewModel.trip.route.distanceKm / max(10.0, partnerPaceKmH)
        let deltaMinutes = Int(((partnerHours - senderHours) * 60.0).rounded())

        CadenceCard(
            title: isFr ? "Synchronisation partenaire" : "Partner sync check",
            subtitle: isFr
                ? "Ajuste l'allure pour comparer les heures d'arrivée."
                : "Test a partner's pace to compare finish times.",
            icon: .users,
            iconTheme: .purple
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(isFr ? "Allure partenaire" : "Partner pace")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceColors.inkMuted)
                    Spacer()
                    Text(String(format: "%.1f km/h", partnerPaceKmH))
                        .cadenceFont(.sectionHeading)
                }
                PelotonSlider(value: $partnerPaceKmH, in: 14...38, step: 0.5, label: "Partner pace")

                MetricPillView(
                    label: isFr ? "Écart à l'arrivée" : "Arrival gap",
                    value: deltaMinutes == 0 ? "0" : (deltaMinutes > 0 ? "+\(deltaMinutes)" : "\(deltaMinutes)"),
                    unit: "min",
                    subValue: abs(deltaMinutes) <= 10
                        ? (isFr ? "Groupe compact" : "Tight group")
                        : (isFr ? "Regroupement conseillé" : "Plan regroup stops"),
                    variant: abs(deltaMinutes) <= 10 ? .lime : .amber
                )

                if let url = viewModel.shareCodeURL {
                    CopyMorphButton(
                        title: isFr ? "Copier le lien /p/" : "Copy /p/ link",
                        copiedTitle: isFr ? "Lien copié" : "Copied!",
                        textToCopy: url
                    )
                }

                CadenceSecondaryButton(
                    isFr ? "Créer une carte Story (9:16)" : "Create 9:16 Story Card",
                    systemImage: "photo.on.rectangle.angled",
                    compact: true,
                    fullWidth: true
                ) {
                    appState.activeTripId = viewModel.trip.id
                    appState.activeSheet = .shareStudio
                }
            }
        }
    }
}
