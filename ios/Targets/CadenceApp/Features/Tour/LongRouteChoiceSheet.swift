import SwiftUI
import CadenceCore
import CadenceDesignSystem

/// Prompt shown after importing a long route (>= 180 km), matching `LongRouteChoiceModal.tsx`.
public struct LongRouteChoiceSheet: View {
    @Environment(CadenceAppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    public let trip: TripProfile
    public let onCutForMe: (Int) -> Void
    public let onFineTune: () -> Void
    public let onKeepSingleDay: () -> Void

    public init(
        trip: TripProfile,
        onCutForMe: @escaping (Int) -> Void,
        onFineTune: @escaping () -> Void,
        onKeepSingleDay: @escaping () -> Void
    ) {
        self.trip = trip
        self.onCutForMe = onCutForMe
        self.onFineTune = onFineTune
        self.onKeepSingleDay = onKeepSingleDay
    }

    private var isFr: Bool { appState.lang == .fr }

    public var body: some View {
        let distKm = Int((trip.route.distanceKm).rounded())
        let elevM = Int((trip.route.elevationGainM ?? 0).rounded())
        let suggestedDays = GpxSlicerEngine.suggestDayCount(
            totalDistanceKm: trip.route.distanceKm,
            totalElevationGainM: Double(elevM)
        )

        VStack(alignment: .leading, spacing: 16) {
            // Header
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(CadenceColors.volt)
                        .frame(width: 42, height: 42)
                    CadenceKeylineIcon(.map, size: 20)
                        .foregroundStyle(Color(red: 17 / 255, green: 17 / 255, blue: 17 / 255))
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text("\(distKm) km")
                        if elevM > 0 {
                            Text("·")
                            Text("+\(elevM) m")
                        }
                    }
                    .cadenceFont(.caption, voice: .rounded)
                    .foregroundStyle(CadenceColors.inkMuted)

                    Text(trip.name.isEmpty ? (isFr ? "Long parcours détecté" : "Multi-day route detected") : trip.name)
                        .font(CadenceFonts.font(size: 18, weight: .bold, voice: .rounded, relativeTo: .headline))
                        .foregroundStyle(CadenceColors.ink)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
            }

            // Green confirmation badge
            let badgeTokens = CadenceChipTokens.tokens(for: LayeredTokenTheme.emerald)
            HStack(spacing: 6) {
                CadenceKeylineIcon(.circleCheck, size: 14)
                    .foregroundStyle(badgeTokens.primary)
                Text(isFr ? "Fichier lu avec succès · \(distKm) km importés" : "Route file read successfully · \(distKm) km loaded")
                    .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                    .foregroundStyle(badgeTokens.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(badgeTokens.surface)
            .clipShape(Capsule())

            Text(
                isFr
                    ? "Ce parcours ressemble à un voyage sur ~\(suggestedDays) jours. Comment souhaitez-vous le préparer ?"
                    : "This route looks like a ~\(suggestedDays)-day trip. How would you like to set it up?"
            )
            .cadenceFont(.body, voice: .sharp, tabular: false)
            .foregroundStyle(CadenceColors.inkSecondary)
            .fixedSize(horizontal: false, vertical: true)

            // Choice 1: Cut it for me -> Stage Slicer
            Button {
                Task { @MainActor in CadenceHaptics.impact(.medium) }
                onCutForMe(suggestedDays)
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(Color.black.opacity(0.10))
                            .frame(width: 36, height: 36)
                        CadenceKeylineIcon(.sparkles, size: 18)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(isFr ? "Découper pour moi" : "Cut it for me")
                            .font(CadenceFonts.font(size: 15, weight: .bold, voice: .rounded, relativeTo: .headline))
                        Text(
                            isFr
                                ? "Ouvre le découpeur sur \(suggestedDays) étapes équilibrées avec bivouacs et GPX par jour."
                                : "Jump straight into the slicer with \(suggestedDays) balanced days, sleep stops & per-day GPX."
                        )
                        .font(CadenceFonts.font(size: 12, weight: .regular, voice: .sharp, relativeTo: .caption))
                        .opacity(0.85)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    CadenceKeylineIcon(.arrowRight, size: 16)
                }
                .foregroundStyle(Color(red: 17 / 255, green: 17 / 255, blue: 17 / 255))
                .padding(14)
                .background(CadenceColors.volt)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(CadencePressScaleButtonStyle())

            // Choice 2: Let me fine-tune -> Configurator
            Button {
                Task { @MainActor in CadenceHaptics.selection() }
                onFineTune()
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(CadenceColors.pod)
                            .frame(width: 36, height: 36)
                        CadenceKeylineIcon(.slidersHorizontal, size: 17)
                            .foregroundStyle(CadenceColors.ink)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(isFr ? "Me laisser ajuster" : "Let me fine-tune")
                            .font(CadenceFonts.font(size: 15, weight: .bold, voice: .rounded, relativeTo: .headline))
                            .foregroundStyle(CadenceColors.ink)
                        Text(
                            isFr
                                ? "Ouvre les réglages du trajet (vélo, allure, dates) avec accès direct au découpeur."
                                : "Open Trip Setup to tweak bike, pace, or dates — with a 1-click button to slice later."
                        )
                        .font(CadenceFonts.font(size: 12, weight: .regular, voice: .sharp, relativeTo: .caption))
                        .foregroundStyle(CadenceColors.inkSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    CadenceKeylineIcon(.arrowRight, size: 16)
                        .foregroundStyle(CadenceColors.inkMuted)
                }
                .padding(14)
                .background(CadenceColors.card)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(CadenceColors.ink.opacity(0.08), lineWidth: 1)
                )
            }
            .buttonStyle(CadencePressScaleButtonStyle())

            Divider()

            Button {
                Task { @MainActor in CadenceHaptics.selection() }
                onKeepSingleDay()
                dismiss()
            } label: {
                Text(isFr ? "Garder sur 1 seul jour (vue trajet)" : "Keep as 1 day & open ride plan")
                    .font(CadenceFonts.font(size: 13, weight: .semibold, voice: .rounded, relativeTo: .caption))
                    .foregroundStyle(CadenceColors.inkMuted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CadenceColors.canvas)
        .presentationDetents([.fraction(0.64), .large])
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(true)
    }
}
