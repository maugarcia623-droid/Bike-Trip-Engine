import SwiftUI
import CadenceCore
import CadenceDesignSystem

/// Dedicated floating Stamp Card presented over a dimmed backdrop when tapping any
/// inked stamp inside the flip-through Ride Passport booklet (matching Screen 3).
/// Supports live 3D drag/gyro tilt to inspect subtle gloss/foil sheen, 1-tap Share/Save,
/// discreet handoff to edit ink/note, and calm dismiss back to the open passport page.
public struct StampInspectOverlay: View {
    public let stamp: RidePassportStamp
    public let riderName: String
    public let passportNumber: String
    public let lang: CadenceLang
    public let onEdit: () -> Void
    public let onDismiss: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragOffset: CGSize = .zero
    @State private var isDragging: Bool = false
    @State private var gyroMonitor = StampGyroTiltMonitor()
    @State private var shimmerSweep: CGFloat = 0
    @State private var shareFileURL: URL?

    private var isFr: Bool { lang == .fr }

    public init(
        stamp: RidePassportStamp,
        riderName: String,
        passportNumber: String,
        lang: CadenceLang,
        onEdit: @escaping () -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.stamp = stamp
        self.riderName = riderName
        self.passportNumber = passportNumber
        self.lang = lang
        self.onEdit = onEdit
        self.onDismiss = onDismiss
    }

    private var effectiveLightTilt: CGPoint {
        if reduceMotion { return .zero }
        if isDragging {
            return CGPoint(
                x: max(-1.0, min(1.0, Double(dragOffset.width / 115.0))),
                y: max(-1.0, min(1.0, Double(dragOffset.height / 115.0)))
            )
        }
        return gyroMonitor.tilt
    }

    public var body: some View {
        let light = effectiveLightTilt
        let tiltX = reduceMotion ? 0 : max(-10.0, min(10.0, Double(-light.y * 10.0)))
        let tiltY = reduceMotion ? 0 : max(-10.0, min(10.0, Double(light.x * 10.0)))
        let sheenPos = max(0.05, min(0.95, 0.5 + Double(light.x) * 0.40 + Double(light.y) * 0.22 + Double(shimmerSweep) * 0.55))

        ZStack {
            // Soft full-screen dimming scrim (tap outside card to dismiss)
            Color.black.opacity(0.64)
                .ignoresSafeArea()
                .onTapGesture {
                    Task { @MainActor in CadenceHaptics.selection() }
                    onDismiss()
                }

            VStack(spacing: 18) {
                // Dedicated Floating Collectible Stamp Card
                VStack(spacing: 0) {
                    // Top Folio Header: RIDE PASSPORT CADENCE / MAU  |  CAD-2026-6578 [Edit]
                    HStack(alignment: .top, spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(isFr ? "CARNET DE ROUTE · CADENCE" : "RIDE PASSPORT · CADENCE")
                                .font(CadenceFonts.font(size: 9.5, weight: .heavy, voice: .rounded, relativeTo: .caption2))
                                .tracking(1.1)
                                .foregroundStyle(CadenceColors.inkMuted)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            Text(riderName.uppercased())
                                .font(CadenceFonts.font(size: 12.5, weight: .bold, voice: .rounded, relativeTo: .caption))
                                .tracking(0.6)
                                .foregroundStyle(CadenceColors.ink)
                                .lineLimit(1)
                        }

                        Spacer(minLength: 6)

                        HStack(spacing: 8) {
                            Text(passportNumber)
                                .font(CadenceFonts.font(size: 10, weight: .bold, voice: .rounded, relativeTo: .caption2, tabular: true))
                                .foregroundStyle(CadenceColors.inkMuted)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)

                            Button {
                                Task { @MainActor in CadenceHaptics.selection() }
                                onEdit()
                            } label: {
                                CadenceKeylineIcon(.slidersHorizontal, size: 13)
                                    .foregroundStyle(CadenceColors.inkSecondary)
                                    .frame(width: 30, height: 30)
                                    .background(CadenceColors.pod)
                                    .clipShape(Circle())
                            }
                            .buttonStyle(CadencePressScaleButtonStyle())
                            .accessibilityLabel(isFr ? "Modifier ce tampon" : "Edit stamp")
                        }
                    }
                    .padding(.bottom, 12)

                    // Center Hero Interactive Vibrant Metric Stamp (aspect-fit stage)
                    VintageStampArtworkView(
                        stamp: stamp,
                        isGhost: false,
                        lang: lang,
                        applyNaturalTilt: true,
                        lightTilt: light,
                        shimmerSweep: shimmerSweep
                    )
                    .frame(maxWidth: 262, maxHeight: 204)
                    .frame(height: 210)
                    .padding(.vertical, 6)

                    // Ride Title, Optional Mood Chip & User Memory Note
                    VStack(spacing: 7) {
                        Text(stamp.tripName)
                            .font(CadenceFonts.font(size: 18, weight: .bold, voice: .rounded, relativeTo: .headline))
                            .foregroundStyle(CadenceColors.ink)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)

                        if let mood = stamp.metadata.mood {
                            HStack(spacing: 5) {
                                CadenceKeylineIcon(mood.keylineIcon, size: 12)
                                Text(mood.label(lang: lang))
                                    .font(CadenceFonts.font(size: 11.5, weight: .semibold, voice: .rounded, relativeTo: .caption))
                            }
                            .foregroundStyle(stamp.metadata.ink.color)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 4)
                            .background(stamp.metadata.ink.softWash)
                            .clipShape(Capsule())
                        }

                        let trimmedNote = stamp.metadata.note.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmedNote.isEmpty {
                            Text("“\(trimmedNote)”")
                                .font(CadenceFonts.font(size: 13, weight: .regular, voice: .sharp, relativeTo: .subheadline))
                                .italic()
                                .foregroundStyle(CadenceColors.inkSecondary)
                                .multilineTextAlignment(.center)
                                .lineLimit(3)
                                .padding(.horizontal, 8)
                        }
                    }
                    .padding(.top, 4)
                    .padding(.bottom, 18)

                    // 3-Column Metrics Strip (DISTANCE · CLIMB · CROISSANTS)
                    HStack(spacing: 8) {
                        metricColumn(
                            label: isFr ? "DISTANCE" : "DISTANCE",
                            value: stamp.formattedDistance
                        )
                        metricColumn(
                            label: isFr ? "DÉNIVELÉ" : "CLIMB",
                            value: "+\(stamp.elevationGainM) m"
                        )
                        metricColumn(
                            label: "CROISSANTS",
                            value: stamp.formattedCroissants,
                            icon: .croissant
                        )
                    }
                    .padding(.vertical, 12)
                    .padding(.horizontal, 8)
                    .background(CadenceColors.pod.opacity(0.65))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                    if let scale = stamp.elevationScaleLabel {
                        Text(scale)
                            .font(CadenceFonts.font(size: 11, weight: .medium, voice: .sharp, relativeTo: .caption2))
                            .foregroundStyle(CadenceColors.inkMuted)
                            .padding(.top, 10)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 20)
                .padding(.bottom, 20)
                .frame(maxWidth: 336)
                .background(PassportPaperPalette.pageBackground)
                .overlay {
                    if stamp.metadata.finish != .matte {
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: max(0, sheenPos - 0.28)),
                                .init(color: Color.white.opacity(0.05), location: sheenPos),
                                .init(color: .clear, location: min(1, sheenPos + 0.28)),
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        .allowsHitTesting(false)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(
                            PassportPaperPalette.pageRule,
                            style: StrokeStyle(lineWidth: 1, dash: [4, 4])
                        )
                        .padding(7)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .strokeBorder(PassportPaperPalette.pageRule, lineWidth: 1)
                )
                .shadow(
                    color: .black.opacity(0.32),
                    radius: 28,
                    x: CGFloat(-light.x * 10),
                    y: CGFloat(14 - light.y * 8)
                )
                .rotation3DEffect(.degrees(tiltX), axis: (x: 1, y: 0, z: 0), perspective: 0.55)
                .rotation3DEffect(.degrees(tiltY), axis: (x: 0, y: 1, z: 0), perspective: 0.55)
                .gesture(
                    DragGesture(minimumDistance: 2)
                        .onChanged { value in
                            isDragging = true
                            dragOffset = value.translation
                        }
                        .onEnded { _ in
                            withAnimation(CadenceMotion.momentumSpring) {
                                dragOffset = .zero
                                isDragging = false
                            }
                        }
                )

                // Floating Bottom Action Pill Pair: [Share / Save] (Volt) + [Done] (Neutral)
                HStack(spacing: 12) {
                    if let url = shareFileURL {
                        ShareLink(
                            item: url,
                            preview: SharePreview(stamp.tripName)
                        ) {
                            HStack(spacing: 7) {
                                CadenceKeylineIcon(.shareNetwork, size: 14)
                                Text(isFr ? "Partager" : "Save & Share")
                                    .font(CadenceFonts.font(size: 14, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                            }
                            .foregroundStyle(CadenceColors.hex("#111111"))
                            .padding(.horizontal, 22)
                            .frame(height: 46)
                            .background(CadenceColors.volt)
                            .clipShape(Capsule())
                            .shadow(color: .black.opacity(0.22), radius: 10, x: 0, y: 4)
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())
                    }

                    Button {
                        Task { @MainActor in CadenceHaptics.selection() }
                        onDismiss()
                    } label: {
                        Text(isFr ? "Fermer" : "Done")
                            .font(CadenceFonts.font(size: 14, weight: .semibold, voice: .rounded, relativeTo: .subheadline))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 26)
                            .frame(height: 46)
                            .background(CadenceColors.hex("#2C2C30"))
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
                            )
                            .shadow(color: .black.opacity(0.24), radius: 10, x: 0, y: 4)
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                }
            }
            .padding(.horizontal, 20)
        }
        .onAppear {
            renderShareableCard()
            if !reduceMotion {
                gyroMonitor.start()
                if stamp.metadata.finish != .matte {
                    shimmerSweep = -0.80
                    withAnimation(.easeInOut(duration: 0.72)) {
                        shimmerSweep = 0.80
                    }
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 720_000_000)
                        withAnimation(.easeOut(duration: 0.32)) {
                            shimmerSweep = 0
                        }
                    }
                }
            }
        }
        .onDisappear {
            gyroMonitor.stop()
        }
    }

    private func metricColumn(label: String, value: String, icon: CadenceIconName? = nil) -> some View {
        VStack(spacing: 3) {
            Text(label)
                .font(CadenceFonts.font(size: 9, weight: .bold, voice: .rounded, relativeTo: .caption2))
                .tracking(0.8)
                .foregroundStyle(CadenceColors.inkMuted)
            HStack(spacing: 4) {
                if let icon {
                    CadenceKeylineIcon(icon, size: 12)
                        .foregroundStyle(CadenceColors.inkSecondary)
                }
                Text(value)
                    .font(CadenceFonts.font(size: 14.5, weight: .bold, voice: .rounded, relativeTo: .subheadline, tabular: true))
                    .foregroundStyle(CadenceColors.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func renderShareableCard() {
        shareFileURL = StampPostcardRenderer.writeTemporaryPNG(
            stamp: stamp,
            style: stamp.metadata.style,
            ink: stamp.metadata.ink,
            finish: stamp.metadata.finish,
            note: stamp.metadata.note,
            mood: stamp.metadata.mood,
            riderName: riderName,
            passportNumber: passportNumber,
            lang: lang
        )
    }
}
