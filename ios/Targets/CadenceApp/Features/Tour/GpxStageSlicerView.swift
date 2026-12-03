import SwiftUI
import CadenceCore
import CadenceServices
import CadenceMap
import CadenceDesignSystem

/// Multi-Day GPX Stage Slicer matching `GpxStageSlicerModal.tsx`.
public struct GpxStageSlicerView: View {
    @Environment(CadenceAppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var vm: GpxStageSlicerViewModel?

    private let trip: TripProfile
    private let initialDays: Int?
    private let onApply: (TripProfile) -> Void

    public init(
        trip: TripProfile,
        initialDays: Int? = nil,
        onApply: @escaping (TripProfile) -> Void
    ) {
        self.trip = trip
        self.initialDays = initialDays
        self.onApply = onApply
    }

    private var isFr: Bool { appState.lang == .fr }

    public var body: some View {
        NavigationStack {
            Group {
                if let vm, let spine = vm.spine {
                    slicerBody(vm: vm, spine: spine)
                } else {
                    ContentUnavailableView(
                        isFr ? "Trace GPS requise" : "GPS track required",
                        systemImage: "point.topleft.down.curvedto.point.bottomright.up",
                        description: Text(
                            isFr
                                ? "Importez un fichier GPX ou calculez un itinéraire d'au moins 5 km pour le découper en étapes."
                                : "Import a GPX file or calculate a route of at least 5 km to slice it into daily stages."
                        )
                    )
                    .background(CadenceColors.canvas)
                }
            }
            .navigationTitle(isFr ? "Découpeur multi-étapes" : "Stage Slicer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(isFr ? "Fermer" : "Close") {
                        dismiss()
                    }
                    .foregroundStyle(CadenceColors.ink)
                }
            }
        }
        .onAppear {
            if vm == nil {
                let model = GpxStageSlicerViewModel(
                    trip: trip,
                    riderSpecs: appState.riderSpecs,
                    lang: appState.lang,
                    initialDays: initialDays,
                    overnightFinder: appState.overnightFinderService
                )
                vm = model
                model.resolveAllCutTownNames()
            }
        }
    }

    @ViewBuilder
    private func slicerBody(vm: GpxStageSlicerViewModel, spine: FullTourSpine) -> some View {
        let mapTheme: CadenceMapTheme = colorScheme == .dark ? .oledDark : .tarmacLight
        let previews = vm.previews

        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 14) {
                    // 1. Top Controls Bar: Day Stepper + Effort/Distance + Ride Settings Popover
                    controlsHeader(vm: vm, spine: spine)

                    // 2. Multi-Color MapLibre Stage Map
                    ZStack(alignment: .bottomLeading) {
                        CadenceMapView(
                            state: vm.mapRenderState(for: mapTheme),
                            edgePadding: UIEdgeInsets(top: 32, left: 28, bottom: 32, right: 28),
                            onSelectMarker: { markerId in
                                Task { @MainActor in CadenceHaptics.selection() }
                                vm.handleMarkerSelection(markerId)
                            },
                            onTapCoordinate: { coord in
                                if vm.activeCutIdx != nil {
                                    Task { @MainActor in CadenceHaptics.selection() }
                                    vm.snapActiveCutToCoordinate(coord)
                                }
                            }
                        )
                        .frame(height: 230)
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))

                        if let cutIdx = vm.activeCutIdx {
                            Text(
                                isFr
                                    ? "Nuit \(cutIdx + 1) sélectionnée — touchez la carte ou un hébergement"
                                    : "Night \(cutIdx + 1) selected — tap map or a sleep stop to snap"
                            )
                            .font(CadenceFonts.font(size: 11, weight: .semibold, voice: .rounded, relativeTo: .caption2))
                            .foregroundStyle(Color(red: 17 / 255, green: 17 / 255, blue: 17 / 255))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(CadenceColors.volt)
                            .clipShape(Capsule())
                            .padding(10)
                        }
                    }

                    // 3. Interactive Elevation Chart with Draggable Cut Handles
                    SlicerElevationChartView(
                        spine: spine,
                        cutDistancesKm: vm.cutDistancesKm,
                        activeCutIdx: vm.activeCutIdx,
                        scrubDistKm: vm.scrubDistKm,
                        onSelectCut: { idx in
                            vm.activeCutIdx = (vm.activeCutIdx == idx) ? nil : idx
                        },
                        onMoveCut: { idx, km in
                            vm.moveCut(index: idx, toKm: km)
                        },
                        onScrub: { km in
                            vm.scrubDistKm = km
                        }
                    )

                    // 4. Daily Stage Cards + Night-Stop Overnight Finder
                    VStack(spacing: 12) {
                        ForEach(Array(previews.enumerated()), id: \.element.dayNumber) { idx, stage in
                            stagePreviewCard(vm: vm, stage: stage, index: idx, totalStages: previews.count)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }

            // Sticky Bottom Action Bar
            bottomApplyBar(vm: vm)
        }
        .background(CadenceColors.canvas)
    }

    private func controlsHeader(vm: GpxStageSlicerViewModel, spine: FullTourSpine) -> some View {
        @Bindable var model = vm
        return VStack(spacing: 10) {
            HStack(spacing: 10) {
                // Day count stepper
                HStack(spacing: 8) {
                    Button {
                        Task { @MainActor in CadenceHaptics.selection() }
                        vm.setDayCount(vm.dayCount - 1)
                    } label: {
                        Image(systemName: "minus")
                            .font(.system(size: 12, weight: .bold))
                            .frame(width: 30, height: 30)
                            .background(CadenceColors.pod)
                            .clipShape(Circle())
                    }
                    .disabled(vm.dayCount <= 2)

                    Text(isFr ? "\(vm.dayCount) jours" : "\(vm.dayCount) days")
                        .font(CadenceFonts.font(size: 14, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                        .foregroundStyle(CadenceColors.ink)
                        .frame(minWidth: 56)

                    Button {
                        Task { @MainActor in CadenceHaptics.selection() }
                        vm.setDayCount(vm.dayCount + 1)
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 12, weight: .bold))
                            .frame(width: 30, height: 30)
                            .background(CadenceColors.pod)
                            .clipShape(Circle())
                    }
                    .disabled(vm.dayCount >= 10)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(CadenceColors.card)
                .clipShape(Capsule())

                // Effort vs Distance balance toggle
                HStack(spacing: 4) {
                    balancePill(vm: vm, mode: .effort, label: isFr ? "Effort" : "Effort")
                    balancePill(vm: vm, mode: .distance, label: "km")
                }
                .padding(4)
                .background(CadenceColors.card)
                .clipShape(Capsule())

                Spacer()

                // Ride settings popover button
                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    model.showRideSettingsPopover.toggle()
                } label: {
                    HStack(spacing: 4) {
                        CadenceKeylineIcon(.slidersHorizontal, size: 13)
                        Text("\(Int(vm.targetSpeedKmH.rounded()))")
                            .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption))
                    }
                    .foregroundStyle(CadenceColors.ink)
                    .padding(.horizontal, 12)
                    .frame(height: 36)
                    .background(CadenceColors.card)
                    .clipShape(Capsule())
                }
                .popover(isPresented: $model.showRideSettingsPopover) {
                    rideSettingsPopover(vm: vm)
                        .presentationCompactAdaptation(.popover)
                }
            }

            HStack {
                Text("\(Int(spine.totalDistanceKm.rounded())) km · +\(spine.totalElevationGainM) m")
                    .cadenceFont(.caption, voice: .rounded)
                    .foregroundStyle(CadenceColors.inkMuted)
                Spacer()
                Text("\(vm.dailyStartTime) · \(Int(vm.targetSpeedKmH.rounded())) km/h · \(String(format: "%.1f", vm.luggageWeightKg)) kg")
                    .cadenceFont(.caption, voice: .rounded)
                    .foregroundStyle(CadenceColors.inkSecondary)
            }
            .padding(.horizontal, 4)
        }
    }

    private func balancePill(vm: GpxStageSlicerViewModel, mode: StageSliceBalanceMode, label: String) -> some View {
        let selected = vm.balanceMode == mode
        return Button {
            Task { @MainActor in CadenceHaptics.selection() }
            vm.setBalanceMode(mode)
        } label: {
            Text(label)
                .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                .foregroundStyle(selected ? Color(red: 17 / 255, green: 17 / 255, blue: 17 / 255) : CadenceColors.inkMuted)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(selected ? CadenceColors.volt : Color.clear)
                .clipShape(Capsule())
        }
    }

    private func rideSettingsPopover(vm: GpxStageSlicerViewModel) -> some View {
        @Bindable var model = vm
        let pacePresets: [(String, Double)] = [
            (isFr ? "Cool" : "Relaxed", 17),
            (isFr ? "Régulier" : "Steady", 20),
            (isFr ? "Soutenu" : "Moderate", 23),
            (isFr ? "Rapide" : "Fast", 26),
        ]
        let loadPresets: [(String, Double)] = [
            (isFr ? "Léger" : "Light", 1.5),
            (isFr ? "Sac" : "Daypack", 4),
            ("Bikepacking", 8),
            (isFr ? "Chargé" : "Heavy", 14),
        ]
        let timePresets = ["07:30", "08:00", "08:30", "09:00", "09:30"]

        return VStack(alignment: .leading, spacing: 14) {
            Text(isFr ? "Paramètres quotidiens" : "Daily ride settings")
                .font(CadenceFonts.font(size: 15, weight: .bold, voice: .rounded, relativeTo: .headline))

            VStack(alignment: .leading, spacing: 6) {
                Text(isFr ? "Heure de départ" : "Daily start time")
                    .cadenceFont(.caption, voice: .rounded)
                    .foregroundStyle(CadenceColors.inkMuted)
                CadenceFlowLayout(spacing: 6, lineSpacing: 8) {
                    ForEach(timePresets, id: \.self) { hhmm in
                        CadenceChip(hhmm, theme: .yellowVest, isSelected: vm.dailyStartTime == hhmm) {
                            model.dailyStartTime = hhmm
                        }
                        .fixedSize(horizontal: true, vertical: false)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(isFr ? "Allure cible" : "Target pace")
                    .cadenceFont(.caption, voice: .rounded)
                    .foregroundStyle(CadenceColors.inkMuted)
                CadenceFlowLayout(spacing: 6, lineSpacing: 8) {
                    ForEach(pacePresets, id: \.0) { label, speed in
                        CadenceChip("\(label) \(Int(speed))", theme: .yellowVest, isSelected: abs(vm.targetSpeedKmH - speed) < 0.6) {
                            model.targetSpeedKmH = speed
                        }
                        .fixedSize(horizontal: true, vertical: false)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(isFr ? "Chargement" : "Cargo load")
                    .cadenceFont(.caption, voice: .rounded)
                    .foregroundStyle(CadenceColors.inkMuted)
                CadenceFlowLayout(spacing: 6, lineSpacing: 8) {
                    ForEach(loadPresets, id: \.0) { label, kg in
                        CadenceChip(label, theme: .yellowVest, isSelected: abs(vm.luggageWeightKg - kg) < 0.3) {
                            model.luggageWeightKg = kg
                        }
                        .fixedSize(horizontal: true, vertical: false)
                    }
                }
            }
        }
        .padding(16)
        .frame(width: 320, alignment: .leading)
    }

    @ViewBuilder
    private func stagePreviewCard(
        vm: GpxStageSlicerViewModel,
        stage: SlicedStagePreview,
        index: Int,
        totalStages: Int
    ) -> some View {
        @Bindable var model = vm
        let stageColor = Color(hex: stage.color)
        let isFocused = vm.focusedStageIdx == index

        VStack(alignment: .leading, spacing: 10) {
            // Top Row: Day pill, distance, elevation, arrival ETA & sunset warning
            HStack(spacing: 8) {
                Text(isFr ? "Jour \(stage.dayNumber)" : "Day \(stage.dayNumber)")
                    .font(CadenceFonts.font(size: 11, weight: .bold, voice: .rounded, relativeTo: .caption2))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(stageColor)
                    .clipShape(Capsule())

                Text(stage.departureDate)
                    .cadenceFont(.caption, voice: .rounded)
                    .foregroundStyle(CadenceColors.inkMuted)

                Spacer()

                Text("\(String(format: "%.1f", stage.distanceKm)) km · +\(stage.elevationGainM) m")
                    .font(CadenceFonts.font(size: 12.5, weight: .bold, voice: .rounded, relativeTo: .caption))
                    .foregroundStyle(CadenceColors.ink)
            }

            // Origin -> Destination editable labels
            HStack(spacing: 8) {
                Text(stage.originLabel)
                    .font(CadenceFonts.font(size: 13.5, weight: .semibold, voice: .rounded, relativeTo: .subheadline))
                    .foregroundStyle(CadenceColors.ink)
                    .lineLimit(1)

                CadenceKeylineIcon(.arrowRight, size: 12)
                    .foregroundStyle(CadenceColors.inkMuted)

                if index < totalStages - 1 {
                    TextField(
                        isFr ? "Ville étape \(stage.dayNumber)" : "Stop \(stage.dayNumber) town",
                        text: Binding(
                            get: { vm.cutLabels[index] ?? stage.destLabel },
                            set: { model.cutLabels[index] = $0 }
                        )
                    )
                    .font(CadenceFonts.font(size: 13.5, weight: .semibold, voice: .rounded, relativeTo: .subheadline))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(CadenceColors.pod)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                } else {
                    TextField(
                        isFr ? "Arrivée finale" : "Final finish",
                        text: Binding(
                            get: { vm.endLabel.isEmpty ? stage.destLabel : vm.endLabel },
                            set: { model.endLabel = $0 }
                        )
                    )
                    .font(CadenceFonts.font(size: 13.5, weight: .semibold, voice: .rounded, relativeTo: .subheadline))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(CadenceColors.pod)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }

            // Timing & Sunset row
            HStack(spacing: 8) {
                Text("\(stage.departureTime) → \(stage.estimatedArrivalHHMM) · \(stage.movingTimeFormatted)")
                    .cadenceFont(.caption, voice: .rounded)
                    .foregroundStyle(CadenceColors.inkSecondary)

                Spacer()

                if stage.arrivesAfterSunset {
                    CadenceBadge(isFr ? "Après coucher (\(stage.sunsetHHMM))" : "After sunset (\(stage.sunsetHHMM))", theme: .rose, size: .sm)
                } else if stage.arrivesNearSunset {
                    CadenceBadge(isFr ? "Proche nuit (\(stage.sunsetHHMM))" : "Near sunset (\(stage.sunsetHHMM))", theme: .amber, size: .sm)
                }
            }

            // Night boundary sleep-stop discovery (only between stages)
            if index < totalStages - 1 {
                Divider()

                VStack(alignment: .leading, spacing: 8) {
                    VStack(alignment: .leading, spacing: 8) {
                        Button {
                            Task {
                                await vm.findSleepStops(forCutIndex: index)
                            }
                        } label: {
                            HStack(spacing: 5) {
                                if vm.loadingSpotsCutIdx == index {
                                    ProgressView().controlSize(.mini)
                                } else {
                                    CadenceKeylineIcon(.tent, size: 13)
                                }
                                Text(isFr ? "Trouver un hébergement (N\(index + 1))" : "Find sleep stops (N\(index + 1))")
                                    .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                                    .lineLimit(1)
                            }
                            .fixedSize(horizontal: true, vertical: false)
                            .foregroundStyle(CadenceColors.ink)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(CadenceColors.pod)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())

                        TextField(
                            isFr ? "Note bivouac / hôtel..." : "Camp / hotel note...",
                            text: Binding(
                                get: { vm.cutAccommodationNotes[index] ?? "" },
                                set: { model.cutAccommodationNotes[index] = $0 }
                            )
                        )
                        .font(CadenceFonts.font(size: 12, weight: .regular, voice: .sharp, relativeTo: .caption))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(CadenceColors.pod)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }

                    if let spots = vm.overnightSpotsByCut[index], !spots.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(spots.prefix(12)) { spot in
                                    let theme: LayeredTokenTheme = switch spot.kind {
                                    case .campsite: .emerald
                                    case .lodging: .purple
                                    case .station: .sky
                                    case .town: .amber
                                    }
                                    CadenceChip(
                                        "\(spot.name) · \(String(format: "%.1f", spot.distanceFromCutKm)) km",
                                        theme: theme,
                                        isSelected: vm.cutAccommodationNotes[index] == spot.name
                                    ) {
                                        vm.snapCut(index: index, toSpot: spot)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(CadenceColors.card)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(isFocused ? stageColor : CadenceColors.ink.opacity(0.06), lineWidth: isFocused ? 2 : 1)
        )
        .onTapGesture {
            vm.focusedStageIdx = (vm.focusedStageIdx == index) ? nil : index
        }
    }

    private func bottomApplyBar(vm: GpxStageSlicerViewModel) -> some View {
        VStack(spacing: 8) {
            YellowVestButton(
                isFr ? "Appliquer ce parcours en \(vm.dayCount) étapes" : "Apply \(vm.dayCount)-day tour",
                systemImage: "checkmark",
                fullWidth: true
            ) {
                if let applied = vm.buildAppliedTrip() {
                    onApply(applied)
                    dismiss()
                }
            }

            if vm.isAlreadyMultiDay {
                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    let merged = vm.buildMergedSingleDayTrip()
                    onApply(merged)
                    dismiss()
                } label: {
                    Text(isFr ? "Fusionner en 1 seule journée" : "Merge back into 1 day")
                        .font(CadenceFonts.font(size: 13, weight: .semibold, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(CadenceColors.inkMuted)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(CadenceColors.card)
    }
}

private extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >> 8) & 0xFF) / 255.0
        let b = Double(value & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}
