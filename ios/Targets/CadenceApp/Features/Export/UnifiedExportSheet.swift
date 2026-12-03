import SwiftUI
import CadenceCore
import CadenceServices
import CadenceDesignSystem

public struct UnifiedExportSheet: View {
    @Environment(\.dismiss) private var dismiss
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
                    fitSection
                    gpxTcxSection
                    partnerShareSection
                    printPdfSection
                    headUnitStatusSection
                }
                .padding(16)
            }
            .background(CadenceColors.canvas)
            .navigationTitle("Export & Print")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear {
                rebuildExports()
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

    // MARK: - Honest Head-Unit Push Status

    private var headUnitStatusSection: some View {
        CadenceCard {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "info.circle.fill")
                    .foregroundStyle(CadenceColors.inkSecondary)
                    .padding(.top, 2)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Garmin / Wahoo / Hammerhead Wireless Push")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(CadenceColors.ink)
                    Text("Direct 1-tap cloud sync to head units requires Garmin & Wahoo partner API approval. Export the .FIT file above and open it in Garmin Connect, Wahoo ELEMNT, or Hammerhead Companion — all Up Ahead cues are included.")
                        .font(.caption2)
                        .foregroundStyle(CadenceColors.inkSecondary)
                }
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
