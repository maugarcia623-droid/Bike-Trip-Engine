import SwiftUI
import CadenceCore
import CadenceServices
import CadenceDesignSystem

public struct UnifiedExportSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(CadenceAppState.self) private var appState

    public let trip: TripProfile
    public let riderSpecs: RiderBikeSpecs
    public let amenities: [StageAmenity]
    public let lang: CadenceLang

    @State private var includeFuelingCues = true
    @State private var includeClimbCues = true
    @State private var fuelIntervalMinutes = 35
    @State private var fitURL: URL?
    @State private var fitInspection: FitBinaryInspection?
    @State private var gpxURL: URL?
    @State private var fullTourGpxURL: URL?
    @State private var tcxURL: URL?

    @State private var partnerLinkURL: String?
    @State private var isCreatingPartnerLink = false
    @State private var partnerLinkError: String?
    @State private var copiedLink = false

    @State private var pushingProvider: HeadUnitProvider?
    @State private var connectingProvider: HeadUnitProvider?
    @State private var headUnitFeedback: (provider: HeadUnitProvider, ok: Bool, message: String)?

    public init(
        trip: TripProfile,
        riderSpecs: RiderBikeSpecs,
        amenities: [StageAmenity],
        lang: CadenceLang = .en
    ) {
        self.trip = trip
        self.riderSpecs = riderSpecs
        self.amenities = amenities
        self.lang = lang
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    shareStudioSection
                    headUnitPushSection
                    fitSection
                    gpxTcxSection
                    partnerShareSection
                    printPdfSection
                }
                .padding(16)
            }
            .background(CadenceColors.canvas)
            .navigationTitle(lang == .fr ? "Exporter & Envoyer" : "Export & Print")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(lang == .fr ? "Fermer" : "Done") { dismiss() }
                }
            }
            .onAppear {
                rebuildExports()
            }
            .task {
                await appState.refreshHeadUnitStatuses()
            }
            .onChange(of: includeFuelingCues) { _, _ in rebuildFit() }
            .onChange(of: includeClimbCues) { _, _ in rebuildFit() }
            .onChange(of: fuelIntervalMinutes) { _, _ in rebuildFit() }
        }
    }

    // MARK: - Share Studio (9:16 Ride Card)

    private var shareStudioSection: some View {
        let isFr = lang == .fr
        let yellowVest = CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest)
        return CadenceCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: "sparkles.rectangle.stack.fill")
                        .foregroundStyle(yellowVest.primary)
                    Text(isFr ? "Studio de partage (9:16)" : "Share Studio (9:16 Story)")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(CadenceColors.ink)
                    Spacer()
                    Text("1080×1920")
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(CadenceColors.volt.opacity(0.35))
                        .foregroundStyle(CadenceColors.ink)
                        .clipShape(Capsule())
                }

                Text(
                    isFr
                        ? "Génère un ticket de sortie sur fond pierre chaude ou un sticker PNG transparent pour Instagram Stories & Strava."
                        : "Generate a warm-stone ride receipt or transparent PNG sticker ready for Instagram Stories & Strava."
                )
                .font(.caption)
                .foregroundStyle(CadenceColors.inkSecondary)

                Button {
                    Task { @MainActor in CadenceHaptics.impact(.light) }
                    appState.activeTripId = trip.id
                    appState.activeSheet = .shareStudio
                } label: {
                    Label(
                        isFr ? "Ouvrir le Studio de partage" : "Open Share Studio",
                        systemImage: "photo.on.rectangle.angled"
                    )
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(CadenceColors.hex("#111111"))
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(CadenceColors.volt)
                    .clipShape(Capsule())
                    .overlay(Capsule().strokeBorder(yellowVest.selectedRing.opacity(0.7), lineWidth: 1))
                }
                .buttonStyle(CadencePressScaleButtonStyle())
            }
        }
    }

    // MARK: - .FIT Course Section

    private var fitSection: some View {
        CadenceCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "waveform.path.ecg.rectangle")
                        .foregroundStyle(CadenceColors.beaconGreen)
                    Text("Garmin / Wahoo / Karoo (.FIT)")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(CadenceColors.ink)
                    Spacer()
                    Text("Up Ahead")
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(CadenceColors.volt.opacity(0.25))
                        .foregroundStyle(CadenceColors.ink)
                        .clipShape(Capsule())
                }

                Text("Embeds turn, climb, resupply, and carb/hydration reminders directly into your bike computer's Up Ahead screen.")
                    .font(.caption)
                    .foregroundStyle(CadenceColors.inkSecondary)

                HStack(spacing: 8) {
                    CadenceChip("Fuel Cues", theme: .emerald, isSelected: includeFuelingCues) {
                        includeFuelingCues.toggle()
                    }
                    CadenceChip("Climb Cues", theme: .sky, isSelected: includeClimbCues) {
                        includeClimbCues.toggle()
                    }
                }

                if includeFuelingCues {
                    HStack {
                        Text("Fuel reminder cadence")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(CadenceColors.inkSecondary)
                        Spacer()
                        Picker("Fuel interval", selection: $fuelIntervalMinutes) {
                            Text("25 min").tag(25)
                            Text("35 min").tag(35)
                            Text("45 min").tag(45)
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 190)
                    }
                }

                if let inspection = fitInspection {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("\(inspection.recordCount) track pts · \(inspection.coursePointCount) Up Ahead cues")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(CadenceColors.ink)
                            Spacer()
                            Text(inspection.headerCrcValid && inspection.fileCrcValid ? "CRC OK" : "CRC Warn")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(inspection.headerCrcValid && inspection.fileCrcValid ? CadenceColors.beaconGreen : .orange)
                        }

                        if !inspection.coursePoints.isEmpty {
                            VStack(alignment: .leading, spacing: 4) {
                                ForEach(Array(inspection.coursePoints.prefix(6).enumerated()), id: \.offset) { _, pt in
                                    HStack {
                                        Circle()
                                            .fill(CadenceColors.beaconGreen)
                                            .frame(width: 6, height: 6)
                                        Text(pt.name)
                                            .font(.caption2.weight(.medium))
                                            .foregroundStyle(CadenceColors.ink)
                                            .lineLimit(1)
                                        Spacer()
                                    }
                                }
                            }
                            .padding(8)
                            .background(CadenceColors.pod)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }

                if let fitURL {
                    ShareLink(item: fitURL) {
                        Label("Export .FIT Course", systemImage: "arrow.down.doc.fill")
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                            .foregroundStyle(CadenceColors.inkInverse)
                            .padding(.horizontal, 16)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(CadenceColors.ink)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                }
            }
        }
    }

    // MARK: - GPX & TCX Section

    private var gpxTcxSection: some View {
        CadenceCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "map.fill")
                        .foregroundStyle(CadenceColors.ink)
                    Text("GPX & TCX Route Files")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(CadenceColors.ink)
                }

                if let gpxURL {
                    ShareLink(item: gpxURL) {
                        secondaryButtonLabel((trip.stages?.count ?? 0) > 1 ? "Export Stage .GPX" : "Export .GPX Route", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                }

                if let fullTourGpxURL {
                    ShareLink(item: fullTourGpxURL) {
                        secondaryButtonLabel("Export Full Tour .GPX (\(trip.stages?.count ?? 0) stages)", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                }

                if let tcxURL {
                    ShareLink(item: tcxURL) {
                        secondaryButtonLabel("Export .TCX Course", systemImage: "doc.plaintext")
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                }
            }
        }
    }

    // MARK: - Partner Share Link Section

    private var partnerShareSection: some View {
        CadenceCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: "person.2.wave.2.fill")
                        .foregroundStyle(CadenceColors.beaconGreen)
                    Text("Partner Live ETA Link")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(CadenceColors.ink)
                }

                Text("Share a read-only link (/p/code) so a friend or partner can see your route, departure window, and expected finish time.")
                    .font(.caption)
                    .foregroundStyle(CadenceColors.inkSecondary)

                if let partnerLinkURL {
                    HStack {
                        Text(partnerLinkURL)
                            .font(.caption.monospaced())
                            .foregroundStyle(CadenceColors.ink)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        Button {
                            UIPasteboard.general.string = partnerLinkURL
                            copiedLink = true
                        } label: {
                            Text(copiedLink ? "Copied" : "Copy")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(CadenceColors.hex("#111111"))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(CadenceColors.volt)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())
                    }
                    .padding(10)
                    .background(CadenceColors.pod)
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                    if let url = URL(string: partnerLinkURL) {
                        ShareLink(item: url) {
                            secondaryButtonLabel("Share Partner Link", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())
                    }
                } else {
                    Button {
                        Task { await createPartnerLink() }
                    } label: {
                        HStack {
                            if isCreatingPartnerLink {
                                ProgressView()
                                    .controlSize(.small)
                            }
                            Text(isCreatingPartnerLink ? "Creating link…" : "Create Partner Share Link")
                        }
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                        .foregroundStyle(CadenceColors.ink)
                        .padding(.horizontal, 16)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(CadenceColors.pod)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                    .disabled(isCreatingPartnerLink)
                }

                if let partnerLinkError {
                    Text(partnerLinkError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
    }

    // MARK: - Print & PDF Section

    private var printPdfSection: some View {
        CadenceCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: "printer.fill")
                        .foregroundStyle(CadenceColors.ink)
                    Text("Print & PDF")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(CadenceColors.ink)
                }

                HStack(spacing: 10) {
                    Button {
                        appState.activeSheet = .printRideSheet
                    } label: {
                        secondaryButtonLabel("A4 Ride Sheet", systemImage: "doc.richtext")
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())

                    Button {
                        appState.activeSheet = .printStemSticker
                    } label: {
                        secondaryButtonLabel("Stem Sticker", systemImage: "ruler")
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                }
            }
        }
    }

    // MARK: - Wireless Head-Unit Push (Garmin & Wahoo)

    private var headUnitPushSection: some View {
        let isFr = lang == .fr
        return CadenceCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "antenna.radiowaves.left.and.right")
                        .foregroundStyle(CadenceColors.beaconGreen)
                    Text(isFr ? "Envoyer au compteur GPS" : "Send to Bike Computer")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(CadenceColors.ink)
                    Spacer()
                    Text("Garmin · Wahoo")
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(CadenceColors.beaconGreen.opacity(0.16))
                        .foregroundStyle(CadenceColors.beaconGreen)
                        .clipShape(Capsule())
                }

                Text(
                    isFr
                        ? "Envoie ce parcours sans fil vers ton compteur avec les alertes Cols et Ravitaillement choisies ci-dessous."
                        : "Push this route wirelessly to your bike computer with your selected Climb & Fuel Up Ahead cues below."
                )
                .font(.caption)
                .foregroundStyle(CadenceColors.inkSecondary)

                VStack(spacing: 10) {
                    ForEach(HeadUnitSyncService.enabledProviders) { provider in
                        headUnitPushRow(provider)
                    }
                }

                if let feedback = headUnitFeedback {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: feedback.ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(feedback.ok ? CadenceColors.beaconGreen : CadenceColors.beaconRed)
                            .padding(.top, 1)
                        Text(feedback.message)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(feedback.ok ? CadenceColors.beaconGreen : CadenceColors.beaconRed)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background((feedback.ok ? CadenceColors.beaconGreen : CadenceColors.beaconRed).opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
        }
    }

    @ViewBuilder
    private func headUnitPushRow(_ provider: HeadUnitProvider) -> some View {
        let isFr = lang == .fr
        let isConnected = appState.headUnitStatuses[provider]
        let isPushing = pushingProvider == provider
        let isConnecting = connectingProvider == provider
        let isBusy = pushingProvider != nil || connectingProvider != nil

        let title: String = {
            if isPushing {
                return isFr ? "Envoi vers \(provider.displayName)…" : "Sending to \(provider.displayName)…"
            }
            if isConnecting {
                return isFr ? "Ouverture de \(provider.displayName)…" : "Opening \(provider.displayName)…"
            }
            if isConnected {
                return isFr ? "Envoyer vers \(provider.displayName)" : "Send to \(provider.displayName)"
            }
            return isFr ? "Connecter \(provider.displayName)" : "Connect \(provider.displayName)"
        }()

        let subtitle: String = {
            if isConnected {
                switch provider {
                case .garmin:
                    return isFr ? "Synchronise vers Garmin Connect & Edge" : "Wireless course push to Garmin Connect"
                case .wahoo:
                    return isFr ? "Synchronise le .FIT vers Wahoo Cloud" : "Wireless .FIT push to Wahoo Cloud"
                case .hammerhead:
                    return isFr ? "Synchronise vers Hammerhead Karoo" : "Wireless push to Hammerhead Karoo"
                }
            }
            return isFr
                ? "Lier une fois pour l'envoi en 1 clic"
                : "Link once for 1-tap wireless push"
        }()

        Button {
            Task {
                if isConnected {
                    await pushCourse(to: provider)
                } else {
                    await connectHeadUnit(provider)
                }
            }
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        BeaconDot(tone: isConnected ? .green : .muted, size: 7)
                        Text(title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(CadenceColors.ink)
                            .lineLimit(1)
                    }
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundStyle(CadenceColors.inkSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                if isPushing || isConnecting {
                    ProgressView()
                        .controlSize(.small)
                } else if isConnected {
                    Text(isFr ? "Envoyer" : "Push")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(CadenceColors.hex("#111111"))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(CadenceColors.volt)
                        .clipShape(Capsule())
                } else {
                    Text(isFr ? "Lier" : "Connect")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(CadenceColors.ink)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(CadenceColors.card)
                        .clipShape(Capsule())
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity)
            .background(CadenceColors.pod)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(CadencePressScaleButtonStyle())
        .disabled(isBusy)
    }

    private func connectHeadUnit(_ provider: HeadUnitProvider) async {
        connectingProvider = provider
        headUnitFeedback = nil
        CadenceHaptics.impact(.light)
        defer { connectingProvider = nil }

        do {
            let url = try await appState.requestHeadUnitAuthorizeURL(for: provider)
            openURL(url)
        } catch {
            headUnitFeedback = (
                provider: provider,
                ok: false,
                message: lang == .fr
                    ? "Impossible de lancer la connexion \(provider.displayName)."
                    : "Could not start \(provider.displayName) sign-in."
            )
        }
    }

    private func pushCourse(to provider: HeadUnitProvider) async {
        pushingProvider = provider
        headUnitFeedback = nil
        CadenceHaptics.impact(.medium)
        defer { pushingProvider = nil }

        let options = FitExportOptions(
            includeFuelingCues: includeFuelingCues,
            includeClimbCues: includeClimbCues,
            fuelIntervalMinutes: fuelIntervalMinutes,
            lang: lang,
            ftpWatts: riderSpecs.ftpWatts,
            carbTargetGPerHr: riderSpecs.carbTargetGPerHr,
            nutritionPreference: riderSpecs.nutritionPreference,
            carbPacingMode: riderSpecs.carbPacingMode,
            riderLevel: riderSpecs.riderLevel
        )
        let result = await appState.pushCourseToHeadUnit(
            trip: trip,
            provider: provider,
            options: options
        )
        let isFr = lang == .fr
        if result.ok {
            CadenceHaptics.success()
            let msg: String = {
                switch provider {
                case .garmin:
                    return isFr
                        ? "Envoyé vers Garmin Connect — synchronisation automatique vers ton Edge."
                        : "Sent to Garmin Connect — syncs automatically to your Edge."
                case .wahoo:
                    return isFr
                        ? "Envoyé vers Wahoo Cloud — synchronisation automatique vers ton ELEMNT."
                        : "Sent to Wahoo Cloud — syncs automatically to your ELEMNT."
                case .hammerhead:
                    return isFr
                        ? "Envoyé vers Hammerhead."
                        : "Sent to Hammerhead."
                }
            }()
            headUnitFeedback = (provider: provider, ok: true, message: msg)
        } else {
            let reason = result.reason ?? "push_failed"
            let friendlyError: String = {
                if reason == "garmin_permission_denied" {
                    return isFr
                        ? "Garmin n'a pas l'autorisation Parcours. Reconnecte Garmin dans Réglages en activant Parcours."
                        : "Garmin Courses permission is off. Reconnect Garmin in Settings with Courses enabled."
                }
                if reason == "not_connected" {
                    return isFr
                        ? "\(provider.displayName) n'est plus connecté. Appuie sur Connecter pour relier ton compte."
                        : "\(provider.displayName) isn't connected anymore. Tap Connect to link your account."
                }
                return isFr
                    ? "Échec de l'envoi vers \(provider.displayName) (\(reason))."
                    : "\(provider.displayName) push failed (\(reason))."
            }()
            headUnitFeedback = (provider: provider, ok: false, message: friendlyError)
            if reason == "not_connected" {
                await appState.refreshHeadUnitStatuses()
            }
        }
    }

    private func secondaryButtonLabel(_ title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.82)
            .foregroundStyle(CadenceColors.ink)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(CadenceColors.pod)
            .clipShape(Capsule())
    }

    // MARK: - Helpers

    private func rebuildExports() {
        rebuildFit()
        let slug = trip.name
            .lowercased()
            .replacingOccurrences(of: " ", with: "-")
            .filter { $0.isLetter || $0.isNumber || $0 == "-" }
        let safeSlug = slug.isEmpty ? "cadence-ride" : slug

        let gpxOptions = GpxExportOptions(
            ftpWatts: riderSpecs.ftpWatts,
            carbTargetGPerHr: riderSpecs.carbTargetGPerHr,
            carbPacingMode: riderSpecs.carbPacingMode,
            riderLevel: riderSpecs.riderLevel,
            nutritionPreference: riderSpecs.nutritionPreference
        )
        let gpxString = GpxExporter.exportTripToGpx(trip, options: gpxOptions, lang: lang, riderSpecs: riderSpecs)
        let gpxFile = FileManager.default.temporaryDirectory.appendingPathComponent("\(safeSlug).gpx")
        try? gpxString.write(to: gpxFile, atomically: true, encoding: .utf8)
        gpxURL = gpxFile

        if (trip.stages?.count ?? 0) > 1 {
            let fullString = GpxExporter.exportEntireTourToGpx(trip, options: gpxOptions, lang: lang, riderSpecs: riderSpecs)
            let fullFile = FileManager.default.temporaryDirectory.appendingPathComponent("\(safeSlug)-full-tour.gpx")
            try? fullString.write(to: fullFile, atomically: true, encoding: .utf8)
            fullTourGpxURL = fullFile
        } else {
            fullTourGpxURL = nil
        }

        let tcxString = GpxExporter.exportTripToTcx(trip, options: gpxOptions, lang: lang, riderSpecs: riderSpecs)
        let tcxFile = FileManager.default.temporaryDirectory.appendingPathComponent("\(safeSlug).tcx")
        try? tcxString.write(to: tcxFile, atomically: true, encoding: .utf8)
        tcxURL = tcxFile
    }

    private func rebuildFit() {
        let slug = trip.name
            .lowercased()
            .replacingOccurrences(of: " ", with: "-")
            .filter { $0.isLetter || $0.isNumber || $0 == "-" }
        let safeSlug = slug.isEmpty ? "cadence-ride" : slug

        let options = FitExportOptions(
            includeFuelingCues: includeFuelingCues,
            includeClimbCues: includeClimbCues,
            fuelIntervalMinutes: fuelIntervalMinutes,
            lang: lang,
            ftpWatts: riderSpecs.ftpWatts,
            carbTargetGPerHr: riderSpecs.carbTargetGPerHr,
            nutritionPreference: riderSpecs.nutritionPreference,
            carbPacingMode: riderSpecs.carbPacingMode,
            riderLevel: riderSpecs.riderLevel
        )
        let data = FitExporterEngine.exportTripToFit(trip, options: options, riderSpecs: riderSpecs)
        fitInspection = FitExporterEngine.inspectFitBinary(data)
        let fitFile = FileManager.default.temporaryDirectory.appendingPathComponent("\(safeSlug).fit")
        try? data.write(to: fitFile, options: .atomic)
        fitURL = fitFile
    }

    private func createPartnerLink() async {
        isCreatingPartnerLink = true
        partnerLinkError = nil
        defer { isCreatingPartnerLink = false }

        let activeBike = BikeSpecsCatalog.getActiveBike(riderSpecs)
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
        let extras = PlanShareExtras(senderBaseline: sender)
        let result = await appState.planShareService.createShortShareURL(trip: trip, extras: extras)
        partnerLinkURL = result.url.absoluteString
    }
}
