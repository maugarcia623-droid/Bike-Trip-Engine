import SwiftUI
import UniformTypeIdentifiers
import CadenceCore
import CadenceDesignSystem

public struct HomeView: View {
    @Environment(CadenceAppState.self) private var appState

    @State private var composerInput: String = ""
    @State private var showFileImporter: Bool = false
    @State private var showWeatherWeekStrip: Bool = false

    public init() {}

    private var isFr: Bool { appState.lang == .fr }

    private var allowedFileTypes: [UTType] {
        var types: [UTType] = [.xml, .data]
        if let gpx = UTType(filenameExtension: "gpx") { types.append(gpx) }
        if let tcx = UTType(filenameExtension: "tcx") { types.append(tcx) }
        if let fit = UTType(filenameExtension: "fit") { types.append(fit) }
        return types
    }

    private var composerLooksLikeURL: Bool {
        let lower = composerInput.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return lower.hasPrefix("http://")
            || lower.hasPrefix("https://")
            || lower.contains("komoot.")
            || lower.contains("strava.")
            || lower.contains("ridewithgps.")
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                brandTopBar
                greetingAndWeatherSection
                plannedTripsSection
                LaneDivider()
                    .padding(.vertical, 2)
                planNewRideCard
                multiToolCompactCard
                localStatusFooter
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 108)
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

    // MARK: - Brand Header

    private var brandTopBar: some View {
        let yellowVest = CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest)
        let initials: String = {
            let trimmed = (appState.userProfile.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if let first = trimmed.first { return String(first).uppercased() }
            return "C"
        }()

        return HStack(spacing: 10) {
            // Signature Yellow-Vest Cadence Brand Emblem
            ZStack {
                Circle()
                    .fill(yellowVest.surface)
                Circle()
                    .strokeBorder(yellowVest.selectedRing, lineWidth: 1.5)
                Image(systemName: "infinity")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(yellowVest.primary)
            }
            .frame(width: 38, height: 38)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                Text("Cadence")
                    .font(CadenceFonts.font(size: 17, weight: .bold, voice: .rounded, relativeTo: .headline))
                    .tracking(-0.3)
                    .foregroundStyle(CadenceColors.ink)
                Text(isFr ? "Prépare ta sortie, du vent au petit-déj" : "Plan your ride, from wind to breakfast")
                    .cadenceFont(.caption, voice: .sharp, tabular: false)
                    .foregroundStyle(CadenceColors.inkMuted)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Button {
                appState.navigationPath.append(.settings)
            } label: {
                ZStack {
                    Circle()
                        .fill(CadenceColors.card)
                    Text(initials)
                        .font(CadenceFonts.font(size: 13, weight: .bold, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(CadenceColors.ink)
                }
                .frame(width: 40, height: 40)
            }
            .buttonStyle(CadencePressScaleButtonStyle())
            .accessibilityLabel(isFr ? "Profil et réglages" : "Profile and settings")
        }
    }

    // MARK: - Greeting + 1-Line Weekly Weather Summary

    private var greetingAndWeatherSection: some View {
        let firstName = (appState.userProfile.name ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: " ")
            .first
            .map(String.init)

        let greetingTitle: String = {
            if let firstName, !firstName.isEmpty {
                return isFr ? "Salut \(firstName), on roule où ?" : "Hey \(firstName), where to?"
            }
            return isFr ? "On roule où ?" : "Where to?"
        }()

        let weatherSummary: String = {
            if let forecast = appState.weeklyForecast, !forecast.days.isEmpty {
                let text = WeeklyWeatherSummaryEngine.summarize(forecast: forecast, lang: appState.lang)
                if !text.isEmpty { return text }
            }
            return isFr
                ? "Météo locale prête — choisis une sortie pour voir le vent, la pluie et l'éclairage heure par heure."
                : "Local forecast ready — open any ride for hour-by-hour wind, rain risk, and daylight."
        }()

        return VStack(alignment: .leading, spacing: 10) {
            Text(greetingTitle)
                .font(CadenceFonts.font(size: 30, weight: .heavy, voice: .rounded, relativeTo: .largeTitle))
                .tracking(-0.7)
                .foregroundStyle(CadenceColors.ink)

            Button {
                guard appState.weeklyForecast != nil else { return }
                Task { @MainActor in CadenceHaptics.selection() }
                showWeatherWeekStrip.toggle()
            } label: {
                HStack(alignment: .top, spacing: 10) {
                    CadenceIconBadge(theme: .amber, systemImage: "sun.max.fill", size: .sm)
                        .padding(.top, 1)
                    Text(weatherSummary)
                        .cadenceFont(.body, voice: .sharp, tabular: false)
                        .foregroundStyle(CadenceColors.inkSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    if appState.weeklyForecast != nil {
                        Image(systemName: showWeatherWeekStrip ? "chevron.up" : "chevron.down")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(CadenceColors.inkMuted)
                            .padding(.top, 5)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(CadenceColors.card)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            .buttonStyle(.plain)

            CadenceCollapsible(isOpen: showWeatherWeekStrip) {
                if let forecast = appState.weeklyForecast, !forecast.days.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(forecast.days.prefix(7), id: \.date) { day in
                                ConcentricPod(padding: 10, backgroundColor: CadenceColors.card) {
                                    VStack(spacing: 4) {
                                        Text(shortWeekdayLabel(day.date))
                                            .cadenceFont(.eyebrow)
                                            .foregroundStyle(CadenceColors.inkMuted)
                                        Text("\(Int(day.tempMaxC.rounded()))°")
                                            .cadenceFont(.sectionHeading)
                                            .foregroundStyle(CadenceColors.ink)
                                        Text("\(Int(day.windSpeedMaxKmH.rounded())) km/h")
                                            .font(CadenceFonts.font(size: 10, weight: .medium, voice: .rounded, relativeTo: .caption2))
                                            .foregroundStyle(CadenceColors.inkSecondary)
                                    }
                                    .frame(minWidth: 54)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Planned Trips Horizontal Carousel

    private var plannedTripsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(isFr ? "Tes sorties prévues" : "Your planned trips")
                    .cadenceFont(.cardTitle)
                    .foregroundStyle(CadenceColors.ink)

                Text("\(appState.trips.count)")
                    .cadenceFont(.eyebrow)
                    .foregroundStyle(CadenceColors.inkSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(CadenceColors.card)
                    .clipShape(Capsule())

                Spacer()

                Button {
                    appState.activeSheet = .tripSwitcher
                } label: {
                    HStack(spacing: 4) {
                        Text(isFr ? "Tout voir" : "See all")
                            .cadenceFont(.chip)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .foregroundStyle(CadenceColors.inkSecondary)
                }
                .buttonStyle(CadencePressScaleButtonStyle())
            }

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(appState.trips) { trip in
                        CompactTripCarouselCard(
                            trip: trip,
                            riderSpecs: appState.riderSpecs,
                            lang: appState.lang,
                            isActive: trip.id == appState.activeTripId
                        ) {
                            Task { @MainActor in CadenceHaptics.selection() }
                            appState.activeTripId = trip.id
                            appState.navigationPath.append(.ridePlan(tripId: trip.id))
                        }
                    }

                    // Trailing "New custom ride" card
                    Button {
                        Task { @MainActor in CadenceHaptics.selection() }
                        appState.activeSheet = .quickRideBuilder
                    } label: {
                        VStack(spacing: 10) {
                            CadenceIconBadge(theme: .yellowVest, systemImage: "plus", size: .lg)
                            Text(isFr ? "Nouvelle sortie" : "New ride")
                                .cadenceFont(.sectionHeading)
                                .foregroundStyle(CadenceColors.ink)
                            Text(isFr ? "Sur mesure" : "Custom builder")
                                .cadenceFont(.caption, voice: .sharp)
                                .foregroundStyle(CadenceColors.inkMuted)
                        }
                        .frame(width: 148, height: 146)
                        .background(CadenceColors.card.opacity(0.75))
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .strokeBorder(CadenceColors.laneDashStrong, style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                        )
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollClipDisabled()
        }
    }

    // MARK: - Sleek Plan / Import Composer

    private var planNewRideCard: some View {
        let canSubmit = !appState.isImporting && !composerInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let yellowVest = CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest)

        return CadenceCard(
            title: isFr ? "Préparer une nouvelle sortie" : "Start a new ride",
            subtitle: isFr
                ? "Colle un lien Komoot / Strava ou décris ton idée en une phrase."
                : "Paste a Komoot / Strava link or describe a ride in plain words.",
            headerIcon: {
                Image(systemName: "sparkles")
            }
        ) {
            VStack(alignment: .leading, spacing: 12) {
                // Unified smart input bar
                HStack(spacing: 8) {
                    TextField(
                        isFr
                            ? "Lien Komoot ou « 75 km gravel samedi 8h »"
                            : "Komoot link or \"75 km gravel Sat 8:00\"",
                        text: $composerInput
                    )
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.go)
                    .onSubmit {
                        submitComposer()
                    }
                    .cadenceFont(.body, voice: .sharp, tabular: false)
                    .foregroundStyle(CadenceColors.ink)

                    Button {
                        submitComposer()
                    } label: {
                        Group {
                            if appState.isImporting {
                                ProgressView()
                                    .tint(yellowVest.primary)
                            } else {
                                Image(systemName: composerLooksLikeURL ? "arrow.down" : "arrow.up")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(canSubmit ? yellowVest.primary : CadenceColors.inkMuted)
                            }
                        }
                        .frame(width: 38, height: 38)
                        .background(canSubmit ? CadenceColors.volt : CadenceColors.chip)
                        .clipShape(Circle())
                        .overlay(
                            Circle()
                                .strokeBorder(canSubmit ? yellowVest.selectedRing : .clear, lineWidth: 1.5)
                        )
                    }
                    .disabled(!canSubmit)
                    .buttonStyle(CadencePressScaleButtonStyle())
                    .accessibilityLabel(isFr ? "Créer la sortie" : "Create ride")
                }
                .padding(.leading, 14)
                .padding(.trailing, 6)
                .padding(.vertical, 6)
                .background(CadenceColors.pod)
                .clipShape(Capsule())

                if let err = appState.importError {
                    Text(err)
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceColors.beaconRed)
                }

                // Quick actions strip: Import File + Quick Builder + Guided Setup
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        CadenceChip(
                            "GPX / FIT",
                            theme: .sky,
                            systemImage: "doc.fill",
                            isSelected: false
                        ) {
                            showFileImporter = true
                        }

                        CadenceChip(
                            isFr ? "Créer" : "Builder",
                            theme: .emerald,
                            systemImage: "slider.horizontal.3",
                            isSelected: false
                        ) {
                            appState.activeSheet = .quickRideBuilder
                        }

                        CadenceChip(
                            isFr ? "Profil" : "Setup",
                            theme: .purple,
                            systemImage: "figure.outdoor.cycle",
                            isSelected: false
                        ) {
                            appState.activeSheet = .onboarding
                        }
                    }
                }
            }
        }
    }

    private func submitComposer() {
        let text = composerInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !appState.isImporting else { return }
        Task {
            let created: TripProfile?
            if composerLooksLikeURL {
                created = await appState.importRouteFromURL(text)
            } else {
                created = await appState.createTripFromNaturalLanguage(text)
            }
            if let trip = created {
                composerInput = ""
                appState.navigationPath.append(.ridePlan(tripId: trip.id))
            }
        }
    }

    // MARK: - Compact Multi-Tool Card

    private var multiToolCompactCard: some View {
        CadenceCard(
            title: isFr ? "Boîte à outils vélo" : "Cycling Multi-Tool",
            subtitle: isFr ? "Calculateurs rapides intégrés à tes sorties" : "Quick calculators synced to your bike",
            headerIcon: {
                Image(systemName: "wrench.and.screwdriver.fill")
            },
            action: {
                Button {
                    appState.navigationPath.append(.multiToolPlaceholder)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(CadenceColors.inkMuted)
                        .frame(width: 34, height: 34)
                        .background(CadenceColors.pod)
                        .clipShape(Circle())
                }
                .buttonStyle(CadencePressScaleButtonStyle())
            }
        ) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                multiToolTile(
                    icon: "gauge.with.dots.needle.33percent",
                    title: isFr ? "Pression pneus" : "Tyre pressure",
                    theme: .amber
                )
                multiToolTile(
                    icon: "drop.fill",
                    title: isFr ? "Eau & glucides" : "Fuel & water",
                    theme: .orange
                )
                multiToolTile(
                    icon: "wind",
                    title: isFr ? "Impact du vent" : "Wind impact",
                    theme: .teal
                )
                multiToolTile(
                    icon: "sun.horizon.fill",
                    title: isFr ? "Lumière & phares" : "Daylight & lights",
                    theme: .sky
                )
            }
        }
    }

    private func multiToolTile(icon: String, title: String, theme: LayeredTokenTheme) -> some View {
        let tokens = CadenceChipTokens.tokens(for: theme)
        return Button {
            Task { @MainActor in CadenceHaptics.selection() }
            if let active = appState.activeTrip {
                appState.navigationPath.append(.ridePlan(tripId: active.id))
            } else {
                appState.navigationPath.append(.multiToolPlaceholder)
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tokens.primary)
                Text(title)
                    .cadenceFont(.chip)
                    .foregroundStyle(CadenceColors.ink)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(CadenceColors.pod)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(CadencePressScaleButtonStyle())
    }

    // MARK: - Subtle Local-First Status Footer

    private var localStatusFooter: some View {
        let tone: BeaconDot.Tone = {
            switch appState.syncStatus {
            case .local: return .lime
            case .syncing: return .amber
            case .synced: return .green
            }
        }()
        let label: String = {
            switch appState.syncStatus {
            case .local: return isFr ? "Sauvegardé sur cet iPhone · Prêt hors ligne" : "Saved on this iPhone · Offline ready"
            case .syncing: return isFr ? "Synchronisation cloud en cours..." : "Syncing with cloud..."
            case .synced: return isFr ? "Tout est synchronisé" : "All good · Synced"
            }
        }()

        return HStack(spacing: 7) {
            BeaconDot(tone: tone, size: 6, animated: appState.syncStatus == .syncing)
            Text(label)
                .cadenceFont(.caption, voice: .sharp)
                .foregroundStyle(CadenceColors.inkMuted)
            Spacer()
        }
        .padding(.horizontal, 4)
    }

    private func shortWeekdayLabel(_ ymd: String) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        guard let date = formatter.date(from: ymd) else { return String(ymd.suffix(5)) }
        let out = DateFormatter()
        out.locale = Locale(identifier: isFr ? "fr_FR" : "en_US")
        out.setLocalizedDateFormatFromTemplate("EEE")
        return out.string(from: date).replacingOccurrences(of: ".", with: "").uppercased()
    }
}

// MARK: - CompactTripCarouselCard (Matches src/components/home/CompactTripCard.tsx)

private struct CompactTripCarouselCard: View {
    let trip: TripProfile
    let riderSpecs: RiderBikeSpecs
    let lang: CadenceLang
    let isActive: Bool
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

        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 14) {
                // Top Row: Countdown Badge + Style/Status Badge
                HStack(spacing: 6) {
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
                        let style = rideStyleInfo(trip.tag)
                        CadenceBadge(style.label, theme: style.theme, systemImage: style.icon, size: .md)
                    }
                    Spacer(minLength: 0)
                }

                // Bottom Split: Title + Rules Pill | Speed + Duration + Ready
                HStack(alignment: .bottom, spacing: 10) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(trip.name)
                            .font(CadenceFonts.font(size: 16, weight: .bold, voice: .rounded, relativeTo: .headline))
                            .tracking(-0.2)
                            .foregroundStyle(CadenceColors.ink)
                            .multilineTextAlignment(.leading)
                            .lineLimit(2)

                        Text(
                            isFr
                                ? "\(Int(trip.route.distanceKm.rounded())) km · \(customCount) option\(customCount > 1 ? "s" : "")"
                                : "\(Int(trip.route.distanceKm.rounded())) km · \(customCount) rule\(customCount == 1 ? "" : "s")"
                        )
                        .cadenceFont(.caption, voice: .rounded)
                        .foregroundStyle(CadenceColors.inkSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(CadenceColors.pod)
                        .clipShape(Capsule())
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(alignment: .trailing, spacing: 3) {
                        Text(String(format: "%.1f km/h", physics.effectiveSpeedKmH))
                            .font(CadenceFonts.font(size: 13, weight: .bold, voice: .rounded, relativeTo: .caption))
                            .monospacedDigit()
                            .foregroundStyle(CadenceColors.ink)
                        Text("~\(durationMin) min")
                            .cadenceFont(.caption, voice: .rounded)
                            .foregroundStyle(CadenceColors.inkMuted)
                        Text(isFr ? "\(checkedCount)/\(totalChecklist) prêt" : "\(checkedCount)/\(totalChecklist) ready")
                            .font(CadenceFonts.font(size: 11.5, weight: .semibold, voice: .rounded, relativeTo: .caption2))
                            .foregroundStyle(CadenceColors.inkSecondary)
                            .padding(.top, 2)
                    }
                }
            }
            .padding(14)
            .frame(width: 274, height: 146, alignment: .topLeading)
            .background(CadenceColors.card)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(
                        isActive ? CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest).selectedRing.opacity(0.65) : Color.primary.opacity(0.05),
                        lineWidth: isActive ? 1.5 : 1
                    )
            )
        }
        .buttonStyle(CadencePressScaleButtonStyle())
    }

    private func rideStyleInfo(_ tag: String) -> (label: String, theme: LayeredTokenTheme, icon: String) {
        switch tag.lowercased() {
        case "commute", "vélotaf":
            return (isFr ? "Vélotaf" : "Commute", .sky, "briefcase.fill")
        case "gravel":
            return ("Gravel", .amber, "mountain.2.fill")
        case "sport", "road":
            return (isFr ? "Route" : "Road", .rose, "bolt.fill")
        case "bikepacking":
            return ("Bikepacking", .orange, "tent.fill")
        default:
            return (tag.capitalized, .emerald, "compass.drawing")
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
            return (isFr ? "Aujourd'hui" : "Today", .yellowVest)
        } else if diff == 1 {
            return (isFr ? "Demain" : "Tomorrow", .emerald)
        } else if diff > 1 && diff <= 7 {
            return (isFr ? "Dans \(diff) j" : "In \(diff) days", .sky)
        } else if diff < 0 {
            return (isFr ? "Passé" : "Past", .greyscale)
        }
        let out = DateFormatter()
        out.locale = Locale(identifier: isFr ? "fr_FR" : "en_US")
        out.setLocalizedDateFormatFromTemplate("MMM d")
        return (out.string(from: day), .purple)
    }
}
