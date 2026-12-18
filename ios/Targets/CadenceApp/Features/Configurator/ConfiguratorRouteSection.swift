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
                                .clipShape(RoundedRectangle(cornerRadius: CadenceGeometry.podRadius, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: CadenceGeometry.podRadius, style: .continuous)
                                        .strokeBorder(CadenceColors.hairlineSubtle, lineWidth: 1)
                                )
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

                        // Route Mode Switcher: Point A → B | Start from A | Import GPX
                        VStack(alignment: .leading, spacing: 6) {
                            Text(isFr ? "Type d'itinéraire" : "Route type")
                                .cadenceFont(.caption, voice: .rounded)
                                .foregroundStyle(CadenceColors.inkSecondary)

                            CadenceSegmentedControl(
                                selection: Binding(
                                    get: { vm.routeMode },
                                    set: { vm.selectRouteMode($0) }
                                ),
                                options: ConfiguratorRouteMode.allCases,
                                titleProvider: { $0.label(isFr: isFr) }
                            )
                        }

                        if let importErr = vm.importFileError {
                            Text(importErr)
                                .font(.caption)
                                .foregroundStyle(CadenceColors.beaconRed)
                        }

                        // Mode-specific Route Controls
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
                get: { vm.isArriveAtMode },
                set: { vm.setArriveAtMode($0) }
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
                    Text(
                        vm.isArriveAtMode
                            ? (vm.archetype == .commute
                                ? (isFr ? "Arrivée portillon" : "Gate arrival")
                                : (isFr ? "Arrivée cible" : "Target arrival"))
                            : (isFr ? "Départ" : "Leave at")
                    )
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

            if vm.isArriveAtMode && vm.archetype == .commute {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(isFr ? "Prise de poste / bureau" : "Work / shift start")
                            .cadenceFont(.caption, voice: .rounded)
                            .foregroundStyle(CadenceColors.inkSecondary)
                        Text(isFr ? "Recalcule automatiquement l'arrivée au portillon." : "Automatically shifts your gate arrival buffer.")
                            .font(CadenceFonts.font(size: 11, weight: .regular, voice: .sharp, relativeTo: .caption2))
                            .foregroundStyle(CadenceColors.inkMuted)
                    }
                    Spacer()
                    DatePicker(
                        "",
                        selection: shiftStartTimeBinding,
                        displayedComponents: .hourAndMinute
                    )
                    .labelsHidden()
                }
                .padding(12)
                .background(CadenceColors.pod)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
    }

    private var routeEndpointControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch vm.routeMode {
            case .corridor:
                corridorEndpointControls
                distanceAndElevationSliders

            case .startFromPointA:
                startFromPointAControls

            case .gpxImport:
                gpxImportControls
                distanceAndElevationSliders
            }
        }
    }

    private var corridorEndpointControls: some View {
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
        }
    }

    private var startFromPointAControls: some View {
        let emerald = CadenceChipTokens.tokens(for: LayeredTokenTheme.emerald)
        let presets: [Double] = [30, 50, 65, 100, 150]

        return VStack(alignment: .leading, spacing: 12) {
            // Point A Starting Address
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text("A")
                        .font(CadenceFonts.font(size: 11, weight: .bold, voice: .rounded, relativeTo: .caption2))
                        .foregroundStyle(.white)
                        .frame(width: 20, height: 20)
                        .background(emerald.primary)
                        .clipShape(Circle())

                    Text(isFr ? "Point de départ (et d'arrivée)" : "Starting location (round trip)")
                        .cadenceFont(.caption, voice: .rounded)
                        .foregroundStyle(CadenceColors.inkSecondary)
                }

                TextField(
                    isFr ? "Votre adresse, ville ou point de départ…" : "Your house, town, or start address…",
                    text: Binding(
                        get: { vm.originQuery },
                        set: { vm.searchOrigin($0) }
                    )
                )
                .cadenceFont(.body, voice: .sharp, tabular: false)
                .padding(11)
                .background(CadenceColors.pod)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                if !vm.originSuggestions.isEmpty {
                    suggestionList(vm.originSuggestions) { s in
                        vm.selectOriginSuggestion(s)
                    }
                }
            }

            // Optional Pass-through stop search so riders can steer the loop through their usual towns/roads
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    CadenceKeylineIcon(.mapPin, size: 13)
                        .foregroundStyle(CadenceColors.inkSecondary)
                    Text(isFr ? "Passer par (optionnel)" : "Pass through (optional)")
                        .cadenceFont(.caption, voice: .rounded)
                        .foregroundStyle(CadenceColors.inkSecondary)
                }

                TextField(
                    isFr ? "Ajouter un village ou route habituelle…" : "Add a town or road you usually ride…",
                    text: Binding(
                        get: { vm.passThroughQuery },
                        set: { vm.searchPassThrough($0) }
                    )
                )
                .cadenceFont(.body, voice: .sharp, tabular: false)
                .padding(11)
                .background(CadenceColors.pod)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                if !vm.passThroughSuggestions.isEmpty {
                    suggestionList(vm.passThroughSuggestions) { s in
                        Task { @MainActor in CadenceHaptics.selection() }
                        vm.selectPassThroughSuggestion(s)
                    }
                }

                if let viaStops = vm.draft.route.waypoints, !viaStops.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(Array(viaStops.enumerated()), id: \.element.id) { idx, wp in
                                HStack(spacing: 6) {
                                    Text("\(idx + 1)")
                                        .font(CadenceFonts.font(size: 10, weight: .bold, voice: .rounded, relativeTo: .caption2))
                                        .foregroundStyle(Color(red: 17 / 255, green: 17 / 255, blue: 17 / 255))
                                        .frame(width: 18, height: 18)
                                        .background(CadenceColors.volt)
                                        .clipShape(Circle())

                                    Text(wp.name)
                                        .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                                        .foregroundStyle(CadenceColors.ink)
                                        .lineLimit(1)

                                    Button {
                                        Task { @MainActor in CadenceHaptics.selection() }
                                        vm.removeWaypoint(id: wp.id)
                                        Task { await vm.recalculateBikeRoute() }
                                    } label: {
                                        CadenceKeylineIcon(.x, size: 11)
                                            .foregroundStyle(CadenceColors.inkMuted)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.leading, 6)
                                .padding(.trailing, 10)
                                .padding(.vertical, 6)
                                .background(CadenceColors.pod)
                                .clipShape(Capsule())
                            }
                        }
                    }
                }
            }

            // Shape selector: Circular loop vs Out & back
            HStack(spacing: 8) {
                CadenceChip(
                    isFr ? "Boucle circulaire" : "Circular loop",
                    theme: vm.loopShape == .loop ? .emerald : .greyscale,
                    icon: .refreshCw,
                    isSelected: vm.loopShape == .loop
                ) {
                    vm.loopShape = .loop
                }

                CadenceChip(
                    isFr ? "Aller-retour" : "Out & back",
                    theme: vm.loopShape == .outAndBack ? .emerald : .greyscale,
                    icon: .arrowRightLeft,
                    isSelected: vm.loopShape == .outAndBack
                ) {
                    vm.loopShape = .outAndBack
                }

                Spacer()
            }

            // Target distance slider + quick presets (including 65 km)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(isFr ? "Distance cible (aller-retour)" : "Target round-trip distance")
                        .cadenceFont(.caption, voice: .rounded)
                        .foregroundStyle(CadenceColors.inkSecondary)
                    Spacer()
                    Text("\(Int(vm.targetLoopDistanceKm.rounded())) km")
                        .cadenceFont(.sectionHeading)
                        .foregroundStyle(CadenceColors.ink)
                }

                PelotonSlider(
                    value: Binding(
                        get: { vm.targetLoopDistanceKm },
                        set: { vm.setTargetLoopDistance($0) }
                    ),
                    in: 10...300,
                    step: 1,
                    label: "Distance"
                )

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(presets, id: \.self) { km in
                            let selected = Int(vm.targetLoopDistanceKm.rounded()) == Int(km)
                            CadenceChip(
                                "\(Int(km)) km",
                                theme: selected ? .emerald : .greyscale,
                                isSelected: selected
                            ) {
                                vm.setTargetLoopDistance(km)
                            }
                        }
                    }
                }
            }

            // Reach summary banner
            HStack(spacing: 8) {
                CadenceKeylineIcon(.mapPin, size: 15)
                    .foregroundStyle(emerald.primary)
                Text(
                    vm.originQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        ? (isFr ? "Choisissez un point de départ" : "Pick your starting location")
                        : vm.originQuery.split(separator: ",").first.map(String.init) ?? vm.originQuery
                )
                .font(CadenceFonts.font(size: 12.5, weight: .semibold, voice: .rounded, relativeTo: .caption))
                .foregroundStyle(emerald.primary)
                .lineLimit(1)

                Spacer()

                Text(
                    isFr
                        ? "~\(String(format: "%.0f", vm.estimatedMaxReachKm)) km max · \(vm.compassDirectionLabel)"
                        : "~\(String(format: "%.0f", vm.estimatedMaxReachKm)) km reach · \(vm.compassDirectionLabel)"
                )
                .font(CadenceFonts.font(size: 11.5, weight: .bold, voice: .rounded, relativeTo: .caption2, tabular: true))
                .foregroundStyle(emerald.primary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(emerald.surface)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            // Primary Loop Generation CTAs
            let hasPassThroughStops = !(vm.draft.route.waypoints ?? []).isEmpty
            HStack(spacing: 8) {
                Button {
                    Task {
                        await MainActor.run { CadenceHaptics.selection() }
                        if hasPassThroughStops {
                            await vm.recalculateBikeRoute()
                        } else {
                            await vm.generateLoopFromPointA(rotateDirection: false)
                        }
                    }
                } label: {
                    HStack(spacing: 7) {
                        if vm.isRouting {
                            ProgressView()
                                .controlSize(.small)
                                .tint(Color(red: 17 / 255, green: 17 / 255, blue: 17 / 255))
                        } else {
                            CadenceKeylineIcon(.compass, size: 15)
                        }
                        Text(
                            hasPassThroughStops
                                ? (isFr ? "Tracer via mes étapes" : "Route via stops")
                                : (vm.loopShape == .outAndBack
                                    ? (isFr ? "Tracer l'aller-retour" : "Generate out & back")
                                    : (isFr ? "Tracer la boucle" : "Generate bike loop"))
                        )
                        .font(CadenceFonts.font(size: 13, weight: .bold, voice: .rounded, relativeTo: .caption))
                    }
                    .foregroundStyle(Color(red: 17 / 255, green: 17 / 255, blue: 17 / 255))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(CadenceColors.volt)
                    .clipShape(Capsule())
                }
                .buttonStyle(CadencePressScaleButtonStyle())
                .disabled(vm.isRouting)

                Button {
                    Task {
                        await MainActor.run { CadenceHaptics.selection() }
                        await vm.generateLoopFromPointA(rotateDirection: true)
                    }
                } label: {
                    HStack(spacing: 5) {
                        CadenceKeylineIcon(.refreshCw, size: 14)
                        Text(isFr ? "Autre cap" : "Spin")
                            .font(CadenceFonts.font(size: 12.5, weight: .semibold, voice: .rounded, relativeTo: .caption))
                    }
                    .foregroundStyle(CadenceColors.ink)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .background(CadenceColors.pod)
                    .clipShape(Capsule())
                }
                .buttonStyle(CadencePressScaleButtonStyle())
                .disabled(vm.isRouting)
                .accessibilityLabel(isFr ? "Essayer une autre direction" : "Try another direction")
            }

            if let note = vm.loopStatusNote {
                HStack(spacing: 6) {
                    CadenceKeylineIcon(.circleCheck, size: 14)
                        .foregroundStyle(emerald.primary)
                    Text(note)
                        .font(CadenceFonts.font(size: 12, weight: .medium, voice: .sharp, relativeTo: .caption))
                        .foregroundStyle(CadenceColors.inkSecondary)
                }
            }

            // Free-ride switch: ride your own roads without off-route nags on iPhone or Apple Watch
            Toggle(isOn: Binding(
                get: { vm.isFreeRideMode },
                set: { vm.isFreeRideMode = $0 }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(isFr ? "Trajet libre (je connais la route)" : "Free ride (I know the roads)")
                        .font(CadenceFonts.font(size: 13.5, weight: .semibold, voice: .rounded, relativeTo: .subheadline))
                        .foregroundStyle(CadenceColors.ink)
                    Text(
                        isFr
                            ? "Aucune alerte hors trace sur iPhone ou Watch. Garde le GPS, la météo et les rappels ravito."
                            : "No off-route alerts on iPhone or Watch. Keeps live GPS distance, weather, and eat/drink reminders."
                    )
                    .font(CadenceFonts.font(size: 11.5, weight: .regular, voice: .sharp, relativeTo: .caption2))
                    .foregroundStyle(CadenceColors.inkMuted)
                }
            }
            .tint(emerald.primary)
            .padding(12)
            .background(CadenceColors.pod)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            // Elevation fine-tune slider
            elevationSlider
        }
    }

    private var gpxImportControls: some View {
        let sky = CadenceChipTokens.tokens(for: LayeredTokenTheme.sky)
        return VStack(alignment: .leading, spacing: 10) {
            Button {
                showRouteFileImporter = true
            } label: {
                VStack(spacing: 6) {
                    CadenceKeylineIcon(.upload, size: 22)
                        .foregroundStyle(sky.primary)

                    Text(
                        vm.draft.route.gpxFileName.flatMap { $0.isEmpty ? nil : $0 }
                            ?? (isFr ? "Importer un fichier .GPX, .TCX ou .FIT" : "Import a .GPX, .TCX, or Garmin .FIT file")
                    )
                    .font(CadenceFonts.font(size: 13.5, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                    .foregroundStyle(CadenceColors.ink)
                    .lineLimit(1)
                    .truncationMode(.middle)

                    Text(isFr ? "Touchez pour parcourir vos fichiers (Komoot, Strava, Garmin)" : "Tap to browse files from Komoot, Strava, or Garmin")
                        .font(CadenceFonts.font(size: 11.5, weight: .regular, voice: .sharp, relativeTo: .caption2))
                        .foregroundStyle(CadenceColors.inkMuted)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .padding(.horizontal, 12)
                .background(CadenceColors.pod)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(CadencePressScaleButtonStyle())

            if let gpxName = vm.draft.route.gpxFileName, !gpxName.isEmpty {
                CadenceBadge(gpxName, theme: .emerald, icon: .circleCheck, size: .sm)
            }
        }
    }

    private var distanceAndElevationSliders: some View {
        VStack(alignment: .leading, spacing: 10) {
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

            elevationSlider
        }
    }

    private var elevationSlider: some View {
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

            if vm.routeMode != .gpxImport {
                let hasManualVia = !(vm.draft.route.waypoints ?? []).isEmpty
                let buttonLabel: String = {
                    if vm.routeMode == .startFromPointA {
                        if hasManualVia {
                            return isFr ? "Recalculer la boucle via les étapes" : "Recalculate loop via stops"
                        }
                        return isFr ? "Recalculer la boucle" : "Refresh bike loop"
                    }
                    return isFr ? "Calculer l'itinéraire vélo" : "Calculate bike route"
                }()

                if vm.routeMode == .corridor || hasManualVia {
                    Button {
                        Task { await vm.recalculateBikeRoute() }
                    } label: {
                        HStack(spacing: 8) {
                            if vm.isRouting {
                                ProgressView().controlSize(.small)
                            } else {
                                CadenceKeylineIcon(.refreshCw, size: 14)
                            }
                            Text(buttonLabel)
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
                let hhmm = vm.isArriveAtMode
                    ? (vm.draft.office.targetGateArrivalTime.isEmpty
                        ? vm.timeline.gateArrivalTime
                        : vm.draft.office.targetGateArrivalTime)
                    : (vm.draft.departureTime ?? vm.timeline.hardDepartureTime)
                return dateFromHHMM(hhmm)
            },
            set: { newDate in
                vm.setAnchorTime(hhmmFromDate(newDate))
            }
        )
    }

    private var shiftStartTimeBinding: Binding<Date> {
        Binding(
            get: {
                let hhmm = vm.draft.office.shiftStartTime.isEmpty
                    ? vm.timeline.shiftStartTime
                    : vm.draft.office.shiftStartTime
                return dateFromHHMM(hhmm)
            },
            set: { newDate in
                vm.setShiftStartTime(hhmmFromDate(newDate))
            }
        )
    }

    private func dateFromHHMM(_ hhmm: String) -> Date {
        let parts = hhmm.split(separator: ":").compactMap { Int($0) }
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        comps.hour = parts.count >= 1 ? parts[0] : 8
        comps.minute = parts.count >= 2 ? parts[1] : 0
        return Calendar.current.date(from: comps) ?? Date()
    }

    private func hhmmFromDate(_ date: Date) -> String {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", comps.hour ?? 8, comps.minute ?? 0)
    }
}
