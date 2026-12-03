import SwiftUI
import UniformTypeIdentifiers
import CadenceCore
import CadenceServices
import CadenceMap
import CadenceDesignSystem

/// Section 1: Route, Timing, Interactive Waypoint Map & Multi-Day Tour Overview.
public struct ConfiguratorRouteSection: View {
    @Bindable var vm: ConfiguratorViewModel
    @Environment(\.colorScheme) private var colorScheme
    @State private var showRouteFileImporter: Bool = false

    private var isFr: Bool { vm.lang == .fr }

    public init(vm: ConfiguratorViewModel) {
        self.vm = vm
    }

    public var body: some View {
        CadenceCard {
            VStack(alignment: .leading, spacing: 14) {
                sectionHeader

                if vm.isRouteOpen {
                    VStack(alignment: .leading, spacing: 14) {
                        // Ride name
                        VStack(alignment: .leading, spacing: 6) {
                            Text(isFr ? "Nom de la sortie" : "Ride name")
                                .cadenceFont(.caption, voice: .rounded)
                                .foregroundStyle(CadenceColors.inkSecondary)
                            TextField(isFr ? "Ex: Boucle du dimanche" : "e.g. Sunday loop", text: $vm.draft.name)
                                .cadenceFont(.body, voice: .sharp, tabular: false)
                                .padding(12)
                                .background(CadenceColors.pod)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }

                        // 4 Archetype Pills
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(RideArchetype.allCases, id: \.rawValue) { mode in
                                    CadenceChip(
                                        isFr ? mode.labelFr : mode.labelEn,
                                        theme: .yellowVest,
                                        isSelected: vm.archetype == mode
                                    ) {
                                        vm.selectArchetype(mode)
                                    }
                                }
                            }
                        }

                        // Date & Anchor Time
                        timingControls

                        // GPX / TCX / FIT Upload
                        HStack(spacing: 10) {
                            Button {
                                showRouteFileImporter = true
                            } label: {
                                Label(
                                    isFr ? "Importer GPX / TCX / FIT" : "Import GPX / TCX / FIT",
                                    systemImage: "doc.badge.plus"
                                )
                                .font(.caption.weight(.semibold))
                            }
                            .buttonStyle(.bordered)

                            if let fileName = vm.draft.route.gpxFileName, !fileName.isEmpty {
                                Text(fileName)
                                    .font(.caption2)
                                    .foregroundStyle(CadenceColors.inkSecondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            Spacer()
                        }

                        if let importErr = vm.importFileError {
                            Text(importErr)
                                .font(.caption)
                                .foregroundStyle(CadenceColors.beaconRed)
                        }

                        // Origin / Destination / Distance / Elevation
                        routeEndpointControls

                        // Interactive Waypoint Map
                        interactiveMapCard

                        // Multi-Day Tour Overview or Split Banner
                        tourOverviewOrSplitCard
                    }
                }
            }
        }
        .fileImporter(
            isPresented: $showRouteFileImporter,
            allowedContentTypes: [.xml, .data, .item]
        ) { result in
            if case .success(let url) = result {
                Task { await vm.importRouteFileIntoDraft(url) }
            }
        }
    }

    private var sectionHeader: some View {
        Button {
            withAnimation(CadenceMotion.snappySpring) {
                vm.isRouteOpen.toggle()
            }
        } label: {
            HStack {
                CadenceIconBadge(theme: .yellowVest, icon: .map, size: .md)
                VStack(alignment: .leading, spacing: 2) {
                    Text(isFr ? "Itinéraire & étapes" : "Route & stages")
                        .font(CadenceFonts.font(size: 16, weight: .bold, voice: .rounded, relativeTo: .headline))
                        .foregroundStyle(CadenceColors.ink)
                    Text("\(String(format: "%.1f", vm.draft.route.distanceKm)) km · +\(Int((vm.draft.route.elevationGainM ?? 0).rounded())) m")
                        .cadenceFont(.caption, voice: .rounded)
                        .foregroundStyle(CadenceColors.inkMuted)
                }
                Spacer()
                CadenceKeylineIcon(vm.isRouteOpen ? .chevronUp : .chevronDown, size: 16)
                    .foregroundStyle(CadenceColors.inkMuted)
            }
        }
        .buttonStyle(.plain)
    }

    private var timingControls: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: Binding(
                get: { vm.draft.arriveAtMode ?? false },
                set: { vm.draft.arriveAtMode = $0 }
            )) {
                Text(isFr ? "Calculer à rebours depuis l'arrivée" : "Work backwards from arrival time")
                    .cadenceFont(.body, voice: .sharp, tabular: false)
            }
            .tint(CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest).selectedRing)

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(isFr ? "Date" : "Date")
                        .cadenceFont(.caption, voice: .rounded)
                        .foregroundStyle(CadenceColors.inkMuted)
                    DatePicker(
                        "",
                        selection: dateBinding,
                        displayedComponents: .date
                    )
                    .labelsHidden()
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    Text(vm.draft.arriveAtMode == true ? (isFr ? "Arrivée cible" : "Target arrival") : (isFr ? "Départ" : "Leave at"))
                        .cadenceFont(.caption, voice: .rounded)
                        .foregroundStyle(CadenceColors.inkMuted)
                    DatePicker(
                        "",
                        selection: anchorTimeBinding,
                        displayedComponents: .hourAndMinute
                    )
                    .labelsHidden()
                }
            }
            .padding(12)
            .background(CadenceColors.pod)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    private var routeEndpointControls: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                VStack(spacing: 8) {
                    TextField(isFr ? "Départ (ville, adresse)" : "Start (town, address)", text: Binding(
                        get: { vm.originQuery },
                        set: { vm.searchOrigin($0) }
                    ))
                    .cadenceFont(.body, voice: .sharp, tabular: false)
                    .padding(11)
                    .background(CadenceColors.pod)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    if !vm.originSuggestions.isEmpty {
                        suggestionList(vm.originSuggestions) { s in
                            vm.selectOriginSuggestion(s)
                        }
                    }

                    TextField(isFr ? "Arrivée (ville, adresse)" : "Finish (town, address)", text: Binding(
                        get: { vm.destQuery },
                        set: { vm.searchDestination($0) }
                    ))
                    .cadenceFont(.body, voice: .sharp, tabular: false)
                    .padding(11)
                    .background(CadenceColors.pod)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    if !vm.destSuggestions.isEmpty {
                        suggestionList(vm.destSuggestions) { s in
                            vm.selectDestinationSuggestion(s)
                        }
                    }
                }

                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    vm.swapOriginDestination()
                } label: {
                    CadenceKeylineIcon(.arrowRightLeft, size: 16)
                        .foregroundStyle(CadenceColors.ink)
                        .frame(width: 40, height: 40)
                        .background(CadenceColors.pod)
                        .clipShape(Circle())
                }
                .buttonStyle(CadencePressScaleButtonStyle())
            }

            if let gpxName = vm.draft.route.gpxFileName, !gpxName.isEmpty {
                CadenceBadge(gpxName, theme: .emerald, icon: .circleCheck, size: .sm)
            }

            // Distance & Elevation sliders
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(isFr ? "Distance" : "Distance")
                        .cadenceFont(.caption, voice: .rounded)
                        .foregroundStyle(CadenceColors.inkSecondary)
                    Spacer()
                    Text(String(format: "%.1f km", vm.draft.route.distanceKm))
                        .cadenceFont(.sectionHeading)
                }
                PelotonSlider(value: $vm.draft.route.distanceKm, in: 5...350, step: 1, label: "Distance")
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(isFr ? "Dénivelé positif" : "Elevation gain")
                        .cadenceFont(.caption, voice: .rounded)
                        .foregroundStyle(CadenceColors.inkSecondary)
                    Spacer()
                    Text("+\(Int((vm.draft.route.elevationGainM ?? 0).rounded())) m")
                        .cadenceFont(.sectionHeading)
                }
                PelotonSlider(
                    value: Binding(
                        get: { vm.draft.route.elevationGainM ?? 0 },
                        set: { vm.draft.route.elevationGainM = $0 }
                    ),
                    in: 0...4500,
                    step: 25,
                    label: "Elevation"
                )
            }
        }
    }

    private func suggestionList(_ items: [LocationSuggestion], onPick: @escaping (LocationSuggestion) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(items) { item in
                Button {
                    onPick(item)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.name)
                            .font(CadenceFonts.font(size: 13, weight: .semibold, voice: .rounded, relativeTo: .caption))
                            .foregroundStyle(CadenceColors.ink)
                        if !item.secondaryText.isEmpty {
                            Text(item.secondaryText)
                                .font(CadenceFonts.font(size: 11, weight: .regular, voice: .sharp, relativeTo: .caption2))
                                .foregroundStyle(CadenceColors.inkMuted)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                }
                Divider()
            }
        }
        .background(CadenceColors.pod)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var interactiveMapCard: some View {
        let mapTheme: CadenceMapTheme = colorScheme == .dark ? .oledDark : .tarmacLight
        let coords = vm.draft.route.coordinates ?? []
        let state = MapRenderState(
            theme: mapTheme,
            routeCoordinates: coords,
            stageMarkers: MapRenderState.buildStageMarkers(from: vm.draft),
            cameraFitToken: vm.cameraFitToken
        )

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(isFr ? "Carte & points de passage" : "Route map & via waypoints")
                    .cadenceFont(.caption, voice: .rounded)
                    .foregroundStyle(CadenceColors.inkSecondary)
                Spacer()
                Text(isFr ? "Touchez la carte pour ajouter" : "Tap map to add via")
                    .font(CadenceFonts.font(size: 11, weight: .medium, voice: .sharp, relativeTo: .caption2))
                    .foregroundStyle(CadenceColors.inkMuted)
            }

            CadenceMapView(
                state: state,
                edgePadding: UIEdgeInsets(top: 24, left: 24, bottom: 24, right: 24),
                onTapCoordinate: { coord in
                    Task { @MainActor in CadenceHaptics.selection() }
                    vm.addWaypoint(at: coord)
                }
            )
            .frame(height: 200)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

            if let waypoints = vm.draft.route.waypoints, !waypoints.isEmpty {
                VStack(spacing: 6) {
                    ForEach(Array(waypoints.enumerated()), id: \.element.id) { idx, wp in
                        HStack(spacing: 8) {
                            Text("\(idx + 1)")
                                .font(CadenceFonts.font(size: 11, weight: .bold, voice: .rounded, relativeTo: .caption2))
                                .foregroundStyle(Color(red: 17 / 255, green: 17 / 255, blue: 17 / 255))
                                .frame(width: 22, height: 22)
                                .background(CadenceColors.volt)
                                .clipShape(Circle())

                            Text(wp.name)
                                .font(CadenceFonts.font(size: 13, weight: .medium, voice: .sharp, relativeTo: .caption))
                                .foregroundStyle(CadenceColors.ink)
                                .lineLimit(1)

                            Spacer()

                            if idx > 0 {
                                Button { vm.moveWaypoint(id: wp.id, direction: -1) } label: {
                                    Image(systemName: "chevron.up").font(.caption)
                                }
                            }
                            if idx < waypoints.count - 1 {
                                Button { vm.moveWaypoint(id: wp.id, direction: 1) } label: {
                                    Image(systemName: "chevron.down").font(.caption)
                                }
                            }
                            Button { vm.removeWaypoint(id: wp.id) } label: {
                                CadenceKeylineIcon(.x, size: 13)
                                    .foregroundStyle(CadenceColors.inkMuted)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(CadenceColors.pod)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
            }

            if let err = vm.routingError {
                Text(err)
                    .font(CadenceFonts.font(size: 12, weight: .medium, voice: .sharp, relativeTo: .caption))
                    .foregroundStyle(CadenceColors.beaconRed)
            }

            Button {
                Task { await vm.recalculateBikeRoute() }
            } label: {
                HStack(spacing: 8) {
                    if vm.isRouting {
                        ProgressView().controlSize(.small)
                    } else {
                        CadenceKeylineIcon(.refreshCw, size: 14)
                    }
                    Text(isFr ? "Calculer l'itinéraire vélo" : "Calculate bike route")
                        .font(CadenceFonts.font(size: 13, weight: .semibold, voice: .rounded, relativeTo: .caption))
                }
                .foregroundStyle(CadenceColors.ink)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(CadenceColors.pod)
                .clipShape(Capsule())
            }
            .buttonStyle(CadencePressScaleButtonStyle())
            .disabled(vm.isRouting)
        }
    }

    @ViewBuilder
    private var tourOverviewOrSplitCard: some View {
        if let stages = vm.draft.stages, stages.count > 1 {
            let summary = vm.tourSummary
            let activeIdx = max(0, min(vm.draft.activeStageIndex ?? 0, stages.count - 1))

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(isFr ? "Vue d'ensemble du voyage (\(summary.totalDays) j)" : "Multi-day tour (\(summary.totalDays) days)")
                        .font(CadenceFonts.font(size: 14, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                    Spacer()
                    Button(isFr ? "Découper" : "Edit cuts") {
                        vm.openSlicer()
                    }
                    .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(CadenceColors.volt)
                    .foregroundStyle(Color(red: 17 / 255, green: 17 / 255, blue: 17 / 255))
                    .clipShape(Capsule())
                }

                // 4-Tile Cumulative Grid
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    tourTile(title: isFr ? "Distance totale" : "Total distance", value: "\(String(format: "%.1f", summary.totalDistanceKm)) km")
                    tourTile(title: isFr ? "Dénivelé total" : "Total climb", value: "+\(summary.totalElevationM) m")
                    tourTile(title: isFr ? "Temps de selle" : "Moving time", value: summary.totalMovingTimeFormatted)
                    tourTile(title: isFr ? "Énergie" : "Total fuel", value: "\(summary.totalKcalBurn) kcal · \(summary.totalCarbsGrams) g")
                }

                // Stage Rows
                ForEach(Array(summary.stages.enumerated()), id: \.element.id) { idx, st in
                    if idx > 0, let rec = st.overnightRecoveryFormatted {
                        HStack(spacing: 6) {
                            CadenceKeylineIcon(.moon, size: 11)
                            Text(isFr ? "Récup nuit : \(rec)" : "Overnight recovery: \(rec)")
                        }
                        .font(CadenceFonts.font(size: 11, weight: .medium, voice: .rounded, relativeTo: .caption2))
                        .foregroundStyle(CadenceColors.inkMuted)
                        .padding(.leading, 8)
                    }

                    HStack(spacing: 8) {
                        Button {
                            vm.selectStage(idx)
                        } label: {
                            HStack(spacing: 8) {
                                Text("D\(st.dayNumber)")
                                    .font(CadenceFonts.font(size: 11, weight: .bold, voice: .rounded, relativeTo: .caption2))
                                    .foregroundStyle(idx == activeIdx ? Color(red: 17 / 255, green: 17 / 255, blue: 17 / 255) : CadenceColors.ink)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(idx == activeIdx ? CadenceColors.volt : CadenceColors.card)
                                    .clipShape(Capsule())

                                VStack(alignment: .leading, spacing: 1) {
                                    Text("\(st.origin.isEmpty ? "..." : st.origin) → \(st.destination.isEmpty ? "..." : st.destination)")
                                        .font(CadenceFonts.font(size: 12.5, weight: .semibold, voice: .rounded, relativeTo: .caption))
                                        .foregroundStyle(CadenceColors.ink)
                                        .lineLimit(1)
                                    Text("\(String(format: "%.1f", st.distanceKm)) km · +\(st.elevationGainM) m · \(st.startTime)→\(st.estimatedArrivalTime)")
                                        .font(CadenceFonts.font(size: 11, weight: .regular, voice: .rounded, relativeTo: .caption2))
                                        .foregroundStyle(CadenceColors.inkMuted)
                                }
                                Spacer()
                            }
                        }
                        .buttonStyle(.plain)

                        let fatigueTheme: LayeredTokenTheme = switch st.fatigueLevel {
                        case .fresh: .emerald
                        case .moderate: .amber
                        case .high: .rose
                        }
                        CadenceBadge(st.fatigueLevel.rawValue.capitalized, theme: fatigueTheme, size: .sm)

                        if summary.stages.count > 1 {
                            Button {
                                vm.removeStage(at: idx)
                            } label: {
                                CadenceKeylineIcon(.x, size: 12)
                                    .foregroundStyle(CadenceColors.inkMuted)
                            }
                        }
                    }
                    .padding(10)
                    .background(CadenceColors.pod)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                HStack(spacing: 10) {
                    Button {
                        vm.addNextStage()
                    } label: {
                        Label(isFr ? "Ajouter un jour" : "Add day", systemImage: "plus")
                            .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(CadenceColors.pod)
                            .clipShape(Capsule())
                    }

                    Spacer()

                    Button {
                        vm.mergeToSingleDay()
                    } label: {
                        Text(isFr ? "Fusionner en 1 jour" : "Merge to 1 day")
                            .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                            .foregroundStyle(CadenceColors.inkMuted)
                    }
                }
            }
            .padding(12)
            .background(CadenceColors.pod.opacity(0.45))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        } else if vm.canSliceIntoMultiDay {
            VStack(alignment: .leading, spacing: 10) {
                Text(isFr ? "Découper en voyage multi-jours" : "Split into multi-day tour")
                    .font(CadenceFonts.font(size: 14, weight: .bold, voice: .rounded, relativeTo: .subheadline))

                HStack(spacing: 8) {
                    ForEach([2, 3, 4], id: \.self) { days in
                        CadenceChip("\(days)d", theme: .yellowVest, isSelected: false) {
                            vm.openSlicer(days: days)
                        }
                    }
                    Spacer()
                    Button {
                        vm.openSlicer()
                    } label: {
                        Text(isFr ? "Ouvrir le découpeur" : "Open Stage Slicer")
                            .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(CadenceColors.volt)
                            .foregroundStyle(Color(red: 17 / 255, green: 17 / 255, blue: 17 / 255))
                            .clipShape(Capsule())
                    }
                }
            }
            .padding(12)
            .background(CadenceColors.pod)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    private func tourTile(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(CadenceFonts.font(size: 10.5, weight: .medium, voice: .rounded, relativeTo: .caption2))
                .foregroundStyle(CadenceColors.inkMuted)
            Text(value)
                .font(CadenceFonts.font(size: 13.5, weight: .bold, voice: .rounded, relativeTo: .caption))
                .foregroundStyle(CadenceColors.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(CadenceColors.pod)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: - Date & Time Bindings

    private var dateBinding: Binding<Date> {
        Binding(
            get: {
                let fmt = DateFormatter()
                fmt.dateFormat = "yyyy-MM-dd"
                fmt.locale = Locale(identifier: "en_US_POSIX")
                if let str = vm.draft.departureDate, let parsed = fmt.date(from: str) {
                    return parsed
                }
                return Date()
            },
            set: { newDate in
                let fmt = DateFormatter()
                fmt.dateFormat = "yyyy-MM-dd"
                fmt.locale = Locale(identifier: "en_US_POSIX")
                vm.draft.departureDate = fmt.string(from: newDate)
            }
        )
    }

    private var anchorTimeBinding: Binding<Date> {
        Binding(
            get: {
                let hhmm = vm.draft.arriveAtMode == true
                    ? vm.draft.office.targetGateArrivalTime
                    : (vm.draft.departureTime ?? "08:00")
                let parts = hhmm.split(separator: ":").compactMap { Int($0) }
                var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
                comps.hour = parts.count >= 1 ? parts[0] : 8
                comps.minute = parts.count >= 2 ? parts[1] : 0
                return Calendar.current.date(from: comps) ?? Date()
            },
            set: { newDate in
                let comps = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                let formatted = String(format: "%02d:%02d", comps.hour ?? 8, comps.minute ?? 0)
                if vm.draft.arriveAtMode == true {
                    vm.draft.office.targetGateArrivalTime = formatted
                } else {
                    vm.draft.departureTime = formatted
                }
            }
        )
    }
}
