import SwiftUI
import UniformTypeIdentifiers
import CadenceCore
import CadenceServices
import CadenceDesignSystem

// MARK: - CSS flex-wrap Equivalent for SwiftUI

private struct CadenceFlowLayout: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                x = 0
                y += rowHeight + lineSpacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: maxWidth.isFinite ? maxWidth : x, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + lineSpacing
                rowHeight = 0
            }
            subview.place(
                at: CGPoint(x: x, y: y + (rowHeight > size.height ? (rowHeight - size.height) / 2 : 0)),
                proposal: ProposedViewSize(size)
            )
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

// MARK: - QuickRideBuilder Models (1:1 with src/components/home/QuickRideBuilder.tsx)

private enum QuickRideTypeId: String, CaseIterable {
    case coffee, sport, gravel, commute

    var tag: String {
        switch self {
        case .coffee: return "ESCAPADE"
        case .sport: return "SPORT"
        case .gravel: return "BIKEPACKING"
        case .commute: return "VÉLOTAF"
        }
    }

    var icon: CadenceIconName {
        switch self {
        case .coffee: return .coffee
        case .sport: return .zap
        case .gravel: return .tent
        case .commute: return .briefcase
        }
    }

    func label(isFr: Bool) -> String {
        switch self {
        case .coffee: return isFr ? "Sortie café" : "Coffee Spin"
        case .sport: return "Sportive"
        case .gravel: return isFr ? "Aventure gravel" : "Gravel Adventure"
        case .commute: return isFr ? "Vélotaf" : "Commute"
        }
    }

    var defaultSpeedKmH: Double {
        switch self {
        case .coffee: return 20
        case .sport: return 28
        case .gravel: return 21
        case .commute: return 22
        }
    }

    var defaultLuggageKg: Double {
        switch self {
        case .coffee: return 1.5
        case .sport: return 0.8
        case .gravel: return 4.5
        case .commute: return 3.5
        }
    }

    var baseChips: [String] {
        switch self {
        case .coffee: return ["leisure-cruise", "scenic-route"]
        case .sport: return ["hydration-electrolytes"]
        case .gravel: return ["gravel-trail-master", "resupply-points"]
        case .commute: return ["rush-hour-buffer"]
        }
    }
}

private enum QuickDeparturePresetId: String, CaseIterable {
    case todayNextHour = "today-next-hour"
    case tomorrow08 = "tomorrow-08"
    case tomorrow09 = "tomorrow-09"
    case weekday09 = "weekday-09"
    case sat0830 = "sat-0830"
    case custom
}

private enum QuickPacePresetId: String, CaseIterable {
    case easy, steady, brisk, fast, custom

    var speedKmH: Double {
        switch self {
        case .easy: return 15
        case .steady: return 21
        case .brisk: return 26
        case .fast: return 32
        case .custom: return 22
        }
    }

    func label(isFr: Bool) -> String {
        switch self {
        case .easy: return isFr ? "Cool" : "Easy"
        case .steady: return isFr ? "Modéré" : "Steady"
        case .brisk: return isFr ? "Soutenu" : "Brisk"
        case .fast: return isFr ? "Rapide" : "Fast"
        case .custom: return isFr ? "Perso" : "Custom"
        }
    }

    func hint(isFr: Bool) -> String {
        switch self {
        case .easy: return isFr ? "Allure détente" : "Conversational spin"
        case .steady: return isFr ? "Rythme régulier" : "Rhythmic cruising"
        case .brisk: return isFr ? "Endurance active" : "Tempo endurance"
        case .fast: return isFr ? "Peloton / sportive" : "Peloton / sportive"
        case .custom: return isFr ? "Vitesse libre" : "Custom speed"
        }
    }
}

private struct RideRecipePreset: Identifiable {
    let id: String
    let typeId: QuickRideTypeId
    let titleEn: String
    let titleFr: String
    let meta: String
    let distanceKm: Double
    let speedKmH: Double
    let chips: [String]
    let luggageKg: Double
    let circular: Bool

    static let all: [RideRecipePreset] = [
        RideRecipePreset(
            id: "recipe-coffee-28",
            typeId: .coffee,
            titleEn: "Weekend Coffee Loop",
            titleFr: "Boucle Café Week-end",
            meta: "28 km · 20 km/h",
            distanceKm: 28,
            speedKmH: 20,
            chips: ["coffee-stop", "leisure-cruise", "scenic-route"],
            luggageKg: 1.0,
            circular: true
        ),
        RideRecipePreset(
            id: "recipe-sportive-100",
            typeId: .sport,
            titleEn: "Sportive Century",
            titleFr: "Sportive 100 km",
            meta: "100 km · 30 km/h",
            distanceKm: 100,
            speedKmH: 30,
            chips: ["hydration-electrolytes", "paceline-drafting"],
            luggageKg: 0.8,
            circular: true
        ),
        RideRecipePreset(
            id: "recipe-gravel-65",
            typeId: .gravel,
            titleEn: "Gravel Explorer",
            titleFr: "Explorateur Gravel",
            meta: "65 km · 21 km/h",
            distanceKm: 65,
            speedKmH: 21,
            chips: ["gravel-trail-master", "resupply-points"],
            luggageKg: 4.0,
            circular: true
        ),
        RideRecipePreset(
            id: "recipe-commute-12",
            typeId: .commute,
            titleEn: "Morning Commute",
            titleFr: "Vélotaf Matinal",
            meta: "12 km · 22 km/h",
            distanceKm: 12,
            speedKmH: 22,
            chips: ["rush-hour-buffer", "bike-lane-priority"],
            luggageKg: 3.5,
            circular: false
        ),
    ]
}

// MARK: - HomeView

public struct HomeView: View {
    @Environment(CadenceAppState.self) private var appState

    // Import Hero state
    @State private var routeURLText: String = ""
    @State private var showFileImporter: Bool = false

    // QuickRideBuilder Composer state (1:1 with src/components/home/QuickRideBuilder.tsx)
    @State private var isComposerOpen: Bool = false
    @State private var rideType: QuickRideTypeId = .coffee
    @State private var distanceKm: Double = 30
    @State private var customDistanceText: String = "30"
    @State private var arriveAtMode: Bool = false
    @State private var departurePreset: QuickDeparturePresetId = .sat0830
    @State private var customTimeText: String = "08:30"
    @State private var pacePreset: QuickPacePresetId = .steady
    @State private var customSpeedKmH: Double = 21
    @State private var startLocationText: String = ""
    @State private var destLocationText: String = ""
    @State private var vibeBakeryStop: Bool = false
    @State private var vibeCircularLoop: Bool = true
    @State private var vibeLightPack: Bool = false
    @State private var isBuildingComposerTrip: Bool = false

    // Composer Popovers
    @State private var showTypePopover: Bool = false
    @State private var showDistancePopover: Bool = false
    @State private var showDeparturePopover: Bool = false
    @State private var showPacePopover: Bool = false
    @State private var tripPendingDeletion: TripProfile?
    @State private var isAtTop: Bool = true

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
            VStack(alignment: .leading, spacing: 18) {
                greetingAndWeatherCopy
                plannedTripsSection
                LaneDivider()
                    .padding(.vertical, 2)
                dropARouteCard
                ridePassportCard
                multiToolCard
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 32)
        }
        .onScrollGeometryChange(for: Bool.self) { geo in
            (geo.contentOffset.y + geo.contentInsets.top) <= 1
        } action: { _, atTop in
            if isAtTop != atTop {
                withAnimation(.easeOut(duration: 0.18)) {
                    isAtTop = atTop
                }
            }
        }
        .cadenceTopScrollBar(isAtTop: isAtTop) {
            mobileTopChrome
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 10)
        }
        .background(CadenceColors.canvas)
        .toolbar(.hidden, for: .navigationBar)
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: allowedFileTypes,
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let url = urls.first {
                Task {
                    if let trip = await appState.importRouteFromFileURL(url) {
                        if trip.route.distanceKm >= CadenceAppState.longRoutePromptThresholdKm {
                            appState.pendingLongRouteTrip = trip
                            appState.slicerInitialDays = nil
                            appState.activeSheet = .longRouteChoice
                        } else {
                            appState.navigationPath.append(.ridePlan(tripId: trip.id))
                        }
                    }
                }
            }
        }
        .confirmationDialog(
            isFr ? "Supprimer cette sortie ?" : "Delete this ride?",
            isPresented: Binding(
                get: { tripPendingDeletion != nil },
                set: { if !$0 { tripPendingDeletion = nil } }
            ),
            titleVisibility: .visible,
            presenting: tripPendingDeletion
        ) { trip in
            Button(isFr ? "Supprimer « \(trip.name) »" : "Delete \"\(trip.name)\"", role: .destructive) {
                Task {
                    CadenceHaptics.warning()
                    await appState.deleteTrip(trip.id)
                    tripPendingDeletion = nil
                }
            }
            Button(isFr ? "Annuler" : "Cancel", role: .cancel) {
                tripPendingDeletion = nil
            }
        } message: { _ in
            Text(
                isFr
                    ? "Cette sortie sera supprimée de cet iPhone et de ton compte cloud."
                    : "This ride will be removed from this iPhone and synced to your cloud account."
            )
        }
    }

    // MARK: - Top Mobile Chrome ([∞] [• Weather conditions] [Multi-Tool] [M])

    private var mobileTopChrome: some View {
        let yellowVest = CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest)
        let initials: String = {
            let trimmed = (appState.userProfile.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if let first = trimmed.first { return String(first).uppercased() }
            return "M"
        }()

        return CadenceGlassContainer(spacing: 6) {
            HStack(spacing: 6) {
                ZStack {
                    Circle()
                        .fill(yellowVest.surface)
                    Circle()
                        .strokeBorder(yellowVest.selectedRing, lineWidth: 1.5)
                    CadenceKeylineIcon(.infinity, size: 17)
                        .foregroundStyle(yellowVest.primary)
                }
                .frame(width: 36, height: 36)
                .accessibilityLabel("Cadence")

                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    appState.activeSheet = .weatherConditions
                } label: {
                    HStack(spacing: 5) {
                        BeaconDot(tone: .green, size: 6)
                        Text(isFr ? "Météo locale" : "Weather conditions")
                            .font(CadenceFonts.font(size: 11.5, weight: .semibold, voice: .rounded, relativeTo: .caption))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 36)
                    .contentShape(Capsule())
                }
                .buttonStyle(CadencePressScaleButtonStyle())
                .cadenceLiquidGlass(in: Capsule())

                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    appState.navigationPath.append(.multiTool(initialTab: nil))
                } label: {
                    HStack(spacing: 5) {
                        CadenceKeylineIcon(.calculator, size: 13)
                            .foregroundStyle(.secondary)
                        Text(isFr ? "Multi-Tool" : "Multi-Tool")
                            .font(CadenceFonts.font(size: 11.5, weight: .semibold, voice: .rounded, relativeTo: .caption))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 36)
                    .contentShape(Capsule())
                }
                .buttonStyle(CadencePressScaleButtonStyle())
                .cadenceLiquidGlass(in: Capsule())

                Spacer(minLength: 0)

                Menu {
                    Button {
                        appState.navigationPath.append(.ridePassport(initialTripId: nil))
                    } label: {
                        Label(isFr ? "Carnet de route" : "Ride Passport", systemImage: "seal.fill")
                    }
                    Button {
                        appState.activeSheet = .garage
                    } label: {
                        Label(isFr ? "Mon vélo & réglages" : "Your bike & specs", systemImage: "bicycle")
                    }
                    Button {
                        appState.activeSheet = .onboarding
                    } label: {
                        Label(isFr ? "Configuration guidée" : "Rider setup", systemImage: "figure.outdoor.cycle")
                    }
                    Divider()
                    Button {
                        appState.navigationPath.append(.settings)
                    } label: {
                        Label(isFr ? "Réglages de l'app" : "App settings", systemImage: "gearshape")
                    }
                } label: {
                    Text(initials)
                        .font(CadenceFonts.font(size: 13, weight: .bold, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(.primary)
                        .frame(width: 36, height: 36)
                        .overlay(alignment: .bottomTrailing) {
                            if appState.syncStatus == .synced {
                                Circle()
                                    .fill(CadenceColors.beaconGreen)
                                    .frame(width: 7, height: 7)
                                    .padding(4.5)
                            } else if appState.syncStatus == .syncing {
                                Circle()
                                    .fill(Color.orange)
                                    .frame(width: 7, height: 7)
                                    .padding(4.5)
                            } else if !appState.hasCompletedOnboarding {
                                Circle()
                                    .fill(CadenceColors.beaconRed)
                                    .frame(width: 7, height: 7)
                                    .padding(4.5)
                            }
                        }
                        .contentShape(Circle())
                        .cadenceLiquidGlass(in: Circle())
                }
                .accessibilityLabel(isFr ? "Profil et vélo" : "Profile and bike")
            }
        }
    }

    // MARK: - Greeting + Bare Weekly Weather Copy (Allo Sharp `ROND=0` on body)

    private var greetingAndWeatherCopy: some View {
        let firstName = (appState.userProfile.name ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: " ")
            .first
            .map(String.init)

        let greetingTitle: String = {
            if let firstName, !firstName.isEmpty {
                return isFr ? "On roule où, \(firstName) ?" : "Where to, \(firstName)?"
            }
            return isFr ? "On roule où ?" : "Where to?"
        }()

        let weatherSummary: String = {
            if let forecast = appState.weeklyForecast, !forecast.days.isEmpty {
                let text = WeeklyWeatherSummaryEngine.summarize(forecast: forecast, lang: appState.lang)
                if !text.isEmpty { return text }
            }
            return isFr
                ? "Prévisions locales prêtes — ouvre une sortie pour le vent, la pluie et l'éclairage."
                : "Local forecast ready — open a ride to see wind, rain risk, and daylight."
        }()

        return VStack(alignment: .leading, spacing: 6) {
            Text(greetingTitle)
                .font(CadenceFonts.font(size: 24, weight: .semibold, voice: .rounded, relativeTo: .title2))
                .tracking(-0.45)
                .foregroundStyle(CadenceColors.ink)

            Button {
                appState.activeSheet = .weatherConditions
            } label: {
                Text(weatherSummary)
                    .font(CadenceFonts.font(size: 13.5, weight: .regular, voice: .sharp, relativeTo: .subheadline))
                    .foregroundStyle(CadenceColors.inkMuted)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 2)
    }

    // MARK: - Your Planned Trips Carousel + Trailing "See all →" Card

    private var plannedTripsSection: some View {
        let classified = TripScheduleClassifier.partition(appState.trips)

        return VStack(alignment: .leading, spacing: 12) {
            Button {
                Task { @MainActor in CadenceHaptics.selection() }
                appState.activeSheet = .tripSwitcher
            } label: {
                HStack(spacing: 8) {
                    CadenceKeylineIcon(.compass, size: 19)
                        .foregroundStyle(CadenceColors.ink)

                    Text(isFr ? "Vos trajets prévus" : "Your planned trips")
                        .font(CadenceFonts.font(size: 17, weight: .semibold, voice: .rounded, relativeTo: .headline))
                        .tracking(-0.2)
                        .foregroundStyle(CadenceColors.ink)

                    Spacer()

                    CadenceKeylineIcon(.chevronRight, size: 18)
                        .foregroundStyle(CadenceColors.inkMuted)
                }
            }
            .buttonStyle(.plain)

            if !classified.planned.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(classified.planned) { trip in
                            CompactTripCarouselCard(
                                trip: trip,
                                riderSpecs: appState.riderSpecs,
                                lang: appState.lang
                            ) {
                                Task { @MainActor in CadenceHaptics.selection() }
                                appState.activeTripId = trip.id
                                appState.navigationPath.append(.ridePlan(tripId: trip.id))
                            }
                            .contextMenu {
                                Button {
                                    appState.activeTripId = trip.id
                                    appState.activeSheet = .tripSetup
                                } label: {
                                    Label(isFr ? "Configurer" : "Trip setup", systemImage: "slider.horizontal.3")
                                }

                                Button {
                                    Task {
                                        CadenceHaptics.success()
                                        await appState.duplicateTrip(trip)
                                    }
                                } label: {
                                    Label(isFr ? "Dupliquer" : "Duplicate", systemImage: "doc.on.doc")
                                }

                                Divider()

                                Button(role: .destructive) {
                                    tripPendingDeletion = trip
                                } label: {
                                    Label(isFr ? "Supprimer la sortie" : "Delete ride", systemImage: "trash")
                                }
                            }
                        }

                        // Trailing "See all →" card (Matches HomeScreen.tsx:423-430)
                        Button {
                            Task { @MainActor in CadenceHaptics.selection() }
                            appState.activeSheet = .tripSwitcher
                        } label: {
                            HStack(spacing: 6) {
                                Text(isFr ? "Tout voir" : "See all")
                                    .font(CadenceFonts.font(size: 14, weight: .semibold, voice: .rounded, relativeTo: .subheadline))
                                CadenceKeylineIcon(.arrowRight, size: 15)
                            }
                            .foregroundStyle(CadenceColors.ink)
                            .frame(width: 132)
                            .frame(maxHeight: .infinity)
                            .background(CadenceColors.card)
                            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 24, style: .continuous)
                                    .strokeBorder(CadenceColors.hairline, lineWidth: 1)
                            )
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.viewAligned)
                .scrollClipDisabled()
            } else {
                ConcentricCard(padding: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(isFr ? "Aucune sortie prévue pour le moment" : "No upcoming rides planned yet")
                            .font(CadenceFonts.font(size: 15, weight: .semibold, voice: .rounded, relativeTo: .subheadline))
                            .foregroundStyle(CadenceColors.ink)

                        Text(
                            isFr
                                ? "Importe une trace ci-dessous ou change la date d'une sortie existante pour la planifier."
                                : "Drop a route below or pick a future date on an existing ride to schedule it."
                        )
                        .font(CadenceFonts.font(size: 12.5, weight: .regular, voice: .sharp, relativeTo: .caption))
                        .foregroundStyle(CadenceColors.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)

                        if !classified.past.isEmpty {
                            Button {
                                Task { @MainActor in CadenceHaptics.selection() }
                                appState.activeSheet = .tripSwitcher
                            } label: {
                                HStack(spacing: 6) {
                                    Text(
                                        isFr
                                            ? "Voir \(classified.past.count) sortie\(classified.past.count > 1 ? "s" : "") passée\(classified.past.count > 1 ? "s" : "")"
                                            : "View \(classified.past.count) past ride\(classified.past.count > 1 ? "s" : "")"
                                    )
                                    .font(CadenceFonts.font(size: 13, weight: .semibold, voice: .rounded, relativeTo: .caption))
                                    CadenceKeylineIcon(.arrowRight, size: 13)
                                }
                                .foregroundStyle(CadenceColors.ink)
                                .padding(.horizontal, 14)
                                .frame(height: 36)
                                .background(CadenceColors.pod)
                                .clipShape(Capsule())
                            }
                            .buttonStyle(CadencePressScaleButtonStyle())
                            .padding(.top, 2)
                        }
                    }
                }
            }
        }
    }

    // MARK: - DROP A ROUTE + Complete QuickRideBuilder (1:1 with QuickRideBuilder.tsx)

    private var dropARouteCard: some View {
        let hasURL = !routeURLText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let yellowVest = CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest)
        let teal = CadenceChipTokens.tokens(for: LayeredTokenTheme.teal)

        return ConcentricCard(padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                // Micro-eyebrow Yellow-Vest Pill
                HStack(spacing: 5) {
                    CadenceKeylineIcon(.upload, size: 13)
                    Text(isFr ? "IMPORTER UNE TRACE" : "DROP A ROUTE")
                        .font(CadenceFonts.font(size: 11, weight: .bold, voice: .rounded, relativeTo: .caption2))
                        .tracking(0.5)
                }
                .foregroundStyle(yellowVest.primary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(yellowVest.surface)
                .clipShape(Capsule())

                Text("Komoot, Strava, RideWithGPS \(isFr ? "ou" : "or") .GPX / .FIT")
                    .font(CadenceFonts.font(size: 12, weight: .regular, voice: .sharp, relativeTo: .caption))
                    .foregroundStyle(CadenceColors.inkMuted)

                VStack(alignment: .leading, spacing: 4) {
                    Text(isFr ? "Déposez une trace pour bâtir votre plan de sortie" : "Drop a route to build your ride plan")
                        .font(CadenceFonts.font(size: 18, weight: .bold, voice: .rounded, relativeTo: .headline))
                        .tracking(-0.3)
                        .foregroundStyle(CadenceColors.ink)

                    Text(
                        isFr
                            ? "Lien Komoot ou fichier GPX — météo, points d’eau et ravito calculés en un instant."
                            : "Paste a route link or drop a GPX — weather, water stops, and fueling computed instantly."
                    )
                    .font(CadenceFonts.font(size: 13, weight: .regular, voice: .sharp, relativeTo: .subheadline))
                    .foregroundStyle(CadenceColors.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                }

                TextField(
                    isFr ? "Coller un lien Komoot / Strava / RideWithGPS / Bikemap…" : "Paste Komoot, Strava, RideWithGPS or Bikemap link…",
                    text: $routeURLText
                )
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
                .submitLabel(.go)
                .onSubmit { importLinkIfValid() }
                .font(CadenceFonts.font(size: 14, weight: .regular, voice: .sharp, relativeTo: .body))
                .foregroundStyle(CadenceColors.ink)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(CadenceColors.pod)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(CadenceColors.hairlineSubtle, lineWidth: 1)
                )

                if let err = appState.importError {
                    Text(err)
                        .font(CadenceFonts.font(size: 12, weight: .medium, voice: .sharp, relativeTo: .caption))
                        .foregroundStyle(CadenceColors.beaconRed)
                }

                Button {
                    importLinkIfValid()
                } label: {
                    HStack(spacing: 8) {
                        if appState.isImporting {
                            ProgressView()
                                .tint(hasURL ? CadenceColors.hex("#111111") : teal.primary)
                        }
                        Text(
                            appState.isImporting
                                ? (isFr ? "Importation..." : "Importing...")
                                : (isFr ? "Importer" : "Import Link")
                        )
                        .font(CadenceFonts.font(size: 14, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                    }
                    .foregroundStyle(hasURL ? CadenceColors.hex("#111111") : teal.primary.opacity(0.65))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(hasURL ? CadenceColors.volt : teal.surface.opacity(0.45))
                    .clipShape(Capsule())
                    .overlay(
                        Capsule()
                            .strokeBorder(hasURL ? yellowVest.selectedRing : teal.selectedRing.opacity(0.45), lineWidth: 1.5)
                    )
                }
                .disabled(!hasURL || appState.isImporting)
                .buttonStyle(CadencePressScaleButtonStyle())

                Button {
                    showFileImporter = true
                } label: {
                    HStack(spacing: 12) {
                        CadenceIconBadge(theme: .teal, icon: .upload, size: .md)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(isFr ? "Fichier .GPX, .TCX, .FIT" : "Drop .GPX, .TCX, or .FIT")
                                .font(CadenceFonts.font(size: 13, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                                .foregroundStyle(CadenceColors.ink)
                            Text(isFr ? "Glissez ou parcourez — ouverture directe" : "Drag & drop or browse — launches straight into your ride plan")
                                .font(CadenceFonts.font(size: 11, weight: .regular, voice: .sharp, relativeTo: .caption2))
                                .foregroundStyle(CadenceColors.inkMuted)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        Text(isFr ? "Parcourir" : "Browse")
                            .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                            .foregroundStyle(CadenceColors.ink)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(CadenceColors.card)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .strokeBorder(CadenceColors.hairlineSubtle, lineWidth: 1)
                            )
                    }
                    .padding(12)
                    .background(CadenceColors.pod.opacity(0.7))
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(CadenceColors.laneDashStrong, style: StrokeStyle(lineWidth: 1.2, dash: [5, 4]))
                    )
                }
                .buttonStyle(CadencePressScaleButtonStyle())

                LaneDivider()
                    .padding(.vertical, 2)

                // Disclosure Toggle + Collapsible Composer grouped with spacing: 0
                // so collapsed state keeps exact 18pt symmetric bottom padding inside ConcentricCard.
                VStack(alignment: .leading, spacing: 0) {
                    Button {
                        Task { @MainActor in CadenceHaptics.selection() }
                        withAnimation(CadenceMotion.standardSpring) {
                            isComposerOpen.toggle()
                        }
                    } label: {
                        HStack(spacing: 8) {
                            CadenceKeylineIcon(.sparkles, size: 14)
                                .foregroundStyle(teal.primary)
                            Text(
                                isFr
                                    ? "Pas encore de trace ? Esquisser une sortie rapide"
                                    : "No route yet? Sketch a quick ride from scratch"
                            )
                            .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                            .foregroundStyle(CadenceColors.inkSecondary)
                            .lineLimit(1)
                            Spacer()
                            CadenceKeylineIcon(.chevronDown, size: 14)
                                .foregroundStyle(CadenceColors.inkMuted)
                                .rotationEffect(.degrees(isComposerOpen ? 180 : 0))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(CadenceColors.pod)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    // Complete QuickRideBuilder Composer (Mad-Libs + Locations + Fine-tune/Build + Vibes + 1-Tap Recipes)
                    CadenceCollapsible(isOpen: isComposerOpen) {
                        VStack(alignment: .leading, spacing: 14) {
                            madLibsComposer
                            LaneDivider()
                            locationAndActionsSection
                            vibeTogglesSection
                            LaneDivider()
                            recipesSection
                        }
                        .padding(.top, 14)
                    }
                }
            }
        }
    }

    // MARK: - Mad-Libs 4-Pill Sentence Composer

    private var madLibsComposer: some View {
        let teal = CadenceChipTokens.tokens(for: LayeredTokenTheme.teal)

        return CadenceFlowLayout(spacing: 6, lineSpacing: 8) {
            Text(isFr ? "Je pars sur une" : "I want a")
                .font(CadenceFonts.font(size: 15, weight: .medium, voice: .rounded, relativeTo: .subheadline))
                .foregroundStyle(CadenceColors.ink)

            // Pill 1: Ride Type
            Button {
                showTypePopover = true
            } label: {
                HStack(spacing: 5) {
                    CadenceKeylineIcon(rideType.icon, size: 14)
                    Text(rideType.label(isFr: isFr))
                        .font(CadenceFonts.font(size: 13.5, weight: .semibold, voice: .rounded, relativeTo: .subheadline))
                    CadenceKeylineIcon(.chevronDown, size: 13)
                        .opacity(0.8)
                }
                .foregroundStyle(teal.primary)
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .background(teal.surface)
                .clipShape(Capsule())
                .overlay(Capsule().strokeBorder(teal.selectedRing.opacity(0.4), lineWidth: 1))
            }
            .buttonStyle(CadencePressScaleButtonStyle())
            .popover(isPresented: $showTypePopover) {
                rideTypePopover
                    .presentationCompactAdaptation(.popover)
            }

            Text(isFr ? "de" : "of")
                .font(CadenceFonts.font(size: 15, weight: .medium, voice: .rounded, relativeTo: .subheadline))
                .foregroundStyle(CadenceColors.ink)

            // Pill 2: Distance
            Button {
                customDistanceText = "\(Int(distanceKm.rounded()))"
                showDistancePopover = true
            } label: {
                HStack(spacing: 5) {
                    Text("\(Int(distanceKm.rounded())) km")
                        .font(CadenceFonts.font(size: 13.5, weight: .bold, voice: .rounded, relativeTo: .subheadline, tabular: true))
                    CadenceKeylineIcon(.chevronDown, size: 13)
                        .foregroundStyle(CadenceColors.inkMuted)
                }
                .foregroundStyle(CadenceColors.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(CadenceColors.pod)
                .clipShape(Capsule())
                .overlay(Capsule().strokeBorder(CadenceColors.hairlineSubtle, lineWidth: 1))
            }
            .buttonStyle(CadencePressScaleButtonStyle())
            .popover(isPresented: $showDistancePopover) {
                distancePopover
                    .presentationCompactAdaptation(.popover)
            }

            Text(
                arriveAtMode
                    ? (isFr ? "arrivée pour" : "arriving by")
                    : (isFr ? "prévue" : "leaving")
            )
            .font(CadenceFonts.font(size: 15, weight: .medium, voice: .rounded, relativeTo: .subheadline))
            .foregroundStyle(CadenceColors.ink)

            // Pill 3: Timing
            Button {
                showDeparturePopover = true
            } label: {
                HStack(spacing: 5) {
                    CadenceKeylineIcon(.clock, size: 13.5)
                        .foregroundStyle(teal.primary)
                    Text(departurePillLabel)
                        .font(CadenceFonts.font(size: 13.5, weight: .semibold, voice: .rounded, relativeTo: .subheadline, tabular: true))
                    CadenceKeylineIcon(.chevronDown, size: 13)
                        .foregroundStyle(CadenceColors.inkMuted)
                }
                .foregroundStyle(CadenceColors.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(CadenceColors.pod)
                .clipShape(Capsule())
                .overlay(Capsule().strokeBorder(CadenceColors.hairlineSubtle, lineWidth: 1))
            }
            .buttonStyle(CadencePressScaleButtonStyle())
            .popover(isPresented: $showDeparturePopover) {
                departurePopover
                    .presentationCompactAdaptation(.popover)
            }

            Text(isFr ? "à un rythme" : "at a")
                .font(CadenceFonts.font(size: 15, weight: .medium, voice: .rounded, relativeTo: .subheadline))
                .foregroundStyle(CadenceColors.ink)

            // Pill 4: Pace
            Button {
                showPacePopover = true
            } label: {
                HStack(spacing: 5) {
                    CadenceKeylineIcon(.gauge, size: 13.5)
                        .foregroundStyle(teal.primary)
                    Text(pacePillLabel)
                        .font(CadenceFonts.font(size: 13.5, weight: .semibold, voice: .rounded, relativeTo: .subheadline, tabular: true))
                    CadenceKeylineIcon(.chevronDown, size: 13)
                        .foregroundStyle(CadenceColors.inkMuted)
                }
                .foregroundStyle(CadenceColors.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(CadenceColors.pod)
                .clipShape(Capsule())
                .overlay(Capsule().strokeBorder(CadenceColors.hairlineSubtle, lineWidth: 1))
            }
            .buttonStyle(CadencePressScaleButtonStyle())
            .popover(isPresented: $showPacePopover) {
                pacePopover
                    .presentationCompactAdaptation(.popover)
            }

            if !isFr {
                Text("pace.")
                    .font(CadenceFonts.font(size: 15, weight: .medium, voice: .rounded, relativeTo: .subheadline))
                    .foregroundStyle(CadenceColors.ink)
            }
        }
    }

    // MARK: - Locations + Fine-tune / Build Ride Plan CTAs

    private var locationAndActionsSection: some View {
        let showDestination = !vibeCircularLoop

        return VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(
                    showDestination
                        ? (isFr ? "Départ (A · optionnel)" : "Start (A · optional)")
                        : (isFr ? "Départ (optionnel)" : "Start Location (optional)")
                )
                .font(CadenceFonts.font(size: 11.5, weight: .semibold, voice: .rounded, relativeTo: .caption2))
                .foregroundStyle(CadenceColors.inkSecondary)

                TextField(
                    isFr ? "Ville ou adresse (ex : Lyon, Annecy…)" : "City or trailhead (e.g. Portland, Ghent…)",
                    text: $startLocationText
                )
                .font(CadenceFonts.font(size: 14, weight: .regular, voice: .sharp, relativeTo: .body))
                .foregroundStyle(CadenceColors.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(CadenceColors.pod)
                .clipShape(RoundedRectangle(cornerRadius: CadenceGeometry.podRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: CadenceGeometry.podRadius, style: .continuous)
                        .strokeBorder(CadenceColors.hairlineSubtle, lineWidth: 1)
                )
            }

            if showDestination {
                VStack(alignment: .leading, spacing: 4) {
                    Text(isFr ? "Destination (B · optionnel)" : "Destination (B · optional)")
                        .font(CadenceFonts.font(size: 11.5, weight: .semibold, voice: .rounded, relativeTo: .caption2))
                        .foregroundStyle(CadenceColors.inkSecondary)

                    TextField(
                        isFr ? "Bureau, gare, adresse…" : "Work, station, address…",
                        text: $destLocationText
                    )
                    .font(CadenceFonts.font(size: 14, weight: .regular, voice: .sharp, relativeTo: .body))
                    .foregroundStyle(CadenceColors.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(CadenceColors.pod)
                    .clipShape(RoundedRectangle(cornerRadius: CadenceGeometry.podRadius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: CadenceGeometry.podRadius, style: .continuous)
                            .strokeBorder(CadenceColors.hairlineSubtle, lineWidth: 1)
                    )
                }
            }

            HStack(spacing: 10) {
                Button {
                    Task {
                        if let trip = await createTripFromComposer() {
                            appState.activeTripId = trip.id
                            appState.activeSheet = .tripSetup
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        CadenceKeylineIcon(.slidersHorizontal, size: 15)
                        Text(isFr ? "Affiner" : "Fine-tune")
                            .font(CadenceFonts.font(size: 13, weight: .semibold, voice: .rounded, relativeTo: .caption))
                    }
                    .foregroundStyle(CadenceColors.ink)
                    .frame(maxWidth: .infinity, minHeight: 42)
                    .background(CadenceColors.pod)
                    .clipShape(Capsule())
                    .overlay(Capsule().strokeBorder(CadenceColors.hairlineSubtle, lineWidth: 1))
                }
                .buttonStyle(CadencePressScaleButtonStyle())
                .disabled(isBuildingComposerTrip)

                Button {
                    Task {
                        if let trip = await createTripFromComposer() {
                            isComposerOpen = false
                            appState.navigationPath.append(.ridePlan(tripId: trip.id))
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        if isBuildingComposerTrip {
                            ProgressView()
                                .controlSize(.small)
                                .tint(CadenceColors.hex("#111111"))
                        } else {
                            CadenceKeylineIcon(.bike, size: 15)
                        }
                        Text(
                            isBuildingComposerTrip
                                ? (isFr ? "Traçage…" : "Routing…")
                                : (isFr ? "Créer mon plan" : "Build Ride Plan")
                        )
                            .font(CadenceFonts.font(size: 13, weight: .bold, voice: .rounded, relativeTo: .caption))
                    }
                    .foregroundStyle(CadenceColors.hex("#111111"))
                    .frame(maxWidth: .infinity, minHeight: 42)
                    .background(CadenceColors.volt)
                    .clipShape(Capsule())
                    .overlay(Capsule().strokeBorder(Color.black.opacity(0.1), lineWidth: 1))
                }
                .buttonStyle(CadencePressScaleButtonStyle())
                .disabled(isBuildingComposerTrip)
            }
        }
    }

    // MARK: - 3 Vibe Toggles (Bakery stop · Circular loop · Light pack)

    private var vibeTogglesSection: some View {
        CadenceFlowLayout(spacing: 6, lineSpacing: 8) {
            CadenceChip(isFr ? "Arrêt boulangerie" : "Bakery stop", theme: .teal, icon: .baguette, isSelected: vibeBakeryStop) {
                vibeBakeryStop.toggle()
            }
            CadenceChip(isFr ? "Boucle" : "Circular loop", theme: .teal, icon: .refreshCw, isSelected: vibeCircularLoop) {
                vibeCircularLoop.toggle()
            }
            CadenceChip(isFr ? "Sac léger" : "Light pack", theme: .teal, icon: .feather, isSelected: vibeLightPack) {
                vibeLightPack.toggle()
            }
        }
    }

    // MARK: - 1-Tap Ride Recipes Carousel

    private var recipesSection: some View {
        let teal = CadenceChipTokens.tokens(for: LayeredTokenTheme.teal)
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(isFr ? "RECETTES EN 1 CLIC" : "1-TAP RIDE RECIPES")
                    .font(CadenceFonts.font(size: 11, weight: .bold, voice: .rounded, relativeTo: .caption2))
                    .tracking(0.5)
                    .foregroundStyle(CadenceColors.inkMuted)
                Spacer()
                Text(isFr ? "Ouvre le plan instantanément" : "Launches straight into ride plan")
                    .font(CadenceFonts.font(size: 11, weight: .regular, voice: .sharp, relativeTo: .caption2))
                    .foregroundStyle(CadenceColors.inkMuted)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(RideRecipePreset.all) { recipe in
                        Button {
                            Task {
                                if let trip = await createTripFromRecipe(recipe) {
                                    isComposerOpen = false
                                    appState.navigationPath.append(.ridePlan(tripId: trip.id))
                                }
                            }
                        } label: {
                            HStack(spacing: 10) {
                                CadenceKeylineIcon(recipe.typeId.icon, size: 16)
                                    .foregroundStyle(teal.primary)
                                    .frame(width: 32, height: 32)
                                    .background(teal.surface)
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                                VStack(alignment: .leading, spacing: 1) {
                                    Text(isFr ? recipe.titleFr : recipe.titleEn)
                                        .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption))
                                        .foregroundStyle(CadenceColors.ink)
                                    Text(recipe.meta)
                                        .font(CadenceFonts.font(size: 11, weight: .regular, voice: .sharp, relativeTo: .caption2, tabular: true))
                                        .foregroundStyle(CadenceColors.inkSecondary)
                                }

                                CadenceKeylineIcon(.arrowRight, size: 13)
                                    .foregroundStyle(CadenceColors.inkMuted)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(CadenceColors.pod)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.horizontal, -16)
        }
    }

    // MARK: - Composer Popovers

    private var rideTypePopover: some View {
        let teal = CadenceChipTokens.tokens(for: LayeredTokenTheme.teal)
        return VStack(alignment: .leading, spacing: 4) {
            ForEach(QuickRideTypeId.allCases, id: \.self) { opt in
                let selected = opt == rideType
                Button {
                    rideType = opt
                    customSpeedKmH = opt.defaultSpeedKmH
                    pacePreset = opt == .sport ? .brisk : .steady
                    if opt == .commute {
                        vibeCircularLoop = false
                        distanceKm = 15
                        arriveAtMode = true
                        departurePreset = .tomorrow09
                    } else {
                        vibeCircularLoop = true
                    }
                    showTypePopover = false
                } label: {
                    HStack(spacing: 10) {
                        CadenceKeylineIcon(opt.icon, size: 15)
                        Text(opt.label(isFr: isFr))
                            .font(CadenceFonts.font(size: 14, weight: selected ? .bold : .medium, voice: .rounded, relativeTo: .subheadline))
                        Spacer()
                        if selected {
                            CadenceKeylineIcon(.check, size: 14)
                        }
                    }
                    .foregroundStyle(selected ? teal.primary : CadenceColors.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(selected ? teal.surface : .clear)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(10)
        .frame(width: 230)
    }

    private var distancePopover: some View {
        let presets: [Double] = rideType == .commute ? [10, 15, 30, 60] : [15, 30, 60, 100]
        return VStack(alignment: .leading, spacing: 10) {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(presets, id: \.self) { km in
                    CadenceChip("\(Int(km)) km", theme: .teal, isSelected: distanceKm == km) {
                        distanceKm = km
                        showDistancePopover = false
                    }
                }
            }
            LaneDivider()
            HStack(spacing: 8) {
                TextField("km", text: $customDistanceText)
                    .keyboardType(.numberPad)
                    .font(CadenceFonts.font(size: 14, weight: .regular, voice: .sharp, relativeTo: .body))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(CadenceColors.pod)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                Button("OK") {
                    if let val = Double(customDistanceText), val >= 3 {
                        distanceKm = min(400, max(3, val.rounded()))
                    }
                    showDistancePopover = false
                }
                .font(CadenceFonts.font(size: 13, weight: .bold, voice: .rounded, relativeTo: .caption))
                .foregroundStyle(CadenceColors.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(CadenceColors.pod)
                .clipShape(Capsule())
            }
        }
        .padding(12)
        .frame(width: 240)
    }

    private var departurePopover: some View {
        let teal = CadenceChipTokens.tokens(for: LayeredTokenTheme.teal)
        let presets: [(id: QuickDeparturePresetId, label: String)] = arriveAtMode
            ? [
                (.tomorrow09, isFr ? "Demain · 09:00" : "Tomorrow · 09:00"),
                (.weekday09, isFr ? "Prochain ouvré · 09:00" : "Next weekday · 09:00"),
                (.todayNextHour, isFr ? "Aujourd'hui · \(nextHourHHMM())" : "Today · \(nextHourHHMM())"),
            ]
            : [
                (.todayNextHour, isFr ? "Aujourd'hui · \(nextHourHHMM())" : "Today · \(nextHourHHMM())"),
                (.tomorrow08, isFr ? "Demain · 08:00" : "Tomorrow · 08:00"),
                (.sat0830, isFr ? "Sam · 08:30" : "Sat · 08:30"),
            ]

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                Button {
                    withAnimation(CadenceMotion.standardSpring) {
                        arriveAtMode = true
                    }
                } label: {
                    Text(isFr ? "Arrivée à" : "Arrive by")
                        .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(arriveAtMode ? CadenceColors.ink : CadenceColors.inkSecondary)
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .background(arriveAtMode ? teal.surface : .clear)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)

                Button {
                    withAnimation(CadenceMotion.standardSpring) {
                        arriveAtMode = false
                    }
                } label: {
                    Text(isFr ? "Départ à" : "Depart at")
                        .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(!arriveAtMode ? CadenceColors.ink : CadenceColors.inkSecondary)
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .background(!arriveAtMode ? teal.surface : .clear)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(4)
            .background(CadenceColors.pod)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            ForEach(presets, id: \.id) { item in
                let selected = departurePreset == item.id
                Button {
                    departurePreset = item.id
                    showDeparturePopover = false
                } label: {
                    HStack(spacing: 8) {
                        CadenceKeylineIcon(.calendar, size: 14)
                        Text(item.label)
                            .font(CadenceFonts.font(size: 13.5, weight: selected ? .semibold : .regular, voice: .rounded, relativeTo: .subheadline, tabular: true))
                        Spacer()
                        if selected { CadenceKeylineIcon(.check, size: 14) }
                    }
                    .foregroundStyle(selected ? teal.primary : CadenceColors.ink)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(selected ? teal.surface : .clear)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            LaneDivider()
            HStack {
                Text(isFr ? "Heure perso" : "Custom time")
                    .font(CadenceFonts.font(size: 11.5, weight: .medium, voice: .sharp, relativeTo: .caption2))
                    .foregroundStyle(CadenceColors.inkMuted)
                Spacer()
                TextField("08:30", text: $customTimeText)
                    .multilineTextAlignment(.trailing)
                    .font(CadenceFonts.font(size: 13, weight: .semibold, voice: .rounded, relativeTo: .caption, tabular: true))
                    .frame(width: 72)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(CadenceColors.pod)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .onChange(of: customTimeText) { _, _ in
                        departurePreset = .custom
                    }
            }
        }
        .padding(12)
        .frame(width: 260)
    }

    private var pacePopover: some View {
        let teal = CadenceChipTokens.tokens(for: LayeredTokenTheme.teal)
        return VStack(alignment: .leading, spacing: 6) {
            ForEach([QuickPacePresetId.easy, .steady, .brisk, .fast], id: \.self) { opt in
                let selected = pacePreset == opt
                Button {
                    pacePreset = opt
                    customSpeedKmH = opt.speedKmH
                    showPacePopover = false
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(opt.label(isFr: isFr))
                                .font(CadenceFonts.font(size: 13.5, weight: .semibold, voice: .rounded, relativeTo: .subheadline))
                            Text(opt.hint(isFr: isFr))
                                .font(CadenceFonts.font(size: 11, weight: .regular, voice: .sharp, relativeTo: .caption2))
                                .foregroundStyle(CadenceColors.inkMuted)
                        }
                        Spacer()
                        Text("\(Int(opt.speedKmH)) km/h")
                            .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption, tabular: true))
                    }
                    .foregroundStyle(selected ? teal.primary : CadenceColors.ink)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(selected ? teal.surface : .clear)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            LaneDivider()

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(isFr ? "Vitesse perso" : "Custom target speed")
                        .font(CadenceFonts.font(size: 11, weight: .medium, voice: .sharp, relativeTo: .caption2))
                        .foregroundStyle(CadenceColors.inkSecondary)
                    Spacer()
                    Text("\(Int(customSpeedKmH.rounded())) km/h")
                        .font(CadenceFonts.font(size: 11.5, weight: .bold, voice: .rounded, relativeTo: .caption2, tabular: true))
                        .foregroundStyle(CadenceColors.ink)
                }
                PelotonSlider(
                    value: Binding(
                        get: { customSpeedKmH },
                        set: { val in
                            customSpeedKmH = val
                            pacePreset = .custom
                        }
                    ),
                    in: 10...45,
                    step: 1,
                    label: "Custom target speed"
                )
            }
        }
        .padding(12)
        .frame(width: 260)
    }

    // MARK: - Composer Helpers & Trip Creation

    private var departurePillLabel: String {
        switch departurePreset {
        case .todayNextHour: return isFr ? "Aujourd'hui · \(nextHourHHMM())" : "Today · \(nextHourHHMM())"
        case .tomorrow08: return isFr ? "Demain · 08:00" : "Tomorrow · 08:00"
        case .tomorrow09: return isFr ? "Demain · 09:00" : "Tomorrow · 09:00"
        case .weekday09: return isFr ? "Prochain ouvré · 09:00" : "Next weekday · 09:00"
        case .sat0830: return isFr ? "Sam · 08:30" : "Sat · 08:30"
        case .custom: return customTimeText
        }
    }

    private var pacePillLabel: String {
        if pacePreset == .custom {
            return isFr ? "Perso · \(Int(customSpeedKmH.rounded())) km/h" : "Custom · \(Int(customSpeedKmH.rounded())) km/h"
        }
        return "\(pacePreset.label(isFr: isFr)) · \(Int(pacePreset.speedKmH)) km/h"
    }

    private func nextHourHHMM() -> String {
        let next = (Calendar.current.component(.hour, from: Date()) + 1) % 24
        return String(format: "%02d:00", next)
    }

    private func resolvedScheduleDateAndTime() -> (date: String, time: String) {
        let cal = Calendar.current
        let today = Date()
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        fmt.locale = Locale(identifier: "en_US_POSIX")
        switch departurePreset {
        case .todayNextHour:
            return (fmt.string(from: today), nextHourHHMM())
        case .tomorrow08:
            return (fmt.string(from: cal.date(byAdding: .day, value: 1, to: today) ?? today), "08:00")
        case .tomorrow09:
            return (fmt.string(from: cal.date(byAdding: .day, value: 1, to: today) ?? today), "09:00")
        case .weekday09:
            return (fmt.string(from: cal.date(byAdding: .day, value: 1, to: today) ?? today), "09:00")
        case .sat0830:
            let wd = cal.component(.weekday, from: today) // 7 = Saturday
            let offset = (7 - wd + 7) % 7
            let sat = cal.date(byAdding: .day, value: offset == 0 ? 7 : offset, to: today) ?? today
            return (fmt.string(from: sat), "08:30")
        case .custom:
            return (fmt.string(from: cal.date(byAdding: .day, value: 1, to: today) ?? today), customTimeText)
        }
    }

    private func createTripFromComposer() async -> TripProfile? {
        guard !isBuildingComposerTrip else { return nil }
        isBuildingComposerTrip = true
        defer { isBuildingComposerTrip = false }

        let sched = resolvedScheduleDateAndTime()
        let origin = startLocationText.trimmingCharacters(in: .whitespacesAndNewlines)
        let dest = destLocationText.trimmingCharacters(in: .whitespacesAndNewlines)
        let chips = Array(Set(rideType.baseChips + (vibeBakeryStop ? ["coffee-stop"] : [])))
        let luggage = vibeLightPack ? 0.5 : rideType.defaultLuggageKg

        var resolvedCoords: [LatLon]? = nil
        var resolvedDistKm: Double = distanceKm
        var resolvedGainM: Double = distanceKm * 7.5
        var resolvedLossM: Double? = nil
        var resolvedElevationProfile: [ElevationProfilePoint]? = nil
        var resolvedOriginCoords: LatLon? = nil
        var resolvedDestCoords: LatLon? = nil
        var resolvedCueSheet: [RouteCueStep]? = nil
        var resolvedRouteMode: String = vibeCircularLoop ? "manual-radius" : "corridor"
        var resolvedRadiusMeters: Double? = vibeCircularLoop ? max(1000.0, (distanceKm / 2.0) * 1000.0) : nil

        if vibeCircularLoop && !origin.isEmpty {
            if let loopResult = try? await appState.routingService.generateBikeLoopRoute(
                originText: origin,
                targetDistanceKm: distanceKm,
                shape: .loop,
                bearingDeg: 45.0,
                lang: appState.lang
            ), loopResult.route.coordinates.count >= 2 {
                resolvedCoords = loopResult.route.coordinates
                resolvedDistKm = (loopResult.route.distanceKm * 10.0).rounded() / 10.0
                resolvedOriginCoords = loopResult.originCoordinates
                resolvedDestCoords = loopResult.originCoordinates
                resolvedCueSheet = loopResult.route.cueSheet
                resolvedRouteMode = "corridor"
                resolvedRadiusMeters = nil

                if let dem = await appState.elevationService.fetchDemElevationProfile(
                    coordinates: loopResult.route.coordinates,
                    totalDistanceKm: loopResult.route.distanceKm
                ) {
                    resolvedGainM = Double(dem.elevationGainM)
                    resolvedLossM = Double(dem.elevationLossM)
                    resolvedElevationProfile = dem.elevationProfile
                } else {
                    resolvedGainM = Double(loopResult.route.elevationGainM ?? (resolvedDistKm * 6.5))
                }
            }
        } else if !vibeCircularLoop && !origin.isEmpty && !dest.isEmpty {
            if let corridorResult = try? await appState.routingService.calculateAutoBikeRoute(
                originText: origin,
                destText: dest,
                lang: appState.lang
            ), corridorResult.coordinates.count >= 2 {
                resolvedCoords = corridorResult.coordinates
                resolvedDistKm = (corridorResult.distanceKm * 10.0).rounded() / 10.0
                resolvedOriginCoords = corridorResult.coordinates.first
                resolvedDestCoords = corridorResult.coordinates.last
                resolvedCueSheet = corridorResult.cueSheet
                resolvedRouteMode = "corridor"
                resolvedRadiusMeters = nil

                if let dem = await appState.elevationService.fetchDemElevationProfile(
                    coordinates: corridorResult.coordinates,
                    totalDistanceKm: corridorResult.distanceKm
                ) {
                    resolvedGainM = Double(dem.elevationGainM)
                    resolvedLossM = Double(dem.elevationLossM)
                    resolvedElevationProfile = dem.elevationProfile
                } else {
                    resolvedGainM = Double(corridorResult.elevationGainM ?? (resolvedDistKm * 6.5))
                }
            }
        }

        let title: String = {
            if !origin.isEmpty && !dest.isEmpty && !vibeCircularLoop {
                return "\(origin) → \(dest)"
            }
            if !origin.isEmpty && vibeCircularLoop {
                let shortOrigin = origin.split(separator: ",").first.map(String.init)?.trimmingCharacters(in: .whitespaces) ?? origin
                return isFr
                    ? "\(shortOrigin) · Boucle \(Int(resolvedDistKm.rounded())) km"
                    : "\(shortOrigin) · \(Int(resolvedDistKm.rounded())) km Loop"
            }
            if !origin.isEmpty {
                return "\(origin) \(rideType.label(isFr: isFr))"
            }
            return "\(rideType.label(isFr: isFr)) · \(Int(resolvedDistKm.rounded())) km"
        }()

        let activeBike = BikeSpecsCatalog.getActiveBike(appState.riderSpecs)
        let trip = TripProfile(
            departureDate: sched.date,
            departureTime: sched.time,
            id: "trip-\(UUID().uuidString.prefix(8).lowercased())",
            name: title,
            tag: rideType.tag,
            description: "\(Int(resolvedDistKm.rounded())) km · \(Int(customSpeedKmH.rounded())) km/h",
            physics: PhysicsParams(
                luggageWeightKg: luggage,
                riderWeightKg: appState.riderSpecs.riderWeightKg,
                bikeWeightKg: activeBike.weightKg,
                gearWeightKg: luggage,
                cda: activeBike.cda,
                crr: activeBike.crr
            ),
            route: RouteParams(
                elevationGainM: resolvedGainM,
                elevationLossM: resolvedLossM,
                origin: origin.isEmpty ? (isFr ? "Départ local" : "Local start") : origin,
                destination: vibeCircularLoop
                    ? (origin.isEmpty ? (isFr ? "Boucle \(Int(resolvedDistKm.rounded())) km" : "\(Int(resolvedDistKm.rounded())) km Loop") : origin)
                    : (dest.isEmpty ? (isFr ? "Arrivée" : "Destination") : dest),
                distanceKm: resolvedDistKm,
                targetSpeedKmH: customSpeedKmH,
                coordinates: resolvedCoords,
                routeMode: resolvedRouteMode,
                originCoords: resolvedOriginCoords,
                destCoords: resolvedDestCoords,
                radiusMeters: resolvedRadiusMeters,
                elevationProfile: resolvedElevationProfile,
                cueSheet: resolvedCueSheet
            ),
            office: OfficeConstraints(
                shiftStartTime: arriveAtMode ? sched.time : "12:00",
                targetGateArrivalTime: arriveAtMode ? sched.time : "11:30"
            ),
            customChips: chips,
            arriveAtMode: arriveAtMode
        )
        await appState.saveTrip(trip)
        return trip
    }

    private func createTripFromRecipe(_ recipe: RideRecipePreset) async -> TripProfile? {
        let sched = resolvedScheduleDateAndTime()
        let activeBike = BikeSpecsCatalog.getActiveBike(appState.riderSpecs)
        let coords = SampleTrips.gravelLoop.route.coordinates ?? []
        let trip = TripProfile(
            departureDate: sched.date,
            departureTime: "08:30",
            id: "trip-\(UUID().uuidString.prefix(8).lowercased())",
            name: isFr ? recipe.titleFr : recipe.titleEn,
            tag: recipe.typeId.tag,
            description: "\(isFr ? recipe.titleFr : recipe.titleEn) (\(recipe.meta))",
            physics: PhysicsParams(
                luggageWeightKg: recipe.luggageKg,
                riderWeightKg: appState.riderSpecs.riderWeightKg,
                bikeWeightKg: activeBike.weightKg,
                gearWeightKg: recipe.luggageKg,
                cda: activeBike.cda,
                crr: activeBike.crr
            ),
            route: RouteParams(
                elevationGainM: recipe.distanceKm * 7.0,
                origin: isFr ? "Départ local" : "Local start",
                destination: recipe.circular ? (isFr ? "Boucle \(Int(recipe.distanceKm)) km" : "\(Int(recipe.distanceKm)) km Loop") : (isFr ? "Destination" : "Work"),
                distanceKm: recipe.distanceKm,
                targetSpeedKmH: recipe.speedKmH,
                coordinates: coords,
                routeMode: "corridor"
            ),
            customChips: recipe.chips,
            arriveAtMode: !recipe.circular
        )
        await appState.saveTrip(trip)
        return trip
    }

    private func importLinkIfValid() {
        let trimmed = routeURLText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !appState.isImporting else { return }
        Task {
            if let trip = await appState.importRouteFromURL(trimmed) {
                routeURLText = ""
                if trip.route.distanceKm >= CadenceAppState.longRoutePromptThresholdKm {
                    appState.pendingLongRouteTrip = trip
                    appState.slicerInitialDays = nil
                    appState.activeSheet = .longRouteChoice
                } else {
                    appState.navigationPath.append(.ridePlan(tripId: trip.id))
                }
            }
        }
    }

    // MARK: - Collectible Ride Passport Preview Card

    private var ridePassportCard: some View {
        let booklet = RidePassportEngine.buildBooklet(
            trips: appState.trips,
            riderSpecs: appState.riderSpecs,
            riderName: appState.userProfile.name,
            lang: appState.lang
        )
        let summary = booklet.summary
        let previewStamps = Array(booklet.stamps.prefix(2))

        return Button {
            Task { @MainActor in CadenceHaptics.selection() }
            appState.navigationPath.append(.ridePassport(initialTripId: nil))
        } label: {
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Text(isFr ? "CARNET DE ROUTE" : "RIDE PASSPORT")
                            .font(CadenceFonts.font(size: 10, weight: .heavy, voice: .rounded, relativeTo: .caption2))
                            .tracking(1.1)
                            .foregroundStyle(PassportBookColors.coverFoilSecondary)

                        if summary.stampedCount > 0 {
                            Text("\(summary.stampedCount)")
                                .font(CadenceFonts.font(size: 10, weight: .heavy, voice: .rounded, relativeTo: .caption2, tabular: true))
                                .foregroundStyle(CadenceColors.hex("#111111"))
                                .padding(.horizontal, 6.5)
                                .padding(.vertical, 2)
                                .background(CadenceColors.volt)
                                .clipShape(Capsule())
                        }
                    }

                    Text(
                        summary.stampedCount > 0
                            ? (isFr ? "Tes tampons de sortie" : "Your vintage ride stamps")
                            : (isFr ? "Tamponne tes sorties" : "Collect inked ride stamps")
                    )
                    .font(CadenceFonts.font(size: 16, weight: .bold, voice: .rounded, relativeTo: .headline))
                    .foregroundStyle(PassportBookColors.coverFoilPrimary)
                    .multilineTextAlignment(.leading)

                    if summary.stampedCount > 0 {
                        HStack(spacing: 4) {
                            Text("\(Int(summary.totalDistanceKm.rounded())) km · +\(summary.totalElevationGainM) m ·")
                            CadenceKeylineIcon(.croissant, size: 12)
                            Text(String(format: "%.1f", summary.totalCroissantsEarned))
                        }
                        .font(CadenceFonts.font(size: 12, weight: .regular, voice: .sharp, relativeTo: .caption, tabular: true))
                        .foregroundStyle(PassportBookColors.coverFoilSecondary)
                        .lineLimit(1)
                    } else {
                        Text(isFr ? "Routes, croissants & souvenirs à encrer" : "Route silhouettes, croissants & ride notes")
                            .font(CadenceFonts.font(size: 12, weight: .regular, voice: .sharp, relativeTo: .caption))
                            .foregroundStyle(PassportBookColors.coverFoilSecondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }

                    HStack(spacing: 4) {
                        Text(isFr ? "Ouvrir le carnet" : "Open passport")
                            .font(CadenceFonts.font(size: 11.5, weight: .semibold, voice: .rounded, relativeTo: .caption))
                        CadenceKeylineIcon(.chevronRight, size: 12)
                    }
                    .foregroundStyle(PassportBookColors.coverFoilPrimary)
                    .padding(.top, 2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                // Overlapping tactile mini-stamp preview sitting on a warm paper corner
                ZStack {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(PassportPaperPalette.pageBackground)
                        .frame(width: 96, height: 96)
                        .overlay(
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .strokeBorder(
                                    PassportPaperPalette.pageRule,
                                    style: StrokeStyle(lineWidth: 1, dash: [3, 3])
                                )
                                .padding(4)
                        )

                    if let first = previewStamps.first {
                        if previewStamps.count > 1 {
                            VintageStampArtworkView(
                                stamp: previewStamps[1],
                                isGhost: !previewStamps[1].isStamped,
                                lang: appState.lang,
                                applyNaturalTilt: false
                            )
                            .frame(maxWidth: 66, maxHeight: 56)
                            .offset(x: 12, y: 12)
                            .rotationEffect(.degrees(7))
                            .opacity(0.68)
                        }

                        VintageStampArtworkView(
                            stamp: first,
                            isGhost: false,
                            lang: appState.lang,
                            applyNaturalTilt: false,
                            lightTilt: CGPoint(x: 0.24, y: -0.18)
                        )
                        .frame(maxWidth: 80, maxHeight: 68)
                        .offset(x: previewStamps.count > 1 ? -6 : 0, y: previewStamps.count > 1 ? -5 : 0)
                        .rotationEffect(.degrees(-5))
                    } else {
                        CadenceKeylineIcon(.sparkles, size: 26)
                            .foregroundStyle(PassportInkColor.rose.color)
                    }
                }
                .shadow(color: .black.opacity(0.18), radius: 8, x: 0, y: 4)
            }
            .padding(16)
            .background(PassportBookColors.coverLinen)
            .clipShape(RoundedRectangle(cornerRadius: CadenceGeometry.cardRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CadenceGeometry.cardRadius - 6, style: .continuous)
                    .strokeBorder(
                        PassportBookColors.coverFoilPrimary.opacity(0.22),
                        style: StrokeStyle(lineWidth: 1, dash: [5, 4])
                    )
                    .padding(6)
            )
            .overlay(
                RoundedRectangle(cornerRadius: CadenceGeometry.cardRadius, style: .continuous)
                    .strokeBorder(PassportBookColors.coverBorder, lineWidth: 1)
            )
        }
        .buttonStyle(CadencePressScaleButtonStyle())
    }

    // MARK: - Cycling Multi-Tool Card (Natural Wrapping FlowLayout, Zero Truncation)

    private var multiToolCard: some View {
        ConcentricCard(padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 12) {
                    CadenceIconBadge(theme: .yellowVest, icon: .briefcase, size: .md, shape: .rounded)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(isFr ? "Multi-Tool vélo" : "Cycling Multi-Tool")
                            .font(CadenceFonts.font(size: 15, weight: .bold, voice: .rounded, relativeTo: .headline))
                            .foregroundStyle(CadenceColors.ink)
                        Text(isFr ? "Sans compte · 100 % hors ligne" : "No login · 100% offline")
                            .font(CadenceFonts.font(size: 11.5, weight: .regular, voice: .sharp, relativeTo: .caption))
                            .foregroundStyle(CadenceColors.inkMuted)
                    }

                    Spacer()

                    Button {
                        Task { @MainActor in CadenceHaptics.selection() }
                        appState.navigationPath.append(.multiTool(initialTab: nil))
                    } label: {
                        HStack(spacing: 4) {
                            Text(isFr ? "Tout voir" : "All tools")
                                .font(CadenceFonts.font(size: 11.5, weight: .semibold, voice: .rounded, relativeTo: .caption))
                            CadenceKeylineIcon(.chevronRight, size: 13)
                        }
                        .foregroundStyle(CadenceColors.ink)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(CadenceColors.pod)
                        .clipShape(Capsule())
                        .overlay(Capsule().strokeBorder(CadenceColors.hairlineSubtle, lineWidth: 1))
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                }

                // Natural wrapping flex-wrap layout — pills never clip!
                CadenceFlowLayout(spacing: 8, lineSpacing: 8) {
                    toolQuickPill(
                        title: isFr ? "Nutrition & bidons" : "Fuel & bottles",
                        icon: .utensils,
                        theme: .emerald,
                        tab: .fuelPlan
                    )
                    toolQuickPill(
                        title: isFr ? "Sens du vent" : "Flip my loop",
                        icon: .wind,
                        theme: .sky,
                        tab: .flipLoop
                    )
                    toolQuickPill(
                        title: isFr ? "Eau & boulangeries" : "Water & bakeries",
                        icon: .droplets,
                        theme: .teal,
                        tab: .waterBakery
                    )
                    toolQuickPill(
                        title: isFr ? "Sticker cadre" : "Stem sticker",
                        icon: .scissors,
                        theme: .yellowVest,
                        tab: .stemSticker
                    )
                }
            }
        }
    }

    private func toolQuickPill(
        title: String,
        icon: CadenceIconName,
        theme: LayeredTokenTheme,
        tab: MultiToolTab
    ) -> some View {
        let tokens = CadenceChipTokens.tokens(for: theme)
        return Button {
            Task { @MainActor in CadenceHaptics.selection() }
            appState.navigationPath.append(.multiTool(initialTab: tab))
        } label: {
            HStack(spacing: 6) {
                CadenceKeylineIcon(icon, size: 14)
                Text(title)
                    .font(CadenceFonts.font(size: 12.5, weight: .semibold, voice: .rounded, relativeTo: .caption))
                    .lineLimit(1)
            }
            .foregroundStyle(tokens.primary)
            .padding(.horizontal, 13)
            .frame(minHeight: 40)
            .background(tokens.surface)
            .clipShape(Capsule())
        }
        .buttonStyle(CadencePressScaleButtonStyle())
    }
}

// MARK: - CompactTripCarouselCard (Exact Web Mobile Layout + Keyline Icons)

private struct CompactTripCarouselCard: View {
    let trip: TripProfile
    let riderSpecs: RiderBikeSpecs
    let lang: CadenceLang
    let onTap: () -> Void

    private var isFr: Bool { lang == .fr }

    var body: some View {
        let physics = PhysicsEngine.calculatePhysics(
            physics: trip.physics,
            route: trip.route,
            weather: trip.weather,
            lang: lang,
            ftpOverride: riderSpecs.ftpWatts,
            riderSpecs: riderSpecs
        )
        let checklist = RideReadinessEngine.buildEffectiveChecklist(trip, riderSpecs: riderSpecs, lang: lang)
        let checkedIds = Set(trip.checklist.filter(\.checked).map(\.id))
        let checkedCount = checklist.filter { checkedIds.contains($0.id) }.count
        let totalChecklist = max(1, checklist.count)
        let durationMin = max(5, Int((trip.route.distanceKm / max(8.0, physics.effectiveSpeedKmH) * 60.0).rounded()))
        let customCount = (trip.customChips ?? []).count
        let dateBadge = countdownBadge(for: trip.departureDate)
        let style = rideStyleInfo(trip.tag)

        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 0) {
                CadenceFlowLayout(spacing: 6, lineSpacing: 6) {
                    CadenceBadge(
                        dateBadge.text,
                        theme: dateBadge.theme,
                        icon: .calendar,
                        size: .md
                    )

                    if physics.goStatus != "GO" {
                        CadenceBadge(
                            physics.goStatus == "CAUTION"
                                ? (isFr ? "Attention" : "Heads up")
                                : (isFr ? "Difficile" : "Tough"),
                            theme: physics.goStatus == "CAUTION" ? .amber : .rose,
                            size: .md
                        )
                    } else {
                        CadenceBadge(style.label, theme: style.theme, icon: style.icon, size: .md)
                    }
                }

                Spacer(minLength: 14)

                HStack(alignment: .bottom, spacing: 10) {
                    VStack(alignment: .leading, spacing: 7) {
                        Text(trip.name)
                            .font(CadenceFonts.font(size: 14.5, weight: .semibold, voice: .rounded, relativeTo: .subheadline))
                            .tracking(-0.15)
                            .foregroundStyle(CadenceColors.ink)
                            .multilineTextAlignment(.leading)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)

                        Text(
                            isFr
                                ? "\(customCount) personnalisation\(customCount > 1 ? "s" : "")"
                                : "\(customCount) customization\(customCount == 1 ? "" : "s")"
                        )
                        .font(CadenceFonts.font(size: 11, weight: .medium, voice: .sharp, relativeTo: .caption2, tabular: true))
                        .foregroundStyle(CadenceColors.inkSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(CadenceColors.pod)
                        .clipShape(Capsule())
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(alignment: .trailing, spacing: 2) {
                        Text(String(format: "%.1f km/h", physics.effectiveSpeedKmH))
                            .font(CadenceFonts.font(size: 12.5, weight: .semibold, voice: .rounded, relativeTo: .caption, tabular: true))
                            .foregroundStyle(CadenceColors.ink)
                        Text("~\(durationMin) min")
                            .font(CadenceFonts.font(size: 11.5, weight: .regular, voice: .sharp, relativeTo: .caption2, tabular: true))
                            .foregroundStyle(CadenceColors.inkMuted)
                        Text(isFr ? "\(checkedCount)/\(totalChecklist) prêt" : "\(checkedCount)/\(totalChecklist) ready")
                            .font(CadenceFonts.font(size: 11.5, weight: .medium, voice: .rounded, relativeTo: .caption2, tabular: true))
                            .foregroundStyle(CadenceColors.inkSecondary)
                            .padding(.top, 2)
                    }
                }
            }
            .padding(14)
            .frame(minWidth: 268, maxWidth: 268, minHeight: 132, maxHeight: .infinity, alignment: .topLeading)
            .background(CadenceColors.card)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(CadenceColors.hairline, lineWidth: 1)
            )
        }
        .buttonStyle(CadencePressScaleButtonStyle())
    }

    private func rideStyleInfo(_ tag: String) -> (label: String, theme: LayeredTokenTheme, icon: CadenceIconName) {
        switch tag.uppercased() {
        case "COMMUTE", "VÉLOTAF":
            return (isFr ? "VÉLOTAF" : "COMMUTE", .sky, .briefcase)
        case "SPORT", "SPORTIVE":
            return ("SPORTIVE", .emerald, .compass)
        case "BIKEPACKING":
            return ("BIKEPACKING", .amber, .tent)
        case "ESCAPADE", "GRAVEL":
            return ("ESCAPADE", .emerald, .compass)
        default:
            return (tag.uppercased(), .purple, .compass)
        }
    }

    private func countdownBadge(for dateStr: String?) -> (text: String, theme: LayeredTokenTheme) {
        guard let dateStr else {
            return (isFr ? "Planifié" : "Planned", .greyscale)
        }
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        fmt.locale = Locale(identifier: "en_US_POSIX")
        guard let target = fmt.date(from: dateStr) else {
            return (dateStr, .greyscale)
        }
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let day = cal.startOfDay(for: target)
        let diff = cal.dateComponents([.day], from: today, to: day).day ?? 0
        if diff == 0 {
            return (isFr ? "Départ aujourd'hui" : "Leave today", .yellowVest)
        } else if diff == 1 {
            return (isFr ? "Demain" : "Tomorrow", .yellowVest)
        } else if diff > 1 && diff <= 14 {
            return (isFr ? "Dans \(diff) j" : "In \(diff) days", .purple)
        } else if diff < 0 {
            return (isFr ? "Passé" : "Past", .greyscale)
        }
        let out = DateFormatter()
        out.locale = Locale(identifier: isFr ? "fr_FR" : "en_US")
        out.setLocalizedDateFormatFromTemplate("MMM d")
        return (out.string(from: day), .purple)
    }
}
