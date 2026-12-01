import SwiftUI
import UniformTypeIdentifiers
import CadenceCore
import CadenceDesignSystem

public struct HomeView: View {
    @Environment(CadenceAppState.self) private var appState

    @State private var routeURLText: String = ""
    @State private var showNlpBuilder: Bool = false
    @State private var nlpPrompt: String = ""
    @State private var showFileImporter: Bool = false

    public init() {}

    private var isFr: Bool { appState.lang == .fr }

    private var allowedFileTypes: [UTType] {
        var types: [UTType] = [.xml, .data]
        if let gpx = UTType(filenameExtension: "gpx") { types.append(gpx) }
        if let tcx = UTType(filenameExtension: "tcx") { types.append(tcx) }
        if let fit = UTType(filenameExtension: "fit") { types.append(fit) }
        return types
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                topBar
                importHeroCard
                if let upcoming = appState.activeTrip {
                    upcomingTripStrip(upcoming)
                }
                weatherGlanceCard
                savedTripsCard
                quickActionsRow
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .background(CadenceColors.canvas)
        .navigationBarHidden(true)
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: allowedFileTypes,
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let url = urls.first {
                Task {
                    if let trip = await appState.importRouteFromFileURL(url) {
                        appState.navigationPath.append(.ridePlan(tripId: trip.id))
                    }
                }
            }
        }
    }

    // MARK: - Top Bar

    private var topBar: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Cadence")
                    .cadenceFont(.kpi)
                    .foregroundStyle(CadenceColors.ink)
                HStack(spacing: 6) {
                    BeaconDot(tone: syncTone, size: 6, animated: appState.syncStatus == .syncing)
                    Text(syncLabel)
                        .cadenceFont(.eyebrow)
                        .foregroundStyle(CadenceColors.inkMuted)
                }
            }

            Spacer()

            Button {
                appState.activeSheet = .tripSwitcher
            } label: {
                Image(systemName: "arrow.left.arrow.right")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(CadenceColors.ink)
                    .frame(width: 44, height: 44)
                    .background(CadenceColors.card)
                    .clipShape(Circle())
            }
            .buttonStyle(CadencePressScaleButtonStyle())
            .accessibilityLabel(isFr ? "Changer de sortie" : "Switch trip")

            Button {
                appState.activeSheet = .garage
            } label: {
                Image(systemName: "bicycle")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(CadenceColors.ink)
                    .frame(width: 44, height: 44)
                    .background(CadenceColors.card)
                    .clipShape(Circle())
            }
            .buttonStyle(CadencePressScaleButtonStyle())
            .accessibilityLabel(isFr ? "Ton vélo" : "Your bike")

            Button {
                appState.navigationPath.append(.settings)
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(CadenceColors.ink)
                    .frame(width: 44, height: 44)
                    .background(CadenceColors.card)
                    .clipShape(Circle())
            }
            .buttonStyle(CadencePressScaleButtonStyle())
            .accessibilityLabel(isFr ? "Réglages" : "Settings")
        }
    }

    private var syncTone: BeaconDot.Tone {
        switch appState.syncStatus {
        case .local: return .muted
        case .syncing: return .amber
        case .synced: return .green
        }
    }

    private var syncLabel: String {
        switch appState.syncStatus {
        case .local: return isFr ? "LOCAL" : "LOCAL"
        case .syncing: return isFr ? "SYNCHRO..." : "SYNCING..."
        case .synced: return isFr ? "SYNCHRONISÉ" : "SYNCED"
        }
    }

    // MARK: - Import-First Hero

    private var importHeroCard: some View {
        CadenceCard(
            title: isFr ? "Préparer une sortie" : "Plan a ride",
            subtitle: isFr
                ? "Colle un lien Komoot, Strava ou RideWithGPS, ou ouvre un fichier GPX."
                : "Paste a Komoot, Strava, or RideWithGPS link, or pick a GPX/TCX/FIT file.",
            headerIcon: {
                Image(systemName: "map.fill")
            }
        ) {
            VStack(alignment: .leading, spacing: 12) {
                ConcentricPod(padding: 12) {
                    TextField(
                        isFr ? "https://www.komoot.com/tour/..." : "https://www.komoot.com/tour/...",
                        text: $routeURLText
                    )
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .cadenceFont(.body, voice: .sharp, tabular: false)
                    .foregroundStyle(CadenceColors.ink)
                }

                if let err = appState.importError {
                    Text(err)
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceColors.beaconRed)
                }

                HStack(spacing: 10) {
                    YellowVestButton(
                        appState.isImporting
                            ? (isFr ? "Importation..." : "Importing...")
                            : (isFr ? "Importer" : "Import route"),
                        systemImage: "arrow.down.circle.fill",
                        isDisabled: appState.isImporting || routeURLText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                        fullWidth: true
                    ) {
                        Task {
                            if let trip = await appState.importRouteFromURL(routeURLText) {
                                routeURLText = ""
                                appState.navigationPath.append(.ridePlan(tripId: trip.id))
                            }
                        }
                    }

                    Button {
                        showFileImporter = true
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "doc.fill")
                            Text(isFr ? "Fichier" : "Files")
                                .cadenceFont(.chip)
                        }
                        .foregroundStyle(CadenceColors.ink)
                        .padding(.horizontal, 16)
                        .frame(minHeight: CadenceGeometry.minTouchTarget)
                        .background(CadenceColors.chip)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                }

                LaneDivider()

                HStack(spacing: 8) {
                    CadenceChip(
                        isFr ? "Décrire en 1 phrase" : "Describe a ride",
                        theme: .yellowVest,
                        systemImage: "sparkles",
                        isSelected: showNlpBuilder
                    ) {
                        showNlpBuilder.toggle()
                    }

                    CadenceChip(
                        isFr ? "Créer sur mesure" : "Quick builder",
                        theme: .sky,
                        systemImage: "slider.horizontal.3",
                        isSelected: false
                    ) {
                        appState.activeSheet = .quickRideBuilder
                    }
                }

                CadenceCollapsible(isOpen: showNlpBuilder) {
                    VStack(alignment: .leading, spacing: 10) {
                        ConcentricPod(padding: 12) {
                            TextField(
                                isFr
                                    ? "Ex : 85 km gravel demain à 7h30"
                                    : "e.g. 85 km gravel ride tomorrow at 7:30",
                                text: $nlpPrompt
                            )
                            .cadenceFont(.body, voice: .sharp, tabular: false)
                            .foregroundStyle(CadenceColors.ink)
                        }
                        YellowVestButton(
                            isFr ? "Créer le plan" : "Build ride plan",
                            systemImage: "bolt.fill",
                            isDisabled: nlpPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                            fullWidth: true
                        ) {
                            Task {
                                if let trip = await appState.createTripFromNaturalLanguage(nlpPrompt) {
                                    nlpPrompt = ""
                                    showNlpBuilder = false
                                    appState.navigationPath.append(.ridePlan(tripId: trip.id))
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Upcoming Trip Strip

    private func upcomingTripStrip(_ trip: TripProfile) -> some View {
        Button {
            appState.navigationPath.append(.ridePlan(tripId: trip.id))
        } label: {
            ConcentricCard {
                HStack(spacing: 12) {
                    CadenceIconBadge(theme: .yellowVest, systemImage: "flag.checkered", size: .lg)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(isFr ? "PROCHAINE SORTIE" : "NEXT RIDE")
                            .cadenceFont(.eyebrow)
                            .foregroundStyle(CadenceColors.inkMuted)
                        Text(trip.name)
                            .cadenceFont(.cardTitle)
                            .foregroundStyle(CadenceColors.ink)
                            .lineLimit(1)
                        Text("\(Int(trip.route.distanceKm.rounded())) km · \(Int((trip.route.elevationGainM ?? 0).rounded())) m D+ · \(trip.departureTime ?? "08:00")")
                            .cadenceFont(.caption, voice: .rounded)
                            .foregroundStyle(CadenceColors.inkSecondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(CadenceColors.inkMuted)
                }
            }
        }
        .buttonStyle(CadencePressScaleButtonStyle())
    }

    // MARK: - 7-Day Weather Glance

    private var weatherGlanceCard: some View {
        CadenceCard(
            title: isFr ? "Météo des 7 prochains jours" : "7-day riding weather",
            headerIcon: {
                Image(systemName: "sun.max.fill")
            }
        ) {
            if let forecast = appState.weeklyForecast, !forecast.days.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(forecast.days, id: \.date) { day in
                            ConcentricPod(padding: 10) {
                                VStack(spacing: 4) {
                                    Text(String(day.date.suffix(5)))
                                        .cadenceFont(.eyebrow)
                                        .foregroundStyle(CadenceColors.inkMuted)
                                    Text("\(Int(day.tempMaxC.rounded()))°")
                                        .cadenceFont(.sectionHeading)
                                        .foregroundStyle(CadenceColors.ink)
                                    Text("\(Int(day.windSpeedMaxKmH.rounded())) km/h")
                                        .cadenceFont(.eyebrow)
                                        .foregroundStyle(CadenceColors.inkSecondary)
                                }
                                .frame(minWidth: 58)
                            }
                        }
                    }
                }
            } else {
                CadenceInsightText(
                    headline: isFr ? "Prévisions locales prêtes" : "Local weather ready",
                    detail: isFr
                        ? "Ouvre une sortie pour voir le vent, la pluie et l'éclairage heure par heure."
                        : "Open any ride to see hour-by-hour wind, rain risk, and daylight."
                )
            }
        }
    }

    // MARK: - Saved Trips List

    private var savedTripsCard: some View {
        CadenceCard(
            title: isFr ? "Tes sorties" : "Saved rides",
            subtitle: isFr ? "\(appState.trips.count) enregistrée(s)" : "\(appState.trips.count) saved",
            headerIcon: {
                Image(systemName: "point.topleft.down.curvedto.point.bottomright.up")
            }
        ) {
            VStack(spacing: 10) {
                ForEach(appState.trips) { trip in
                    HStack(spacing: 12) {
                        Button {
                            appState.activeTripId = trip.id
                            appState.navigationPath.append(.ridePlan(tripId: trip.id))
                        } label: {
                            HStack(spacing: 12) {
                                CadenceIconBadge(
                                    theme: trip.tag == "gravel" ? .amber : (trip.tag == "commute" ? .sky : .emerald),
                                    systemImage: trip.tag == "commute" ? "briefcase.fill" : "bicycle",
                                    size: .md
                                )
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(trip.name)
                                        .cadenceFont(.sectionHeading)
                                        .foregroundStyle(CadenceColors.ink)
                                        .lineLimit(1)
                                    Text("\(Int(trip.route.distanceKm.rounded())) km · \(Int((trip.route.elevationGainM ?? 0).rounded())) m D+")
                                        .cadenceFont(.caption, voice: .rounded)
                                        .foregroundStyle(CadenceColors.inkSecondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(CadenceColors.inkMuted)
                            }
                            .padding(10)
                            .background(CadenceColors.pod)
                            .clipShape(RoundedRectangle(cornerRadius: CadenceGeometry.podRadius, style: .continuous))
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())

                        if appState.trips.count > 1 {
                            Button(role: .destructive) {
                                Task { await appState.deleteTrip(trip.id) }
                            } label: {
                                Image(systemName: "trash")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(CadenceColors.beaconRed)
                                    .frame(width: 44, height: 44)
                                    .background(CadenceColors.pod)
                                    .clipShape(Circle())
                            }
                            .buttonStyle(CadencePressScaleButtonStyle())
                            .accessibilityLabel(isFr ? "Supprimer \(trip.name)" : "Delete \(trip.name)")
                        }
                    }
                }
            }
        }
    }

    // MARK: - Quick Actions

    private var quickActionsRow: some View {
        HStack(spacing: 10) {
            CadenceChip(
                isFr ? "Configuration" : "Setup wizard",
                theme: .purple,
                systemImage: "wand.and.stars",
                isSelected: false
            ) {
                appState.activeSheet = .onboarding
            }

            CadenceChip(
                isFr ? "Multi-Outils" : "Multi-Tool",
                theme: .teal,
                systemImage: "wrench.and.screwdriver",
                isSelected: false
            ) {
                appState.navigationPath.append(.multiToolPlaceholder)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
