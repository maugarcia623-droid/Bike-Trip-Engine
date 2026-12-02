import SwiftUI
import UniformTypeIdentifiers
import CadenceCore
import CadenceDesignSystem

public struct HomeView: View {
    @Environment(CadenceAppState.self) private var appState

    @State private var routeURLText: String = ""
    @State private var showQuickSketch: Bool = false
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
            VStack(alignment: .leading, spacing: 18) {
                mobileTopChrome
                greetingAndWeatherCopy
                plannedTripsSection
                LaneDivider()
                    .padding(.vertical, 2)
                dropARouteCard
                multiToolCard
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 32)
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

    // MARK: - Top Mobile Chrome ([∞] [• Weather conditions] [Multi-Tool] [M])

    private var mobileTopChrome: some View {
        let yellowVest = CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest)
        let initials: String = {
            let trimmed = (appState.userProfile.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if let first = trimmed.first { return String(first).uppercased() }
            return "M"
        }()

        return HStack(spacing: 6) {
            // Cadence Emblem
            ZStack {
                Circle()
                    .fill(yellowVest.surface)
                Circle()
                    .strokeBorder(yellowVest.selectedRing, lineWidth: 1.5)
                Image(systemName: "infinity")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(yellowVest.primary)
            }
            .frame(width: 36, height: 36)
            .accessibilityLabel("Cadence")

            // Weather Conditions Pill
            Button {
                Task { @MainActor in CadenceHaptics.selection() }
                appState.activeSheet = .weatherConditions
            } label: {
                HStack(spacing: 5) {
                    BeaconDot(tone: .green, size: 6)
                    Text(isFr ? "Météo locale" : "Weather conditions")
                        .font(CadenceFonts.font(size: 11.5, weight: .semibold, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(CadenceColors.ink)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
                .padding(.horizontal, 10)
                .frame(height: 36)
                .background(CadenceColors.card)
                .clipShape(Capsule())
            }
            .buttonStyle(CadencePressScaleButtonStyle())

            // Multi-Tool Pill
            Button {
                Task { @MainActor in CadenceHaptics.selection() }
                appState.navigationPath.append(.multiTool(initialTab: nil))
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "wrench.and.screwdriver")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(CadenceColors.inkSecondary)
                    Text(isFr ? "Outils" : "Multi-Tool")
                        .font(CadenceFonts.font(size: 11.5, weight: .semibold, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(CadenceColors.ink)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
                .padding(.horizontal, 10)
                .frame(height: 36)
                .background(CadenceColors.card)
                .clipShape(Capsule())
            }
            .buttonStyle(CadencePressScaleButtonStyle())

            Spacer(minLength: 0)

            // Rider Profile / Bike / Settings Menu Circle
            Menu {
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
                ZStack(alignment: .bottomTrailing) {
                    ZStack {
                        Circle()
                            .fill(CadenceColors.card)
                        Text(initials)
                            .font(CadenceFonts.font(size: 13, weight: .bold, voice: .rounded, relativeTo: .caption))
                            .foregroundStyle(CadenceColors.ink)
                    }
                    .frame(width: 38, height: 38)

                    if !appState.hasCompletedOnboarding {
                        Circle()
                            .fill(CadenceColors.beaconRed)
                            .frame(width: 9, height: 9)
                            .overlay(Circle().strokeBorder(CadenceColors.canvas, lineWidth: 1.5))
                    }
                }
            }
            .accessibilityLabel(isFr ? "Profil et vélo" : "Profile and bike")
        }
    }

    // MARK: - Greeting + Bare Weekly Weather Copy (Matches Web Mobile Home)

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
                .font(CadenceFonts.font(size: 25, weight: .bold, voice: .rounded, relativeTo: .title2))
                .tracking(-0.5)
                .foregroundStyle(CadenceColors.ink)

            Button {
                appState.activeSheet = .weatherConditions
            } label: {
                Text(weatherSummary)
                    .font(CadenceFonts.font(size: 13.5, weight: .regular, voice: .sharp, relativeTo: .subheadline))
                    .foregroundStyle(CadenceColors.inkSecondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 2)
    }

    // MARK: - Planned Trips Carousel

    private var plannedTripsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                Task { @MainActor in CadenceHaptics.selection() }
                appState.activeSheet = .tripSwitcher
            } label: {
                HStack(spacing: 8) {
                    ZStack {
                        Circle()
                            .fill(CadenceColors.well)
                        Image(systemName: "safari")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(CadenceColors.inkSecondary)
                    }
                    .frame(width: 24, height: 24)

                    Text(isFr ? "Tes sorties prévues" : "Your planned trips")
                        .font(CadenceFonts.font(size: 16, weight: .semibold, voice: .rounded, relativeTo: .headline))
                        .tracking(-0.2)
                        .foregroundStyle(CadenceColors.ink)

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(CadenceColors.inkSecondary)
                }
            }
            .buttonStyle(.plain)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(appState.trips) { trip in
                        CompactTripCarouselCard(
                            trip: trip,
                            riderSpecs: appState.riderSpecs,
                            lang: appState.lang
                        ) {
                            Task { @MainActor in CadenceHaptics.selection() }
                            appState.activeTripId = trip.id
                            appState.navigationPath.append(.ridePlan(tripId: trip.id))
                        }
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollClipDisabled()
        }
    }

    // MARK: - DROP A ROUTE Hero Card (Exact Web Mobile Layout)

    private var dropARouteCard: some View {
        let hasURL = !routeURLText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let yellowVest = CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest)
        let teal = CadenceChipTokens.tokens(for: LayeredTokenTheme.teal)

        return ConcentricCard(padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                // Micro-eyebrow Yellow-Vest Pill
                HStack(spacing: 5) {
                    Image(systemName: "arrow.up.to.line")
                        .font(.system(size: 10, weight: .bold))
                    Text(isFr ? "DÉPOSER UN PARCOURS" : "DROP A ROUTE")
                        .font(CadenceFonts.font(size: 10.5, weight: .semibold, voice: .rounded, relativeTo: .caption2))
                        .tracking(0.5)
                }
                .foregroundStyle(yellowVest.primary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(yellowVest.surface)
                .clipShape(Capsule())

                Text("Komoot, Strava, RideWithGPS \(isFr ? "ou" : "or") .GPX / .FIT")
                    .font(CadenceFonts.font(size: 12, weight: .medium, voice: .sharp, relativeTo: .caption))
                    .foregroundStyle(CadenceColors.inkMuted)

                VStack(alignment: .leading, spacing: 4) {
                    Text(isFr ? "Dépose un parcours pour créer ton plan" : "Drop a route to build your ride plan")
                        .font(CadenceFonts.font(size: 17.5, weight: .semibold, voice: .rounded, relativeTo: .headline))
                        .tracking(-0.3)
                        .foregroundStyle(CadenceColors.ink)

                    Text(
                        isFr
                            ? "Colle un lien ou un GPX — météo, points d'eau et nutrition calculés instantanément."
                            : "Paste a route link or drop a GPX — weather, water stops, and fueling computed instantly."
                    )
                    .font(CadenceFonts.font(size: 13, weight: .regular, voice: .sharp, relativeTo: .subheadline))
                    .foregroundStyle(CadenceColors.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                }

                // URL Input Field
                TextField(
                    isFr ? "Colle un lien Komoot, Strava ou RideWithGPS" : "Paste Komoot, Strava, RideWithGPS or...",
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
                        .strokeBorder(CadenceColors.laneDash, lineWidth: 1)
                )

                if let err = appState.importError {
                    Text(err)
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceColors.beaconRed)
                }

                // Import Link Button (Subtle Teal Outline -> Vibrant Volt when populated)
                Button {
                    importLinkIfValid()
                } label: {
                    HStack(spacing: 8) {
                        if appState.isImporting {
                            ProgressView()
                                .tint(hasURL ? yellowVest.primary : teal.primary)
                        }
                        Text(
                            appState.isImporting
                                ? (isFr ? "Importation..." : "Importing...")
                                : (isFr ? "Importer le lien" : "Import Link")
                        )
                        .font(CadenceFonts.font(size: 14, weight: .semibold, voice: .rounded, relativeTo: .subheadline))
                    }
                    .foregroundStyle(hasURL ? yellowVest.primary : teal.primary.opacity(0.65))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(hasURL ? CadenceColors.volt : teal.surface.opacity(0.45))
                    .clipShape(Capsule())
                    .overlay(
                        Capsule()
                            .strokeBorder(hasURL ? yellowVest.selectedRing : teal.selectedRing.opacity(0.35), lineWidth: 1.5)
                    )
                }
                .disabled(!hasURL || appState.isImporting)
                .buttonStyle(CadencePressScaleButtonStyle())

                // Dashed File Dropzone Pod
                Button {
                    showFileImporter = true
                } label: {
                    HStack(spacing: 12) {
                        CadenceIconBadge(theme: .teal, systemImage: "arrow.up.to.line", size: .md)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(isFr ? "Déposer .GPX, .TCX ou .FIT" : "Drop .GPX, .TCX, or .FIT")
                                .font(CadenceFonts.font(size: 13, weight: .semibold, voice: .rounded, relativeTo: .subheadline))
                                .foregroundStyle(CadenceColors.ink)
                            Text(isFr ? "Choisir un fichier — lance le plan" : "Tap to browse — launches ride plan")
                                .font(CadenceFonts.font(size: 11.5, weight: .regular, voice: .sharp, relativeTo: .caption2))
                                .foregroundStyle(CadenceColors.inkMuted)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        Text(isFr ? "Parcourir" : "Browse")
                            .font(CadenceFonts.font(size: 12.5, weight: .semibold, voice: .rounded, relativeTo: .caption))
                            .foregroundStyle(CadenceColors.ink)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(CadenceColors.card)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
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

                // Collapsible "No route yet? Sketch a quick ride..." Pill
                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    withAnimation(CadenceMotion.snappySpring) {
                        showQuickSketch.toggle()
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(teal.primary)
                        Text(
                            isFr
                                ? "Pas de trace ? Esquisse une sortie rapide..."
                                : "No route yet? Sketch a quick ride..."
                        )
                        .font(CadenceFonts.font(size: 12.5, weight: .semibold, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(CadenceColors.ink)
                        .lineLimit(1)
                        Spacer()
                        Image(systemName: showQuickSketch ? "chevron.up" : "chevron.down")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(CadenceColors.inkMuted)
                            .frame(width: 22, height: 22)
                            .background(CadenceColors.well)
                            .clipShape(Circle())
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(CadenceColors.pod)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                CadenceCollapsible(isOpen: showQuickSketch) {
                    VStack(alignment: .leading, spacing: 10) {
                        TextField(
                            isFr
                                ? "Ex : 75 km gravel samedi à 8h"
                                : "e.g. 75 km gravel ride Saturday at 8:00",
                            text: $nlpPrompt
                        )
                        .font(CadenceFonts.font(size: 14, weight: .regular, voice: .sharp, relativeTo: .body))
                        .foregroundStyle(CadenceColors.ink)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(CadenceColors.pod)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                        HStack(spacing: 8) {
                            YellowVestButton(
                                isFr ? "Créer le plan" : "Build ride",
                                systemImage: "bolt.fill",
                                isDisabled: nlpPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                                fullWidth: true
                            ) {
                                Task {
                                    if let trip = await appState.createTripFromNaturalLanguage(nlpPrompt) {
                                        nlpPrompt = ""
                                        showQuickSketch = false
                                        appState.navigationPath.append(.ridePlan(tripId: trip.id))
                                    }
                                }
                            }

                            Button {
                                appState.activeSheet = .quickRideBuilder
                            } label: {
                                Text(isFr ? "Manuel" : "Form")
                                    .cadenceFont(.chip)
                                    .foregroundStyle(CadenceColors.ink)
                                    .padding(.horizontal, 16)
                                    .frame(minHeight: CadenceGeometry.minTouchTarget)
                                    .background(CadenceColors.pod)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(CadencePressScaleButtonStyle())
                        }
                    }
                    .padding(.top, 2)
                }
            }
        }
    }

    private func importLinkIfValid() {
        let trimmed = routeURLText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !appState.isImporting else { return }
        Task {
            if let trip = await appState.importRouteFromURL(trimmed) {
                routeURLText = ""
                appState.navigationPath.append(.ridePlan(tripId: trip.id))
            }
        }
    }

    // MARK: - Cycling Multi-Tool Card (Exact Web Mobile Layout)

    private var multiToolCard: some View {
        ConcentricCard(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(isFr ? "Boîte à outils vélo" : "Cycling Multi-Tool")
                            .font(CadenceFonts.font(size: 15.5, weight: .semibold, voice: .rounded, relativeTo: .headline))
                            .foregroundStyle(CadenceColors.ink)
                        Text(isFr ? "Sans compte · 100% hors ligne" : "No login · 100% offline")
                            .font(CadenceFonts.font(size: 12, weight: .regular, voice: .sharp, relativeTo: .caption))
                            .foregroundStyle(CadenceColors.inkMuted)
                    }

                    Spacer()

                    Button {
                        Task { @MainActor in CadenceHaptics.selection() }
                        appState.navigationPath.append(.multiTool(initialTab: nil))
                    } label: {
                        HStack(spacing: 4) {
                            Text(isFr ? "Tous les outils" : "All tools")
                                .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10.5, weight: .semibold))
                        }
                        .foregroundStyle(CadenceColors.ink)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(CadenceColors.pod)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                }

                // 2x2 Pastel Pills matching Web Mobile Home
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    toolQuickPill(
                        title: isFr ? "Nutrition & bidons" : "Fuel & bottles",
                        icon: "fork.knife",
                        theme: .emerald,
                        tab: .fuelPlan
                    )
                    toolQuickPill(
                        title: isFr ? "Inverser ma boucle" : "Flip my loop",
                        icon: "wind",
                        theme: .sky,
                        tab: .flipLoop
                    )
                    toolQuickPill(
                        title: isFr ? "Eau & boulangeries" : "Water & bakeries",
                        icon: "drop.fill",
                        theme: .teal,
                        tab: .waterBakery
                    )
                    toolQuickPill(
                        title: isFr ? "Sticker potence" : "Stem sticker",
                        icon: "scissors",
                        theme: .yellowVest,
                        tab: .stemSticker
                    )
                }
            }
        }
    }

    private func toolQuickPill(
        title: String,
        icon: String,
        theme: LayeredTokenTheme,
        tab: MultiToolTab
    ) -> some View {
        let tokens = CadenceChipTokens.tokens(for: theme)
        return Button {
            Task { @MainActor in CadenceHaptics.selection() }
            appState.navigationPath.append(.multiTool(initialTab: tab))
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(tokens.primary)
                Text(title)
                    .font(CadenceFonts.font(size: 12.5, weight: .semibold, voice: .rounded, relativeTo: .caption))
                    .foregroundStyle(tokens.primary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 40)
            .background(tokens.surface)
            .clipShape(Capsule())
        }
        .buttonStyle(CadencePressScaleButtonStyle())
    }
}

// MARK: - CompactTripCarouselCard (Exact Web Mobile Layout)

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
            VStack(alignment: .leading, spacing: 10) {
                // Stacked Countdown + Ride Style Pills (matching Image 1)
                VStack(alignment: .leading, spacing: 6) {
                    CadenceBadge(
                        dateBadge.text,
                        theme: dateBadge.theme,
                        systemImage: "calendar",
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
                        CadenceBadge(style.label, theme: style.theme, systemImage: style.icon, size: .md)
                    }
                }

                Spacer(minLength: 0)

                // Bottom Split: Title + Customizations | Speed + Duration + Ready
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
                        .font(CadenceFonts.font(size: 11, weight: .medium, voice: .rounded, relativeTo: .caption2))
                        .foregroundStyle(CadenceColors.inkSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(CadenceColors.pod)
                        .clipShape(Capsule())
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(alignment: .trailing, spacing: 2) {
                        Text(String(format: "%.1f km/h", physics.effectiveSpeedKmH))
                            .font(CadenceFonts.font(size: 12.5, weight: .semibold, voice: .rounded, relativeTo: .caption))
                            .monospacedDigit()
                            .foregroundStyle(CadenceColors.ink)
                        Text("~\(durationMin) min")
                            .font(CadenceFonts.font(size: 11.5, weight: .regular, voice: .rounded, relativeTo: .caption2))
                            .monospacedDigit()
                            .foregroundStyle(CadenceColors.inkMuted)
                        Text(isFr ? "\(checkedCount)/\(totalChecklist) prêt" : "\(checkedCount)/\(totalChecklist) ready")
                            .font(CadenceFonts.font(size: 11.5, weight: .medium, voice: .rounded, relativeTo: .caption2))
                            .monospacedDigit()
                            .foregroundStyle(CadenceColors.inkSecondary)
                            .padding(.top, 2)
                    }
                }
            }
            .padding(14)
            .frame(width: 268)
            .frame(minHeight: 184, alignment: .topLeading)
            .background(CadenceColors.card)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.05), lineWidth: 1)
            )
        }
        .buttonStyle(CadencePressScaleButtonStyle())
    }

    private func rideStyleInfo(_ tag: String) -> (label: String, theme: LayeredTokenTheme, icon: String) {
        switch tag.uppercased() {
        case "COMMUTE", "VÉLOTAF":
            return (isFr ? "VÉLOTAF" : "COMMUTE", .sky, "briefcase.fill")
        case "SPORT", "SPORTIVE":
            return ("SPORTIVE", .emerald, "safari.fill")
        case "BIKEPACKING":
            return ("BIKEPACKING", .amber, "tent.fill")
        case "ESCAPADE", "GRAVEL":
            return ("ESCAPADE", .emerald, "safari.fill")
        default:
            return (tag.uppercased(), .purple, "safari.fill")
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
