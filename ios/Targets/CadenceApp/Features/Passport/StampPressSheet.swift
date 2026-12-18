import SwiftUI
import CoreMotion
import CadenceCore
import CadenceDesignSystem

// MARK: - Subtle Device Tilt Sensor (iPhone Gyroscope / Gravity)

@MainActor
@Observable
final class StampGyroTiltMonitor {
    var tilt: CGPoint = .zero

    private let manager = CMMotionManager()
    private var baselineX: Double?
    private var baselineY: Double?
    private var isRunning = false

    func start() {
        guard !isRunning, manager.isDeviceMotionAvailable else { return }
        isRunning = true
        baselineX = nil
        baselineY = nil
        manager.deviceMotionUpdateInterval = 1.0 / 30.0
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self, let gravity = motion?.gravity else { return }
            MainActor.assumeIsolated {
                if self.baselineX == nil {
                    self.baselineX = gravity.x
                    self.baselineY = gravity.y
                }
                let dx = ((gravity.x - (self.baselineX ?? 0)) * 2.4).clamped(to: -1.0...1.0)
                let dy = ((gravity.y - (self.baselineY ?? 0)) * 2.4).clamped(to: -1.0...1.0)
                // Gentle low-pass smoothing so foil glides like liquid metal, never jitters
                let alpha = 0.22
                let nextX = Double(self.tilt.x) * (1 - alpha) + dx * alpha
                let nextY = Double(self.tilt.y) * (1 - alpha) + dy * alpha
                self.tilt = CGPoint(x: nextX, y: nextY)
            }
        }
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        manager.stopDeviceMotionUpdates()
        tilt = .zero
    }
}

/// Interactive Ink & Press Studio where a rider picks a vintage stamp shape,
/// chooses an ink pad, jots down a 1-line ride memory, and physically presses
/// the stamp onto their Cadence Ride Passport page.
public struct StampPressSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(CadenceAppState.self) private var appState

    public let trip: TripProfile
    public let initialStamp: RidePassportStamp
    public let passportNumber: String
    public let riderName: String
    public let onOpenRidePlan: (() -> Void)?

    @State private var selectedStyle: PassportStampStyle
    @State private var selectedInk: PassportInkColor
    @State private var hasManuallyPickedPalette: Bool
    @State private var selectedFinish: PassportInkFinish
    @State private var memoryNote: String
    @State private var selectedMood: PassportRideMood?
    @State private var stampedDate: Date
    @State private var isCurrentlyStamped: Bool

    // Tactile Press, 3D Tilt Inspection & Specular Sweep state
    @State private var dragOffset: CGSize = .zero
    @State private var isDraggingPage: Bool = false
    @State private var gyroMonitor = StampGyroTiltMonitor()
    @State private var shimmerSweep: CGFloat = 0.0
    @State private var stampScale: CGFloat = 1.0
    @State private var inkBloomScale: CGFloat = 0.65
    @State private var inkBloomOpacity: Double = 0.0
    @State private var justPressedConfirmation: Bool = false
    @State private var shareFileURL: URL?
    @State private var showRemoveAlert: Bool = false

    private var isFr: Bool { appState.lang == .fr }

    public init(
        trip: TripProfile,
        stamp: RidePassportStamp,
        passportNumber: String,
        riderName: String,
        onOpenRidePlan: (() -> Void)? = nil
    ) {
        self.trip = trip
        self.initialStamp = stamp
        self.passportNumber = passportNumber
        self.riderName = riderName
        self.onOpenRidePlan = onOpenRidePlan

        _selectedStyle = State(initialValue: stamp.metadata.style)
        _selectedInk = State(initialValue: stamp.metadata.ink)
        _hasManuallyPickedPalette = State(
            initialValue: stamp.isStamped && stamp.metadata.ink != stamp.metadata.style.signaturePalette
        )
        _selectedFinish = State(initialValue: stamp.metadata.finish)
        _memoryNote = State(initialValue: stamp.metadata.note)
        _selectedMood = State(initialValue: stamp.metadata.mood)
        _isCurrentlyStamped = State(initialValue: stamp.isStamped)

        let parsedDate: Date = {
            let fmt = DateFormatter()
            fmt.calendar = Calendar(identifier: .gregorian)
            fmt.locale = Locale(identifier: "en_US_POSIX")
            fmt.dateFormat = "yyyy-MM-dd"
            return fmt.date(from: String(stamp.rawDateISO.prefix(10))) ?? Date()
        }()
        _stampedDate = State(initialValue: parsedDate)
    }

    private var previewStamp: RidePassportStamp {
        let iso = RidePassportEngine.isoDayString(stampedDate)
        let previewMeta = PassportStampMetadata(
            isStamped: true,
            stampedDate: iso,
            style: selectedStyle,
            ink: selectedInk,
            finish: selectedFinish,
            note: memoryNote,
            mood: selectedMood
        )
        let previewTrip = RidePassportEngine.applying(previewMeta, to: trip)
        return RidePassportEngine.buildStamp(
            for: previewTrip,
            riderSpecs: appState.riderSpecs,
            lang: appState.lang
        )
    }

    /// Unified normalized light/tilt vector (`-1...1`) driven 1:1 by finger drag or real iPhone tilt.
    private var effectiveLightTilt: CGPoint {
        if reduceMotion { return .zero }
        if isDraggingPage {
            return CGPoint(
                x: Double(dragOffset.width / 110.0).clamped(to: -1.0...1.0),
                y: Double(dragOffset.height / 110.0).clamped(to: -1.0...1.0)
            )
        }
        return gyroMonitor.tilt
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    interactivePassportPagePreview
                    styleSelectorSection
                    inkPadSelectorSection
                    memoryAndMoodSection
                    rideFactsFooter
                    actionButtonsSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 32)
            }
            .background(CadenceColors.canvas)
            .navigationTitle(
                isCurrentlyStamped
                    ? (isFr ? "Tampon de sortie" : "Ride Stamp")
                    : (isFr ? "Tamponner cette sortie" : "Stamp This Ride")
            )
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(isFr ? "Fermer" : "Done") {
                        dismiss()
                    }
                    .font(CadenceFonts.font(size: 14, weight: .semibold, voice: .rounded, relativeTo: .callout))
                }
            }
            .task(id: shareRenderKey) {
                if isCurrentlyStamped {
                    regenerateSharePostcard()
                }
            }
            .onAppear {
                if !reduceMotion {
                    gyroMonitor.start()
                    if selectedFinish != .matte {
                        triggerShimmerSweep()
                    }
                }
            }
            .onDisappear {
                gyroMonitor.stop()
            }
            .alert(
                isFr ? "Retirer ce tampon ?" : "Remove this stamp?",
                isPresented: $showRemoveAlert
            ) {
                Button(isFr ? "Retirer" : "Remove", role: .destructive) {
                    removeStampFromTrip()
                }
                Button(isFr ? "Annuler" : "Cancel", role: .cancel) {}
            } message: {
                Text(
                    isFr
                        ? "Ta sortie reste enregistrée dans Cadence, seule l’encre du carnet est effacée."
                        : "Your ride stays saved in Cadence — this only clears its stamp from your passport."
                )
            }
        }
    }

    private var shareRenderKey: String {
        "\(selectedStyle.rawValue)|\(selectedInk.rawValue)|\(selectedFinish.rawValue)|\(memoryNote)|\(selectedMood?.rawValue ?? "")|\(RidePassportEngine.isoDayString(stampedDate))|\(isCurrentlyStamped)"
    }

    // MARK: - 1. Interactive 3D-Tilt Passport Page Preview

    private var interactivePassportPagePreview: some View {
        let light = effectiveLightTilt
        let tiltX = reduceMotion ? 0 : Double(-light.y * 10.5).clamped(to: -11...11)
        let tiltY = reduceMotion ? 0 : Double(light.x * 10.5).clamped(to: -11...11)
        let sheenPos = max(0.05, min(0.95, 0.5 + Double(light.x) * 0.42 + Double(light.y) * 0.22 + Double(shimmerSweep) * 0.6))

        return VStack(spacing: 12) {
            ZStack {
                // Tactile cotton passport page with subtle stitched dashed inner border
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(PassportPaperPalette.pageBackground)
                    .overlay {
                        // Whisper-subtle physical paper sheen moving opposite the tilt
                        if selectedFinish != .matte {
                            LinearGradient(
                                stops: [
                                    .init(color: .clear, location: max(0, sheenPos - 0.30)),
                                    .init(
                                        color: selectedFinish == .holographic
                                            ? CadenceColors.hex("#B8F6FF").opacity(0.03)
                                            : Color.white.opacity(0.025),
                                        location: max(0, sheenPos - 0.10)
                                    ),
                                    .init(
                                        color: Color.white.opacity(selectedFinish == .holographic ? 0.06 : 0.045),
                                        location: sheenPos
                                    ),
                                    .init(
                                        color: selectedFinish == .holographic
                                            ? CadenceColors.hex("#FFC2EC").opacity(0.03)
                                            : Color.white.opacity(0.02),
                                        location: min(1, sheenPos + 0.10)
                                    ),
                                    .init(color: .clear, location: min(1, sheenPos + 0.30)),
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                            .allowsHitTesting(false)
                        }
                    }
                    .overlay(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(
                                PassportPaperPalette.pageRule,
                                style: StrokeStyle(lineWidth: 1, dash: [4, 4])
                            )
                            .padding(8)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .strokeBorder(PassportPaperPalette.pageRule, lineWidth: 1)
                    )
                    .shadow(
                        color: .black.opacity(0.10),
                        radius: 18,
                        x: CGFloat(-light.x * 8),
                        y: CGFloat(8 - light.y * 6)
                    )

                VStack(spacing: 10) {
                    // Subtle page folio strip
                    HStack {
                        Text(previewStamp.serialCode)
                            .font(CadenceFonts.font(size: 10.5, weight: .bold, voice: .rounded, relativeTo: .caption2, tabular: true))
                            .foregroundStyle(CadenceColors.inkMuted)
                        Spacer()
                        HStack(spacing: 5) {
                            if selectedFinish != .matte {
                                Text(selectedFinish.label(lang: appState.lang).uppercased())
                                    .font(CadenceFonts.font(size: 9.5, weight: .heavy, voice: .rounded, relativeTo: .caption2))
                                    .tracking(0.7)
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                                    .foregroundStyle(selectedInk.color)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(selectedInk.softWash)
                                    .clipShape(Capsule())
                            }
                            Text(
                                isCurrentlyStamped
                                    ? (isFr ? "TAMPONNÉ" : "STAMPED")
                                    : (isFr ? "APERÇU" : "PREVIEW")
                            )
                            .font(CadenceFonts.font(size: 9.5, weight: .heavy, voice: .rounded, relativeTo: .caption2))
                            .tracking(0.8)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .foregroundStyle(isCurrentlyStamped ? selectedInk.color : CadenceColors.inkMuted)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(isCurrentlyStamped ? selectedInk.softWash : CadenceColors.pod)
                            .clipShape(Capsule())
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 16)

                    // Center stamp with ink-bloom press ring & stable aspect-fit stage
                    ZStack {
                        Circle()
                            .strokeBorder(selectedInk.surfaceDefault.opacity(inkBloomOpacity), lineWidth: 3)
                            .frame(width: 215, height: 215)
                            .scaleEffect(inkBloomScale)
                            .allowsHitTesting(false)

                        VintageStampArtworkView(
                            stamp: previewStamp,
                            styleOverride: selectedStyle,
                            inkOverride: selectedInk,
                            finishOverride: selectedFinish,
                            isGhost: false,
                            lang: appState.lang,
                            applyNaturalTilt: true,
                            lightTilt: light,
                            shimmerSweep: shimmerSweep
                        )
                        .frame(maxWidth: 266, maxHeight: 204)
                        .scaleEffect(stampScale)
                    }
                    .frame(height: 214)
                    .padding(.vertical, 4)

                    // Ride name & date beneath the stamp
                    VStack(spacing: 3) {
                        Text(previewStamp.tripName)
                            .font(CadenceFonts.font(size: 16, weight: .bold, voice: .rounded, relativeTo: .headline))
                            .foregroundStyle(CadenceColors.ink)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)

                        if !memoryNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Text("“\(memoryNote.trimmingCharacters(in: .whitespacesAndNewlines))”")
                                .font(CadenceFonts.font(size: 12.5, weight: .regular, voice: .sharp, relativeTo: .caption))
                                .italic()
                                .foregroundStyle(CadenceColors.inkSecondary)
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 18)
                }
            }
            .rotation3DEffect(.degrees(tiltX), axis: (x: 1, y: 0, z: 0), perspective: 0.55)
            .rotation3DEffect(.degrees(tiltY), axis: (x: 0, y: 1, z: 0), perspective: 0.55)
            .gesture(
                DragGesture(minimumDistance: 2)
                    .onChanged { value in
                        isDraggingPage = true
                        dragOffset = value.translation
                    }
                    .onEnded { _ in
                        withAnimation(CadenceMotion.momentumSpring) {
                            dragOffset = .zero
                            isDraggingPage = false
                        }
                    }
            )

            Text(
                isFr
                    ? "Glisse ou incline ton iPhone pour voir l’encre briller"
                    : "Drag or tilt your iPhone to catch the sheen on the ink"
            )
            .font(CadenceFonts.font(size: 11.5, weight: .regular, voice: .sharp, relativeTo: .caption2))
            .foregroundStyle(CadenceColors.inkMuted)
            .frame(maxWidth: .infinity, alignment: .center)
        }
    }

    // MARK: - 2. Stamp Style Picker

    private var styleSelectorSection: some View {
        ConcentricCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                Text(isFr ? "Forme du tampon" : "Stamp style")
                    .font(CadenceFonts.font(size: 14, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                    .foregroundStyle(CadenceColors.ink)

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(PassportStampStyle.allCases) { style in
                        let isSelected = selectedStyle == style
                        Button {
                            guard selectedStyle != style else { return }
                            Task { @MainActor in CadenceHaptics.selection() }
                            withAnimation(CadenceMotion.snappySpring) {
                                selectedStyle = style
                                if !hasManuallyPickedPalette {
                                    selectedInk = style.signaturePalette
                                }
                            }
                        } label: {
                            HStack(spacing: 8) {
                                CadenceKeylineIcon(style.keylineIcon, size: 15)
                                    .foregroundStyle(isSelected ? selectedInk.color : CadenceColors.inkSecondary)
                                Text(style.label(lang: appState.lang))
                                    .font(CadenceFonts.font(size: 13, weight: .semibold, voice: .rounded, relativeTo: .caption))
                                    .foregroundStyle(isSelected ? CadenceColors.ink : CadenceColors.inkSecondary)
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 12)
                            .frame(minHeight: 44)
                            .background(isSelected ? selectedInk.softWash : CadenceColors.pod)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(isSelected ? selectedInk.color : Color.clear, lineWidth: 1.5)
                            )
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())
                    }
                }
            }
        }
    }

    // MARK: - 3. Vibrant Brand Color Palette Swatches & Finish Picker

    private var inkPadSelectorSection: some View {
        ConcentricCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(isFr ? "Palette couleur" : "Color palette")
                        .font(CadenceFonts.font(size: 14, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                        .foregroundStyle(CadenceColors.ink)
                    Spacer()
                    Text(selectedInk.label(lang: appState.lang))
                        .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(selectedInk.color)
                }

                HStack(spacing: 0) {
                    ForEach(PassportInkColor.allCases) { ink in
                        let isSelected = selectedInk == ink
                        Button {
                            guard selectedInk != ink else { return }
                            Task { @MainActor in CadenceHaptics.impact(.light) }
                            withAnimation(CadenceMotion.snappySpring) {
                                selectedInk = ink
                                hasManuallyPickedPalette = (ink != selectedStyle.signaturePalette)
                            }
                        } label: {
                            ZStack {
                                Circle()
                                    .strokeBorder(isSelected ? ink.surfaceDarker : Color.clear, lineWidth: 2)
                                    .frame(width: 44, height: 44)

                                Circle()
                                    .fill(ink.surfaceDefault)
                                    .frame(width: isSelected ? 35 : 32, height: isSelected ? 35 : 32)
                                    .overlay(
                                        Circle()
                                            .strokeBorder(ink.surfaceDarker.opacity(0.22), lineWidth: 1)
                                    )

                                if isSelected {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(ink.surfaceDarker)
                                }
                            }
                            .frame(maxWidth: .infinity, minHeight: 46)
                            .contentShape(Circle())
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())
                        .accessibilityLabel(ink.label(lang: appState.lang))
                    }
                }

                // Surface Finish Switcher (Matte / Glossy / Holo Foil)
                VStack(alignment: .leading, spacing: 8) {
                    Text(isFr ? "Finition" : "Surface finish")
                        .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(CadenceColors.inkMuted)

                    CadenceSegmentedControl(
                        selection: $selectedFinish,
                        options: PassportInkFinish.allCases,
                        titleProvider: { finish in
                            finish.label(lang: appState.lang)
                        }
                    )
                    .onChange(of: selectedFinish) { _, newFinish in
                        if newFinish != .matte && !reduceMotion {
                            triggerShimmerSweep()
                        }
                    }
                }
                .padding(.top, 2)
            }
        }
    }

    // MARK: - 4. 1-Line Ride Memory, Vibe & Date

    private var memoryAndMoodSection: some View {
        ConcentricCard(padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(isFr ? "Souvenir de sortie" : "Ride memory")
                        .font(CadenceFonts.font(size: 14, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                        .foregroundStyle(CadenceColors.ink)
                    Spacer()
                    DatePicker(
                        "",
                        selection: $stampedDate,
                        displayedComponents: .date
                    )
                    .labelsHidden()
                    .datePickerStyle(.compact)
                    .tint(selectedInk.color)
                }

                TextField(
                    isFr
                        ? "Ex. Croissant chaud à Dampierre, vent de dos au retour..."
                        : "e.g. Warm almond croissant in Dampierre, tailwind home...",
                    text: $memoryNote,
                    axis: .vertical
                )
                .lineLimit(1...3)
                .font(CadenceFonts.font(size: 14, weight: .regular, voice: .sharp, relativeTo: .body))
                .foregroundStyle(CadenceColors.ink)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(CadenceColors.pod)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                VStack(alignment: .leading, spacing: 8) {
                    Text(isFr ? "Ambiance" : "Ride vibe")
                        .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(CadenceColors.inkMuted)

                    CadenceFlowLayout(spacing: 8, lineSpacing: 8) {
                        ForEach(PassportRideMood.allCases) { mood in
                            let isSelected = selectedMood == mood
                            Button {
                                Task { @MainActor in CadenceHaptics.selection() }
                                withAnimation(CadenceMotion.snappySpring) {
                                    selectedMood = isSelected ? nil : mood
                                }
                            } label: {
                                HStack(spacing: 6) {
                                    CadenceKeylineIcon(mood.keylineIcon, size: 14)
                                        .foregroundStyle(isSelected ? selectedInk.color : CadenceColors.inkSecondary)
                                    Text(mood.label(lang: appState.lang))
                                        .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                                        .foregroundStyle(isSelected ? selectedInk.color : CadenceColors.inkSecondary)
                                }
                                .padding(.horizontal, 11)
                                .frame(minHeight: 34)
                                .background(isSelected ? selectedInk.softWash : CadenceColors.pod)
                                .clipShape(Capsule())
                                .overlay(
                                    Capsule()
                                        .strokeBorder(isSelected ? selectedInk.color.opacity(0.8) : Color.clear, lineWidth: 1.2)
                                )
                            }
                            .buttonStyle(CadencePressScaleButtonStyle())
                        }
                    }
                }
            }
        }
    }

    // MARK: - 5. Quick Real-World Ride Facts Strip

    private var rideFactsFooter: some View {
        ConcentricPod(padding: 14) {
            HStack(spacing: 10) {
                factColumn(
                    label: isFr ? "Distance" : "Distance",
                    value: previewStamp.formattedDistance
                )
                Divider().frame(height: 28)
                factColumn(
                    label: isFr ? "Dénivelé" : "Climb",
                    value: "+\(previewStamp.elevationGainM) m",
                    footnote: previewStamp.elevationScaleLabel
                )
                Divider().frame(height: 28)
                factColumn(
                    label: "Croissants",
                    value: previewStamp.formattedCroissants,
                    icon: .croissant
                )
            }
        }
    }

    private func factColumn(
        label: String,
        value: String,
        footnote: String? = nil,
        icon: CadenceIconName? = nil
    ) -> some View {
        VStack(spacing: 2) {
            Text(label)
                .font(CadenceFonts.font(size: 10.5, weight: .medium, voice: .sharp, relativeTo: .caption2))
                .foregroundStyle(CadenceColors.inkMuted)
            HStack(spacing: 4) {
                if let icon {
                    CadenceKeylineIcon(icon, size: 13)
                        .foregroundStyle(CadenceColors.inkSecondary)
                }
                Text(value)
                    .font(CadenceFonts.font(size: 14, weight: .bold, voice: .rounded, relativeTo: .subheadline, tabular: true))
                    .foregroundStyle(CadenceColors.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            if let footnote {
                Text(footnote)
                    .font(CadenceFonts.font(size: 9.5, weight: .regular, voice: .sharp, relativeTo: .caption2))
                    .foregroundStyle(CadenceColors.inkMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - 6. Tactile Press Stamp & Share Actions

    private var actionButtonsSection: some View {
        VStack(spacing: 10) {
            Button {
                pressStampNow()
            } label: {
                HStack(spacing: 8) {
                    CadenceKeylineIcon(justPressedConfirmation ? .circleCheck : .sparkles, size: 16)
                    Text(primaryButtonTitle)
                        .font(CadenceFonts.font(size: 15.5, weight: .bold, voice: .rounded, relativeTo: .headline))
                }
                .foregroundStyle(CadenceColors.hex("#111111"))
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(justPressedConfirmation ? CadenceColors.voltLime : CadenceColors.volt)
                .clipShape(Capsule())
                .shadow(color: CadenceColors.volt.opacity(0.28), radius: 10, x: 0, y: 4)
            }
            .buttonStyle(CadencePressScaleButtonStyle(pressedScale: 0.96))

            HStack(spacing: 10) {
                if let url = shareFileURL, isCurrentlyStamped {
                    ShareLink(
                        item: url,
                        preview: SharePreview(
                            previewStamp.tripName,
                            image: Image(systemName: "seal.fill")
                        )
                    ) {
                        HStack(spacing: 6) {
                            CadenceKeylineIcon(.shareNetwork, size: 15)
                            Text(isFr ? "Partager le tampon" : "Share stamp card")
                                .font(CadenceFonts.font(size: 13.5, weight: .semibold, voice: .rounded, relativeTo: .subheadline))
                        }
                        .foregroundStyle(CadenceColors.ink)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(CadenceColors.card)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                }

                if let onOpenRidePlan {
                    Button {
                        Task { @MainActor in CadenceHaptics.selection() }
                        dismiss()
                        onOpenRidePlan()
                    } label: {
                        HStack(spacing: 6) {
                            CadenceKeylineIcon(.map, size: 15)
                            Text(isFr ? "Plan de sortie" : "Ride plan")
                                .font(CadenceFonts.font(size: 13.5, weight: .semibold, voice: .rounded, relativeTo: .subheadline))
                        }
                        .foregroundStyle(CadenceColors.ink)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(CadenceColors.card)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                }
            }

            if isCurrentlyStamped {
                Button(role: .destructive) {
                    showRemoveAlert = true
                } label: {
                    Text(isFr ? "Retirer ce tampon du carnet" : "Remove stamp from passport")
                        .font(CadenceFonts.font(size: 12.5, weight: .semibold, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(CadenceColors.beaconRed)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var primaryButtonTitle: String {
        if justPressedConfirmation {
            return isFr ? "Tamponné dans le carnet !" : "Stamped in your passport!"
        }
        if isCurrentlyStamped {
            return isFr ? "Mettre à jour le tampon" : "Update stamp"
        }
        return isFr ? "Encrer et tamponner" : "Ink & Press Stamp"
    }

    // MARK: - Actions & Physical Press Choreography

    private func pressStampNow() {
        let iso = RidePassportEngine.isoDayString(stampedDate)
        let metadata = PassportStampMetadata(
            isStamped: true,
            stampedDate: iso,
            style: selectedStyle,
            ink: selectedInk,
            finish: selectedFinish,
            note: memoryNote.trimmingCharacters(in: .whitespacesAndNewlines),
            mood: selectedMood
        )
        let updatedTrip = RidePassportEngine.applying(metadata, to: trip)

        // Tactile lift → rubber thud → ink bloom choreography
        if reduceMotion {
            CadenceHaptics.success()
            isCurrentlyStamped = true
            justPressedConfirmation = true
        } else {
            CadenceHaptics.impact(.medium)
            withAnimation(.spring(response: 0.16, dampingFraction: 0.85)) {
                stampScale = 1.16
            }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 120_000_000)
                CadenceHaptics.impact(.rigid)
                withAnimation(.spring(response: 0.24, dampingFraction: 0.62)) {
                    stampScale = 0.94
                    isCurrentlyStamped = true
                    inkBloomScale = 0.72
                    inkBloomOpacity = 0.55
                }
                withAnimation(.easeOut(duration: 0.48)) {
                    inkBloomScale = 1.28
                    inkBloomOpacity = 0.0
                }
                try? await Task.sleep(nanoseconds: 140_000_000)
                CadenceHaptics.success()
                withAnimation(CadenceMotion.momentumSpring) {
                    stampScale = 1.0
                    justPressedConfirmation = true
                }
                if selectedFinish != .matte {
                    triggerShimmerSweep()
                }
            }
        }

        Task {
            await appState.saveTrip(updatedTrip)
            regenerateSharePostcard()
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            withAnimation(CadenceMotion.standardSpring) {
                justPressedConfirmation = false
            }
        }
    }

    private func removeStampFromTrip() {
        let metadata = PassportStampMetadata(
            isStamped: false,
            stampedDate: nil,
            style: selectedStyle,
            ink: selectedInk,
            finish: selectedFinish,
            note: "",
            mood: nil
        )
        let updatedTrip = RidePassportEngine.applying(metadata, to: trip)
        Task {
            CadenceHaptics.warning()
            await appState.saveTrip(updatedTrip)
            dismiss()
        }
    }

    private func regenerateSharePostcard() {
        shareFileURL = StampPostcardRenderer.writeTemporaryPNG(
            stamp: previewStamp,
            style: selectedStyle,
            ink: selectedInk,
            finish: selectedFinish,
            note: memoryNote,
            mood: selectedMood,
            riderName: riderName,
            passportNumber: passportNumber,
            lang: appState.lang
        )
    }

    /// Runs a single smooth specular sheen sweep across the inked stamp when switching to Glossy or Holo Foil.
    private func triggerShimmerSweep() {
        shimmerSweep = -0.85
        withAnimation(.easeInOut(duration: 0.78)) {
            shimmerSweep = 0.85
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 780_000_000)
            withAnimation(.easeOut(duration: 0.36)) {
                shimmerSweep = 0.0
            }
        }
    }
}

private extension Double {
    func clamped(to range: ClosedRange<Double>) -> Double {
        min(range.upperBound, max(range.lowerBound, self))
    }
}
