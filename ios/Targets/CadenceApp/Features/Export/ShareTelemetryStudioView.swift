import SwiftUI
import Photos
import UniformTypeIdentifiers
import CadenceCore
import CadenceServices
import CadenceDesignSystem

/// Native 9:16 Share Studio matching `src/components/ShareTelemetryModal.tsx`,
/// generating crisp 1080×1920 Peloton Flight Receipt & Transparent Photo Overlay PNGs.
public struct ShareTelemetryStudioView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(CadenceAppState.self) private var appState

    public let trip: TripProfile
    public let riderSpecs: RiderBikeSpecs
    public let lang: CadenceLang

    @State private var mode: ShareTelemetryCardMode = .solid
    @State private var renderedImage: UIImage?
    @State private var pngData: Data?
    @State private var shareFileURL: URL?
    @State private var isRendering = false
    @State private var showFullscreenPreview = false

    @State private var copiedImage = false
    @State private var savedToPhotos = false
    @State private var photoSaveMessage: String?

    @State private var isCreatingPlanLink = false
    @State private var copiedPlanLink = false
    @State private var planLinkError: String?

    private var isFr: Bool { lang == .fr }

    private var cardData: ShareTelemetryCardData {
        ShareTelemetryEngine.extract(trip: trip, riderSpecs: riderSpecs, lang: lang)
    }

    private var canOpenInstagramStories: Bool {
        guard let url = URL(string: "instagram-stories://share") else { return false }
        return UIApplication.shared.canOpenURL(url)
    }

    public init(
        trip: TripProfile,
        riderSpecs: RiderBikeSpecs,
        lang: CadenceLang = .en
    ) {
        self.trip = trip
        self.riderSpecs = riderSpecs
        self.lang = lang
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    previewSection
                    styleSwitcherSection
                    includedSummarySection
                    actionsSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 32)
            }
            .background(CadenceColors.canvas)
            .navigationTitle(isFr ? "Studio de partage" : "Share studio")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(isFr ? "Fermer" : "Done") {
                        dismiss()
                    }
                    .font(CadenceFonts.font(size: 14, weight: .semibold, voice: .rounded, relativeTo: .callout))
                }
            }
            .task(id: renderKey) {
                renderCard()
            }
            .fullScreenCover(isPresented: $showFullscreenPreview) {
                fullscreenPreviewOverlay
            }
        }
    }

    private var renderKey: String {
        "\(trip.id)|\(trip.name)|\(trip.route.distanceKm)|\(mode.rawValue)|\(lang.rawValue)"
    }

    // MARK: - 1. Live 9:16 Card Preview

    private var previewSection: some View {
        let yellowVest = CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest)
        return VStack(spacing: 10) {
            HStack(spacing: 8) {
                CadenceBadge("1080×1920 · 9:16", theme: .yellowVest, icon: .sparkles, size: .sm)
                Spacer()
                Text(
                    mode == .solid
                        ? (isFr ? "Fond pierre chaude" : "Warm stone card")
                        : (isFr ? "Fond transparent (PNG)" : "Transparent PNG overlay")
                )
                .font(CadenceFonts.font(size: 12, weight: .medium, voice: .sharp, relativeTo: .caption))
                .foregroundStyle(CadenceColors.inkMuted)
            }

            Button {
                Task { @MainActor in CadenceHaptics.selection() }
                if renderedImage != nil {
                    showFullscreenPreview = true
                }
            } label: {
                ZStack {
                    if mode == .transparent {
                        CheckerboardBackdrop()
                    } else {
                        CadenceColors.hex("#E5E3DD")
                    }

                    if let image = renderedImage {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .transition(.opacity)
                    } else {
                        VStack(spacing: 8) {
                            ProgressView()
                                .tint(CadenceColors.volt)
                            Text(isFr ? "Rendu 1080×1920…" : "Rendering 1080×1920…")
                                .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption))
                                .foregroundStyle(.white)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.black.opacity(0.65))
                    }

                    // Bottom-left mode watermark pill
                    VStack {
                        HStack {
                            Spacer()
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 30, height: 30)
                                .background(Color.black.opacity(0.75))
                                .clipShape(Circle())
                                .overlay(Circle().strokeBorder(Color.white.opacity(0.2), lineWidth: 1))
                        }
                        .padding(10)

                        Spacer()

                        HStack {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(mode == .solid ? CadenceColors.volt : CadenceColors.voltLime)
                                    .frame(width: 7, height: 7)
                                Text(
                                    mode == .solid
                                        ? (isFr ? "TICKET SORTIE" : "RIDE RECEIPT")
                                        : (isFr ? "STICKER PHOTO" : "PHOTO STICKER")
                                )
                                .font(CadenceFonts.font(size: 10, weight: .bold, voice: .rounded, relativeTo: .caption2))
                                .tracking(0.5)
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.black.opacity(0.82))
                            .clipShape(Capsule())
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.15), lineWidth: 1))
                            Spacer()
                        }
                        .padding(10)
                    }
                }
                .aspectRatio(9.0 / 16.0, contentMode: .fit)
                .frame(maxWidth: 255)
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .strokeBorder(
                            mode == .transparent
                                ? Color.white.opacity(0.2)
                                : yellowVest.selectedRing.opacity(0.25),
                            lineWidth: 1
                        )
                )
                .shadow(color: Color.black.opacity(0.18), radius: 22, x: 0, y: 12)
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity)
            .accessibilityLabel(isFr ? "Ouvrir l'aperçu en plein écran" : "Open full-resolution preview")
        }
    }

    // MARK: - 2. Card Style Switcher

    private var styleSwitcherSection: some View {
        ConcentricCard(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                Text(isFr ? "Style de la carte" : "Card style")
                    .font(CadenceFonts.font(size: 13, weight: .semibold, voice: .rounded, relativeTo: .subheadline))
                    .foregroundStyle(CadenceColors.inkSecondary)

                HStack(spacing: 10) {
                    styleCardOption(
                        targetMode: .solid,
                        icon: "doc.text.fill",
                        title: isFr ? "Ticket sortie" : "Ride receipt",
                        subtitle: isFr
                            ? "Prêt pour Stories & Strava sur fond pierre."
                            : "Story-ready card on warm tarmac canvas."
                    )

                    styleCardOption(
                        targetMode: .transparent,
                        icon: "square.stack.3d.up.fill",
                        title: isFr ? "Sticker photo" : "Photo overlay",
                        subtitle: isFr
                            ? "PNG transparent à poser sur ta photo."
                            : "Transparent PNG to layer over ride photos."
                    )
                }
            }
        }
    }

    private func styleCardOption(
        targetMode: ShareTelemetryCardMode,
        icon: String,
        title: String,
        subtitle: String
    ) -> some View {
        let isSelected = (mode == targetMode)
        let yellowVest = CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest)

        return Button {
            guard mode != targetMode else { return }
            Task { @MainActor in CadenceHaptics.selection() }
            withAnimation(CadenceMotion.snappySpring) {
                mode = targetMode
            }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: icon)
                        .font(.system(size: 13, weight: .semibold))
                    Text(title)
                        .font(CadenceFonts.font(size: 13, weight: .bold, voice: .rounded, relativeTo: .caption))
                        .lineLimit(1)
                    Spacer(minLength: 2)
                    if isSelected {
                        Circle()
                            .fill(yellowVest.dot)
                            .frame(width: 7, height: 7)
                    }
                }
                .foregroundStyle(isSelected ? yellowVest.primary : CadenceColors.ink)

                Text(subtitle)
                    .font(CadenceFonts.font(size: 11.5, weight: .regular, voice: .sharp, relativeTo: .caption2))
                    .foregroundStyle(isSelected ? yellowVest.primary.opacity(0.85) : CadenceColors.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 82, alignment: .topLeading)
            .background(isSelected ? yellowVest.surface : CadenceColors.pod)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(
                        isSelected ? yellowVest.selectedRing : CadenceColors.ink.opacity(0.08),
                        lineWidth: isSelected ? 1.5 : 1
                    )
            )
        }
        .buttonStyle(CadencePressScaleButtonStyle())
    }

    // MARK: - 3. Included Summary Grid

    private var includedSummarySection: some View {
        let data = cardData
        let yellowVest = CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest)

        return ConcentricCard(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(isFr ? "Résumé inclus" : "Included summary")
                        .font(CadenceFonts.font(size: 12.5, weight: .semibold, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(CadenceColors.inkSecondary)
                    Spacer()
                    Text(data.routeName.replacingOccurrences(of: "\n", with: " "))
                        .font(CadenceFonts.font(size: 12.5, weight: .bold, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(CadenceColors.ink)
                        .lineLimit(1)
                }

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    summaryTile(
                        label: isFr ? "Distance" : "Distance",
                        value: String(format: "%.1f km", data.distanceKm)
                    )
                    summaryTile(
                        label: isFr ? "Dénivelé" : "Elevation",
                        value: "+\(data.elevationGainM) m"
                    )
                    summaryTile(
                        label: isFr ? "Puissance moy." : "Avg power",
                        value: "\(data.avgPowerWatts) W",
                        valueColor: yellowVest.primary
                    )
                    summaryTile(
                        label: isFr ? "Effet du vent" : "Wind impact",
                        value: "\(data.signedWindTaxString) W",
                        valueColor: data.windTaxWatts > 0 ? yellowVest.primary : CadenceColors.beaconGreen
                    )
                    summaryTile(
                        label: isFr ? "Glucides" : "Carbs",
                        value: "\(data.carbBurnGramsPerHour) g/h"
                    )
                    summaryTile(
                        label: isFr ? "Travail total" : "Total work",
                        value: "\(data.totalWorkKj) kJ · \(data.powerZone.rawValue)"
                    )
                }
            }
        }
    }

    private func summaryTile(label: String, value: String, valueColor: Color = CadenceColors.ink) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label.uppercased())
                .font(CadenceFonts.font(size: 10, weight: .semibold, voice: .sharp, relativeTo: .caption2))
                .foregroundStyle(CadenceColors.inkMuted)
                .lineLimit(1)
            Text(value)
                .font(CadenceFonts.font(size: 14, weight: .bold, voice: .rounded, relativeTo: .subheadline, tabular: true))
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CadenceColors.pod)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    // MARK: - 4. Native iOS Export & Share Actions

    private var actionsSection: some View {
        let yellowVest = CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest)
        let sky = CadenceChipTokens.tokens(for: LayeredTokenTheme.sky)
        let data = cardData

        return VStack(spacing: 10) {
            // Primary Share Sheet CTA (ShareLink)
            if let shareFileURL {
                ShareLink(
                    item: shareFileURL,
                    subject: Text("\(data.routeName) · Cadence"),
                    message: Text(isFr ? "Ma carte de sortie Cadence (9:16)" : "My Cadence Ride Card (9:16)")
                ) {
                    HStack(spacing: 8) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 15, weight: .bold))
                        Text(isFr ? "Partager la carte (9:16)" : "Share Ride Card (9:16)")
                            .font(CadenceFonts.font(size: 14.5, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                    }
                    .foregroundStyle(CadenceColors.hex("#111111"))
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(CadenceColors.volt)
                    .clipShape(Capsule())
                    .overlay(Capsule().strokeBorder(yellowVest.selectedRing.opacity(0.75), lineWidth: 1))
                }
                .buttonStyle(CadencePressScaleButtonStyle())
            }

            // Direct Instagram Stories handoff (only shown when Instagram is installed)
            if canOpenInstagramStories {
                Button {
                    shareDirectlyToInstagramStories()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "camera.aperture")
                            .font(.system(size: 15, weight: .semibold))
                        Text(
                            mode == .transparent
                                ? (isFr ? "Coller en sticker dans Instagram Stories" : "Send Sticker to Instagram Stories")
                                : (isFr ? "Envoyer dans Instagram Stories" : "Send to Instagram Stories")
                        )
                        .font(CadenceFonts.font(size: 13.5, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                    }
                    .foregroundStyle(CadenceColors.inkInverse)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .background(CadenceColors.ink)
                    .clipShape(Capsule())
                }
                .buttonStyle(CadencePressScaleButtonStyle())
                .disabled(pngData == nil)
            }

            // Secondary row: Copy PNG (preserves alpha!) + Save to Photos
            HStack(spacing: 10) {
                Button {
                    copyPNGToPasteboard()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: copiedImage ? "checkmark.circle.fill" : "doc.on.doc")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(copiedImage ? CadenceColors.beaconGreen : CadenceColors.ink)
                        Text(
                            copiedImage
                                ? (isFr ? "Copiée !" : "Copied!")
                                : (isFr ? "Copier l'image" : "Copy Image")
                        )
                        .font(CadenceFonts.font(size: 13, weight: .semibold, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(copiedImage ? CadenceColors.beaconGreen : CadenceColors.ink)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(CadenceColors.card)
                    .clipShape(Capsule())
                    .overlay(Capsule().strokeBorder(CadenceColors.ink.opacity(0.08), lineWidth: 1))
                }
                .buttonStyle(CadencePressScaleButtonStyle())
                .disabled(pngData == nil)

                Button {
                    Task { await savePNGToPhotoLibrary() }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: savedToPhotos ? "checkmark.circle.fill" : "photo.badge.arrow.down")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(savedToPhotos ? CadenceColors.beaconGreen : CadenceColors.ink)
                        Text(
                            savedToPhotos
                                ? (isFr ? "Enregistrée !" : "Saved!")
                                : (isFr ? "Photos" : "Save to Photos")
                        )
                        .font(CadenceFonts.font(size: 13, weight: .semibold, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(savedToPhotos ? CadenceColors.beaconGreen : CadenceColors.ink)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(CadenceColors.card)
                    .clipShape(Capsule())
                    .overlay(Capsule().strokeBorder(CadenceColors.ink.opacity(0.08), lineWidth: 1))
                }
                .buttonStyle(CadencePressScaleButtonStyle())
                .disabled(pngData == nil)
            }

            if let photoSaveMessage {
                Text(photoSaveMessage)
                    .font(CadenceFonts.font(size: 12, weight: .medium, voice: .sharp, relativeTo: .caption))
                    .foregroundStyle(CadenceColors.inkSecondary)
                    .frame(maxWidth: .infinity, alignment: .center)
            }

            // Group Plan Link (/p/code) pill — matching web's Sky footer button
            Button {
                Task { await copyGroupPlanLink() }
            } label: {
                HStack(spacing: 7) {
                    if isCreatingPlanLink {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Image(systemName: copiedPlanLink ? "checkmark.circle.fill" : "paperplane.fill")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    Text(
                        copiedPlanLink
                            ? (isFr ? "Lien du plan groupe copié !" : "Group plan link copied!")
                            : (isFr
                                ? "Copier le lien du plan (\(trip.pinnedAmenities?.count ?? 0) arrêts · Départ \(data.leaveByHHMM ?? trip.departureTime ?? "08:00"))"
                                : "Copy Group Plan Link (\(trip.pinnedAmenities?.count ?? 0) stops · Leave \(data.leaveByHHMM ?? trip.departureTime ?? "08:00"))")
                    )
                    .font(CadenceFonts.font(size: 12.5, weight: .bold, voice: .rounded, relativeTo: .caption))
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
                }
                .foregroundStyle(copiedPlanLink ? CadenceColors.beaconGreen : sky.primary)
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(sky.surface)
                .clipShape(Capsule())
                .overlay(Capsule().strokeBorder(sky.selectedRing.opacity(0.65), lineWidth: 1))
            }
            .buttonStyle(CadencePressScaleButtonStyle())
            .disabled(isCreatingPlanLink)

            if let planLinkError {
                Text(planLinkError)
                    .font(CadenceFonts.font(size: 12, weight: .medium, voice: .sharp, relativeTo: .caption))
                    .foregroundStyle(CadenceColors.beaconRed)
            }
        }
    }

    // MARK: - Fullscreen Zoom Preview

    private var fullscreenPreviewOverlay: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()

            if let image = renderedImage {
                ZStack {
                    if mode == .transparent {
                        CheckerboardBackdrop()
                            .aspectRatio(9.0 / 16.0, contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    }
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                }
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            Button {
                showFullscreenPreview = false
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(Color.white.opacity(0.18))
                    .clipShape(Circle())
            }
            .padding(.top, 16)
            .padding(.trailing, 16)
        }
    }

    // MARK: - Render & Export Helpers

    private func renderCard() {
        isRendering = true
        let snapshot = cardData
        let currentMode = mode
        let currentLang = lang

        let img = ShareTelemetryCardRenderer.renderImage(data: snapshot, mode: currentMode, lang: currentLang)
        let data = img.pngData()

        let slug = trip.name
            .lowercased()
            .replacingOccurrences(of: " ", with: "-")
            .filter { $0.isLetter || $0.isNumber || $0 == "-" }
        let safeSlug = slug.isEmpty ? "cadence-ride" : slug
        let suffix = currentMode == .transparent ? "sticker" : "receipt"
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("cadence-\(safeSlug)-\(suffix).png")

        if let data {
            try? data.write(to: tempURL, options: .atomic)
            shareFileURL = tempURL
        }

        renderedImage = img
        pngData = data
        isRendering = false
    }

    private func copyPNGToPasteboard() {
        guard let pngData else { return }
        UIPasteboard.general.setData(pngData, forPasteboardType: UTType.png.identifier)
        let trackLang = lang.rawValue
        let modeName = mode == .transparent ? "transparent" : "solid"
        Task { await appState.analyticsService.track("share_card_exported", locale: trackLang, props: ["mode": modeName, "method": "clipboard"]) }
        Task { @MainActor in CadenceHaptics.success() }
        withAnimation(CadenceMotion.snappySpring) {
            copiedImage = true
        }
        Task {
            try? await Task.sleep(for: .seconds(2.2))
            withAnimation { copiedImage = false }
        }
    }

    private func shareDirectlyToInstagramStories() {
        guard let pngData, let url = URL(string: "instagram-stories://share") else { return }
        let pasteboardKey = mode == .transparent
            ? "com.instagram.sharedSticker.stickerImage"
            : "com.instagram.sharedSticker.backgroundImage"
        let items: [[String: Any]] = [
            [
                pasteboardKey: pngData,
                "com.instagram.sharedSticker.backgroundTopColor": "#111111",
                "com.instagram.sharedSticker.backgroundBottomColor": "#000000",
            ],
        ]
        let options: [UIPasteboard.OptionsKey: Any] = [
            .expirationDate: Date().addingTimeInterval(300),
        ]
        UIPasteboard.general.setItems(items, options: options)
        let trackLang = lang.rawValue
        let modeName = mode == .transparent ? "transparent" : "solid"
        Task { await appState.analyticsService.track("share_card_exported", locale: trackLang, props: ["mode": modeName, "method": "instagram_stories"]) }
        Task { @MainActor in CadenceHaptics.impact(.medium) }
        UIApplication.shared.open(url)
    }

    private func savePNGToPhotoLibrary() async {
        guard let pngData else { return }
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            photoSaveMessage = isFr
                ? "Autorise l'accès à Photos dans Réglages pour enregistrer la carte."
                : "Allow Photos access in Settings to save your ride card."
            return
        }

        do {
            try await PHPhotoLibrary.shared().performChanges {
                let request = PHAssetCreationRequest.forAsset()
                request.addResource(with: .photo, data: pngData, options: nil)
            }
            CadenceHaptics.success()
            let trackLang = lang.rawValue
            let modeName = mode == .transparent ? "transparent" : "solid"
            Task { await appState.analyticsService.track("share_card_exported", locale: trackLang, props: ["mode": modeName, "method": "photos"]) }
            photoSaveMessage = nil
            withAnimation(CadenceMotion.snappySpring) {
                savedToPhotos = true
            }
            try? await Task.sleep(for: .seconds(2.4))
            withAnimation { savedToPhotos = false }
        } catch {
            photoSaveMessage = isFr
                ? "Impossible d'enregistrer dans Photos."
                : "Could not save to Photos."
        }
    }

    private func copyGroupPlanLink() async {
        isCreatingPlanLink = true
        planLinkError = nil
        defer { isCreatingPlanLink = false }

        let activeBike = BikeSpecsCatalog.getActiveBike(riderSpecs)
        let data = cardData
        let sender = SenderBaseline(
            name: appState.userProfile.name ?? "Rider",
            riderWeightKg: riderSpecs.riderWeightKg,
            bikeWeightKg: activeBike.weightKg,
            luggageWeightKg: trip.physics.luggageWeightKg ?? trip.physics.gearWeightKg,
            cda: activeBike.cda,
            crr: activeBike.crr,
            ftpWatts: riderSpecs.ftpWatts,
            bikeName: activeBike.name,
            bikeCategory: activeBike.bikeCategory
        )
        let extras = PlanShareExtras(
            leaveByHHMM: data.leaveByHHMM ?? trip.departureTime ?? "08:00",
            arrivalHHMM: data.arrivalHHMM ?? trip.office.targetGateArrivalTime,
            goStatus: data.goStatus,
            senderBaseline: sender
        )
        let result = await appState.planShareService.createShortShareURL(trip: trip, extras: extras)
        UIPasteboard.general.string = result.url.absoluteString
        let trackLang = lang.rawValue
        Task { await appState.analyticsService.track("plan_link_shared", locale: trackLang, props: ["source": "share_studio"]) }
        CadenceHaptics.success()
        withAnimation(CadenceMotion.snappySpring) {
            copiedPlanLink = true
        }
        try? await Task.sleep(for: .seconds(2.4))
        withAnimation { copiedPlanLink = false }
    }
}

/// Crisp transparency checkerboard shown behind the preview in Transparent Sticker mode.
private struct CheckerboardBackdrop: View {
    var body: some View {
        Canvas { context, size in
            let tile: CGFloat = 14
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(red: 0.08, green: 0.085, blue: 0.095)))
            let light = Color(red: 0.13, green: 0.135, blue: 0.15)
            let cols = Int(ceil(size.width / tile))
            let rows = Int(ceil(size.height / tile))
            for r in 0..<rows {
                for c in 0..<cols where (r + c).isMultiple(of: 2) {
                    let rect = CGRect(x: CGFloat(c) * tile, y: CGFloat(r) * tile, width: tile, height: tile)
                    context.fill(Path(rect), with: .color(light))
                }
            }
        }
    }
}
