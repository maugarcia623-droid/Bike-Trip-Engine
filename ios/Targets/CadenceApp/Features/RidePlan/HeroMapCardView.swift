import SwiftUI
import CadenceCore
import CadenceMap
import CadenceDesignSystem

public struct HeroMapCardView: View {
    @Environment(CadenceAppState.self) private var appState
    @Bindable var viewModel: RidePlanViewModel
    @Environment(\.colorScheme) private var colorScheme

    @State private var showFullscreenMap = false
    @State private var showPacePopover = false
    @State private var showTimePopover = false
    @State private var showCargoPopover = false
    @State private var showArchetypePopover = false

    private var isFr: Bool { viewModel.lang == .fr }

    private var mapTheme: CadenceMapTheme {
        colorScheme == .dark ? .oledDark : .tarmacLight
    }

    public var body: some View {
        let physics = viewModel.physics
        let timeline = viewModel.timeline
        let brief = viewModel.rideBrief
        let surface = viewModel.surfaceBreakdown
        let yellowVest = CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest)
        let elevGain = Int((viewModel.trip.route.elevationGainM ?? 0).rounded())
        let unpavedPct = Int((surface.gravelPct + surface.singletrackPct).rounded())
        let pavedPct = max(0, 100 - unpavedPct)
        let cargoKg = viewModel.trip.physics.luggageWeightKg ?? viewModel.trip.physics.gearWeightKg
        let totalStopsMin = brief.totalStopsMin

        VStack(alignment: .leading, spacing: 0) {
            // 1. Full-Bleed Map Backdrop with Unified Floating Pill Toolbar
            //    and Clean Dissolve into Title + Interactive Pills (Matches Web Mobile Image 3!)
            ZStack(alignment: .top) {
                CadenceMapView(
                    state: viewModel.mapRenderState(for: mapTheme),
                    edgePadding: UIEdgeInsets(top: 66, left: 28, bottom: 44, right: 28),
                    onSelectAmenity: { amenityId in
                        viewModel.selectedAmenityId = amenityId
                        if amenityId != nil {
                            viewModel.selectedTab = .fuel
                        }
                    }
                )
                .frame(height: 256)

                // Soft dissolve into white card surface at bottom of map
                VStack {
                    Spacer()
                    LinearGradient(
                        stops: [
                            .init(color: CadenceColors.card.opacity(0.0), location: 0.0),
                            .init(color: CadenceColors.card.opacity(0.75), location: 0.65),
                            .init(color: CadenceColors.card, location: 1.0),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 58)
                    .allowsHitTesting(false)
                }
                .frame(height: 256)

                // Single Sleek Floating Pill Toolbar centered at top of map
                floatingHeroToolbar
                    .padding(.top, 12)
                    .padding(.horizontal, 14)
            }

            // Overlaid Header: Title, Subtitle & Interactive Pills
            VStack(alignment: .leading, spacing: 8) {
                Text(viewModel.trip.name)
                    .font(CadenceFonts.font(size: 22, weight: .bold, voice: .rounded, relativeTo: .title2))
                    .tracking(-0.45)
                    .foregroundStyle(CadenceColors.ink)
                    .fixedSize(horizontal: false, vertical: true)

                Text(routeSubtitle)
                    .font(CadenceFonts.font(size: 12.5, weight: .regular, voice: .sharp, relativeTo: .caption))
                    .foregroundStyle(CadenceColors.inkSecondary)
                    .lineLimit(2)

                // Stacked Interactive Status Pills (Exact Web Mobile Pattern)
                VStack(alignment: .leading, spacing: 7) {
                    // Pacing Strategy Pill (tap to toggle Speed vs Steady Effort)
                    Button {
                        Task { @MainActor in CadenceHaptics.selection() }
                        let nextMode = viewModel.trip.route.pacingMode == "effort" ? "speed" : "effort"
                        viewModel.setPacingMode(nextMode)
                    } label: {
                        let label = viewModel.trip.route.pacingMode == "effort"
                            ? (isFr ? "Allure à l'effort" : "Steady effort pacing")
                            : (isFr ? "Allure Gran Fondo" : "Gran Fondo pacing")
                        CadenceBadge(label, theme: .emerald, systemImage: "figure.outdoor.cycle", size: .md)
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())

                    // Finish Target Pill
                    CadenceBadge(
                        isFr
                            ? "Arrivée : \(viewModel.trip.route.destination ?? viewModel.trip.name) à \(timeline.gateArrivalTime)"
                            : "Finish: \(viewModel.trip.route.destination ?? viewModel.trip.name) at \(timeline.gateArrivalTime)",
                        theme: .rose,
                        systemImage: "mappin.and.ellipse",
                        size: .md
                    )

                    // Cargo Weight + Archetype Adjustable Pills Row
                    HStack(spacing: 8) {
                        Button {
                            showCargoPopover = true
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "backpack.fill")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(CadenceColors.inkSecondary)
                                Text(String(format: "%.1f kg", cargoKg))
                                    .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                                    .monospacedDigit()
                                    .foregroundStyle(CadenceColors.ink)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .foregroundStyle(CadenceColors.inkMuted)
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(CadenceColors.pod)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())
                        .popover(isPresented: $showCargoPopover) {
                            cargoEditorPopover
                                .presentationCompactAdaptation(.popover)
                        }

                        Button {
                            showArchetypePopover = true
                        } label: {
                            HStack(spacing: 5) {
                                Text(brief.archetypeLabel.uppercased())
                                    .font(CadenceFonts.font(size: 11.5, weight: .semibold, voice: .rounded, relativeTo: .caption))
                                    .tracking(0.3)
                                    .foregroundStyle(yellowVest.primary)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .foregroundStyle(yellowVest.primary.opacity(0.75))
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(yellowVest.surface)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())
                        .popover(isPresented: $showArchetypePopover) {
                            archetypeEditorPopover
                                .presentationCompactAdaptation(.popover)
                        }
                    }
                }
                .padding(.top, 2)
            }
            .padding(.horizontal, 16)
            .padding(.top, -10)
            .padding(.bottom, 12)

            // 2. Exact 1 Full-Width + 2x2 Bento KPI Pods (Matches Web Mobile Image 3!)
            VStack(spacing: 10) {
                // Full-Width Yellow-Vest Hero "Leave by" Pod
                Button {
                    showTimePopover = true
                } label: {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 6) {
                            BeaconDot(tone: .green, size: 6)
                            Text(isFr ? "Départ" : "Leave by")
                                .font(CadenceFonts.font(size: 12.5, weight: .medium, voice: .rounded, relativeTo: .caption))
                                .foregroundStyle(yellowVest.primary)
                            Spacer()
                            Image(systemName: "chevron.up.circle.fill")
                                .font(.system(size: 13))
                                .foregroundStyle(yellowVest.primary.opacity(0.45))
                            Image(systemName: "clock")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(yellowVest.primary.opacity(0.75))
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text(timeline.hardDepartureTime)
                                .font(CadenceFonts.font(size: 24, weight: .bold, voice: .rounded, relativeTo: .title2))
                                .monospacedDigit()
                                .tracking(-0.4)
                                .foregroundStyle(CadenceColors.ink)
                            Text("\(timeline.gateArrivalTime) \(isFr ? "arrivée" : "finish")")
                                .font(CadenceFonts.font(size: 12, weight: .medium, voice: .rounded, relativeTo: .caption))
                                .monospacedDigit()
                                .foregroundStyle(yellowVest.primary)
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(yellowVest.surface)
                    .clipShape(RoundedRectangle(cornerRadius: CadenceGeometry.podRadius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: CadenceGeometry.podRadius, style: .continuous)
                            .strokeBorder(yellowVest.selectedRing, lineWidth: 1.5)
                    )
                }
                .buttonStyle(CadencePressScaleButtonStyle())
                .popover(isPresented: $showTimePopover) {
                    timeEditorPopover
                        .presentationCompactAdaptation(.popover)
                }

                // 2x2 Bento KPI Grid
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    // 1. Route Distance
                    bentoKpiPod(
                        label: isFr ? "Distance" : "Route distance",
                        icon: "map.fill",
                        iconColor: CadenceChipTokens.tokens(for: LayeredTokenTheme.rose).primary,
                        value: String(format: "%.1f", viewModel.trip.route.distanceKm),
                        unit: "km",
                        subtitle: routeOriginDestSubtitle
                    )

                    // 2. Saddle Time (Tap to adjust Pace)
                    Button {
                        showPacePopover = true
                    } label: {
                        let totalWithStops = formatHoursMinutes(physics.movingTimeSeconds + Double(totalStopsMin * 60))
                        let stopLine = totalStopsMin > 0
                            ? "+\(totalStopsMin) min → \(totalWithStops)"
                            : String(format: "%.1f km/h · %@", physics.effectiveSpeedKmH, isFr ? "Allure" : "Pace")
                        bentoKpiPod(
                            label: isFr ? "En selle" : "Saddle time",
                            icon: "timer",
                            iconColor: CadenceChipTokens.tokens(for: LayeredTokenTheme.emerald).primary,
                            value: formatHoursMinutes(physics.movingTimeSeconds),
                            unit: nil,
                            subtitle: stopLine,
                            subtitleColor: totalStopsMin > 0 ? CadenceChipTokens.tokens(for: LayeredTokenTheme.emerald).primary : CadenceColors.inkSecondary
                        )
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                    .popover(isPresented: $showPacePopover) {
                        paceEditorPopover
                            .presentationCompactAdaptation(.popover)
                    }

                    // 3. Energy Burn / Fuel
                    bentoKpiPod(
                        label: isFr ? "Énergie" : "Energy burn",
                        icon: "flame.fill",
                        iconColor: CadenceChipTokens.tokens(for: LayeredTokenTheme.orange).primary,
                        value: formatNumber(Int(physics.totalKcalBurn.rounded())),
                        unit: "kcal",
                        subtitle: "\(brief.carbsPerHr) g/h \(isFr ? "glucides" : "carbs")"
                    )

                    // 4. Elevation Gain + Inline Surface Mix Bar (Tap toggles Elevation Strip)
                    Button {
                        Task { @MainActor in CadenceHaptics.selection() }
                        withAnimation(CadenceMotion.snappySpring) {
                            viewModel.showElevationStrip.toggle()
                        }
                    } label: {
                        ConcentricPod(padding: 12) {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 4) {
                                    Text(isFr ? "Dénivelé" : "Elevation gain")
                                        .font(CadenceFonts.font(size: 12, weight: .medium, voice: .rounded, relativeTo: .caption))
                                        .foregroundStyle(CadenceColors.inkMuted)
                                        .lineLimit(1)
                                    Spacer(minLength: 2)
                                    Image(systemName: "mountain.2.fill")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(CadenceChipTokens.tokens(for: LayeredTokenTheme.amber).primary)
                                }

                                HStack(alignment: .firstTextBaseline, spacing: 3) {
                                    Text("+\(elevGain)")
                                        .font(CadenceFonts.font(size: 21, weight: .bold, voice: .rounded, relativeTo: .title3))
                                        .monospacedDigit()
                                        .tracking(-0.35)
                                        .foregroundStyle(CadenceColors.ink)
                                    Text("m")
                                        .font(CadenceFonts.font(size: 12, weight: .medium, voice: .rounded, relativeTo: .caption))
                                        .foregroundStyle(CadenceColors.inkMuted)
                                }

                                // Multi-color paved / gravel / singletrack mini bar
                                GeometryReader { barGeo in
                                    let w = barGeo.size.width
                                    let pavedW = w * CGFloat(max(0, min(100, surface.pavedPct))) / 100.0
                                    let gravelW = w * CGFloat(max(0, min(100, surface.gravelPct))) / 100.0
                                    let singleW = max(0, w - pavedW - gravelW)
                                    HStack(spacing: 1.5) {
                                        if pavedW > 1 {
                                            RoundedRectangle(cornerRadius: 3)
                                                .fill(CadenceColors.hex("#0284C7"))
                                                .frame(width: pavedW)
                                        }
                                        if gravelW > 1 {
                                            RoundedRectangle(cornerRadius: 3)
                                                .fill(CadenceColors.hex("#D97706"))
                                                .frame(width: gravelW)
                                        }
                                        if singleW > 1 {
                                            RoundedRectangle(cornerRadius: 3)
                                                .fill(CadenceColors.hex("#E11D48"))
                                                .frame(width: singleW)
                                        }
                                    }
                                }
                                .frame(height: 5)

                                Text("\(pavedPct)% \(isFr ? "bitume" : "paved") · \(unpavedPct)% \(isFr ? "chemins" : "unpaved")")
                                    .font(CadenceFonts.font(size: 10.5, weight: .medium, voice: .sharp, relativeTo: .caption2))
                                    .foregroundStyle(CadenceColors.inkSecondary)
                                    .lineLimit(2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                }

                // Expandable Interactive Elevation Profile Scrub Strip
                CadenceCollapsible(isOpen: viewModel.showElevationStrip) {
                    if let profile = viewModel.trip.route.elevationProfile, !profile.isEmpty {
                        let minEle = Int((profile.map(\.eleM).min() ?? 0).rounded())
                        let maxEle = Int((profile.map(\.eleM).max() ?? 0).rounded())
                        let totalKm = Int(viewModel.trip.route.distanceKm.rounded())

                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(isFr ? "PROFIL D'ALTITUDE" : "ELEVATION PROFILE")
                                    .cadenceFont(.eyebrow)
                                    .foregroundStyle(CadenceColors.inkMuted)
                                Spacer()
                                Text("\(minEle) – \(maxEle) m")
                                    .font(CadenceFonts.font(size: 11, weight: .semibold, voice: .rounded, relativeTo: .caption2))
                                    .monospacedDigit()
                                    .foregroundStyle(CadenceColors.inkMuted)
                            }

                            ElevationTerrainStripView(
                                profile: profile,
                                totalDistanceKm: viewModel.trip.route.distanceKm,
                                compact: true,
                                scrubDistanceKm: viewModel.scrubDistanceKm,
                                onScrubDistanceKm: { km in
                                    viewModel.scrubDistanceKm = km
                                }
                            )

                            HStack {
                                Text("0 km")
                                Spacer()
                                Text("\(totalKm / 2) km")
                                Spacer()
                                Text("\(totalKm) km")
                            }
                            .font(CadenceFonts.font(size: 10.5, weight: .medium, voice: .rounded, relativeTo: .caption2))
                            .monospacedDigit()
                            .foregroundStyle(CadenceColors.inkMuted)
                            .padding(.horizontal, 4)
                        }
                        .padding(.top, 4)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 16)
        }
        .background(CadenceColors.card)
        .clipShape(RoundedRectangle(cornerRadius: CadenceGeometry.cardRadius, style: .continuous))
        .fullScreenCover(isPresented: $showFullscreenMap) {
            ZStack(alignment: .topTrailing) {
                CadenceMapView(
                    state: viewModel.mapRenderState(for: mapTheme),
                    onSelectAmenity: { viewModel.selectedAmenityId = $0 }
                )
                .ignoresSafeArea()

                Button {
                    showFullscreenMap = false
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(CadenceColors.ink)
                        .frame(width: 44, height: 44)
                        .background(CadenceColors.card.opacity(0.92))
                        .clipShape(Circle())
                }
                .padding(16)
            }
        }
    }

    // MARK: - Unified 6-Icon Floating Pill Toolbar (Matches Web Mobile Image 3!)

    private var floatingHeroToolbar: some View {
        HStack(spacing: 4) {
            toolbarIconButton(systemImage: "arrow.left.arrow.right", label: isFr ? "Inverser la boucle" : "Flip loop") {
                viewModel.flipLoopDirection()
            }

            toolbarIconButton(systemImage: "bicycle", label: isFr ? "Mon vélo" : "Your bike") {
                appState.activeSheet = .garage
            }

            toolbarIconButton(
                systemImage: viewModel.showAllMapPOIs ? "mappin.and.ellipse" : "mappin",
                label: isFr ? "Afficher les arrêts" : "Toggle stops",
                isHighlighted: viewModel.showAllMapPOIs
            ) {
                viewModel.showAllMapPOIs.toggle()
            }

            toolbarIconButton(
                systemImage: viewModel.showElevationStrip ? "chart.line.uptrend.xyaxis" : "play",
                label: isFr ? "Profil d'altitude" : "Elevation profile",
                isHighlighted: viewModel.showElevationStrip
            ) {
                withAnimation(CadenceMotion.snappySpring) {
                    viewModel.showElevationStrip.toggle()
                }
            }

            toolbarIconButton(
                systemImage: viewModel.offlineResult != nil ? "checkmark.icloud.fill" : "icloud.and.arrow.down",
                label: isFr ? "Pack hors ligne" : "Offline map",
                tint: viewModel.offlineResult != nil ? CadenceColors.beaconGreen : nil
            ) {
                Task { await viewModel.downloadOfflinePack() }
            }

            toolbarIconButton(systemImage: "square.and.arrow.up", label: isFr ? "Partager" : "Share") {
                viewModel.showPartnerSync.toggle()
                Task { _ = await viewModel.createPartnerShareLink() }
            }

            toolbarIconButton(systemImage: "arrow.up.left.and.arrow.down.right", label: isFr ? "Plein écran" : "Fullscreen") {
                showFullscreenMap = true
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(.ultraThinMaterial)
        .background(CadenceColors.card.opacity(0.86))
        .clipShape(Capsule())
        .shadow(color: Color.black.opacity(0.08), radius: 10, x: 0, y: 4)
    }

    private func toolbarIconButton(
        systemImage: String,
        label: String,
        isHighlighted: Bool = false,
        tint: Color? = nil,
        action: @escaping () -> Void
    ) -> some View {
        let yellowVest = CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest)
        return Button {
            Task { @MainActor in CadenceHaptics.selection() }
            action()
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(tint ?? (isHighlighted ? yellowVest.primary : CadenceColors.ink))
                .frame(width: 36, height: 36)
                .background(isHighlighted ? yellowVest.surface : .clear)
                .clipShape(Circle())
        }
        .buttonStyle(CadencePressScaleButtonStyle())
        .accessibilityLabel(label)
    }

    // MARK: - Bento Pod & Helpers

    private func bentoKpiPod(
        label: String,
        icon: String,
        iconColor: Color,
        value: String,
        unit: String?,
        subtitle: String,
        subtitleColor: Color = CadenceColors.inkSecondary
    ) -> some View {
        ConcentricPod(padding: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 4) {
                    Text(label)
                        .font(CadenceFonts.font(size: 12, weight: .medium, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(CadenceColors.inkMuted)
                        .lineLimit(1)
                    Spacer(minLength: 2)
                    Image(systemName: icon)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(iconColor)
                }

                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(value)
                        .font(CadenceFonts.font(size: 21, weight: .bold, voice: .rounded, relativeTo: .title3))
                        .monospacedDigit()
                        .tracking(-0.35)
                        .foregroundStyle(CadenceColors.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    if let unit {
                        Text(unit)
                            .font(CadenceFonts.font(size: 12, weight: .medium, voice: .rounded, relativeTo: .caption))
                            .foregroundStyle(CadenceColors.inkMuted)
                    }
                }

                Text(subtitle)
                    .font(CadenceFonts.font(size: 11, weight: .medium, voice: .sharp, relativeTo: .caption2))
                    .foregroundStyle(subtitleColor)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var routeSubtitle: String {
        let distStr = String(format: "%.1f km", viewModel.trip.route.distanceKm)
        if let gpx = viewModel.trip.route.gpxFileName, !gpx.isEmpty {
            return isFr ? "Trace GPS (\(gpx)) · \(distStr)" : "Imported GPS route (\(gpx)) · \(distStr)"
        }
        if !viewModel.trip.description.isEmpty {
            return viewModel.trip.description
        }
        return distStr
    }

    private var routeOriginDestSubtitle: String {
        let o = (viewModel.trip.route.origin ?? "").trimmingCharacters(in: .whitespaces)
        let d = (viewModel.trip.route.destination ?? "").trimmingCharacters(in: .whitespaces)
        if !o.isEmpty && !d.isEmpty && o != d { return "\(o) → \(d)" }
        if !o.isEmpty { return o }
        return viewModel.trip.name
    }

    private func formatHoursMinutes(_ seconds: Double) -> String {
        let totalMin = max(1, Int((seconds / 60.0).rounded()))
        return String(format: "%02d:%02d", totalMin / 60, totalMin % 60)
    }

    private func formatNumber(_ value: Int) -> String {
        let fmt = NumberFormatter()
        fmt.numberStyle = .decimal
        return fmt.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    // MARK: - Inline Popovers

    private var paceEditorPopover: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(isFr ? "Allure cible" : "Target speed")
                .cadenceFont(.sectionHeading)
            Text(String(format: "%.1f km/h · %d W (%@)", viewModel.trip.route.targetSpeedKmH, Int(viewModel.physics.legWatts.rounded()), viewModel.physics.powerZone))
                .cadenceFont(.caption, voice: .rounded)
                .foregroundStyle(CadenceColors.inkSecondary)
            PelotonSlider(
                value: Binding(
                    get: { viewModel.trip.route.targetSpeedKmH },
                    set: { viewModel.updateTargetSpeed($0) }
                ),
                in: 14...42,
                step: 0.5,
                label: "Target speed"
            )
            .frame(width: 240)
        }
        .padding(16)
    }

    private var timeEditorPopover: some View {
        let presets = ["06:30", "07:00", "07:30", "08:00", "08:30", "09:00", "10:00", "17:30", "19:30"]
        return VStack(alignment: .leading, spacing: 10) {
            Text(isFr ? "Heure de départ" : "Departure time")
                .cadenceFont(.sectionHeading)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 70), spacing: 8)], spacing: 8) {
                ForEach(presets, id: \.self) { hhmm in
                    CadenceChip(hhmm, theme: .yellowVest, isSelected: viewModel.trip.departureTime == hhmm) {
                        viewModel.updateDepartureTime(hhmm)
                        showTimePopover = false
                    }
                }
            }
            .frame(width: 240)
        }
        .padding(16)
    }

    private var cargoEditorPopover: some View {
        let current = viewModel.trip.physics.luggageWeightKg ?? viewModel.trip.physics.gearWeightKg
        return VStack(alignment: .leading, spacing: 10) {
            Text(isFr ? "Bagages & sac" : "Cargo & bags")
                .cadenceFont(.sectionHeading)
            Text(String(format: "%.1f kg", current))
                .cadenceFont(.caption, voice: .rounded)
                .foregroundStyle(CadenceColors.inkSecondary)
            PelotonSlider(
                value: Binding(
                    get: { viewModel.trip.physics.luggageWeightKg ?? viewModel.trip.physics.gearWeightKg },
                    set: { viewModel.updateGearWeightKg($0) }
                ),
                in: 0...18,
                step: 0.5,
                label: "Cargo weight"
            )
            .frame(width: 240)
        }
        .padding(16)
    }

    private var archetypeEditorPopover: some View {
        let options: [(tag: String, label: String)] = [
            ("ESCAPADE", isFr ? "Escapade" : "Escapade"),
            ("SPORT", isFr ? "Sportive" : "Sport"),
            ("COMMUTE", isFr ? "Vélotaf" : "Commute"),
            ("BIKEPACKING", "Bikepacking"),
        ]
        return VStack(alignment: .leading, spacing: 10) {
            Text(isFr ? "Style de sortie" : "Ride style")
                .cadenceFont(.sectionHeading)
            VStack(spacing: 6) {
                ForEach(options, id: \.tag) { opt in
                    CadenceChip(opt.label, theme: .yellowVest, isSelected: viewModel.trip.tag.uppercased() == opt.tag) {
                        viewModel.updateTripArchetype(opt.tag)
                        showArchetypePopover = false
                    }
                }
            }
            .frame(width: 200)
        }
        .padding(16)
    }
}
