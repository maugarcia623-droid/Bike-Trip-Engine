import SwiftUI
import CadenceCore
import CadenceMap
import CadenceDesignSystem

public struct HeroMapCardView: View {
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

        ZStack(alignment: .top) {
            // 1. Full-Bleed Map Backdrop + Exact 5-Stop Web Dissolve Gradient (HeroRouteCard.tsx:1460)
            ZStack {
                CadenceMapView(
                    state: viewModel.mapRenderState(for: mapTheme),
                    edgePadding: UIEdgeInsets(top: 66, left: 28, bottom: 185, right: 28),
                    showsMapChrome: false,
                    isInteractive: false,
                    onSelectAmenity: { amenityId in
                        viewModel.selectedAmenityId = amenityId
                        if amenityId != nil {
                            viewModel.selectedTab = .fuel
                        }
                    }
                )

                LinearGradient(
                    stops: [
                        .init(color: CadenceColors.card.opacity(0.0), location: 0.0),
                        .init(color: CadenceColors.card.opacity(0.0), location: 0.35),
                        .init(color: CadenceColors.card.opacity(0.45), location: 0.50),
                        .init(color: CadenceColors.card.opacity(colorScheme == .dark ? 0.90 : 0.92), location: 0.70),
                        .init(color: CadenceColors.card, location: 1.0),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .allowsHitTesting(false)
            }
            .frame(height: 440)

            VStack(alignment: .leading, spacing: 0) {
                // Compact 3-icon Standard Liquid Glass Map Ribbon tucked in top-right
                HStack {
                    Spacer(minLength: 0)
                    floatingHeroToolbar(isFullscreen: false)
                }
                .padding(.top, 12)
                .padding(.horizontal, 14)

                Spacer().frame(height: 175)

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
                        CadenceBadge(label, theme: .emerald, icon: .bikeFast, size: .md)
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())

                    // Finish Target Pill (Destination truncates cleanly, time never cuts off)
                    let rawDest = (viewModel.trip.route.destination ?? viewModel.trip.name)
                        .replacingOccurrences(of: " (Finish)", with: "")
                        .replacingOccurrences(of: " (Start)", with: "")
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    let finishTokens = CadenceChipTokens.tokens(for: LayeredTokenTheme.rose)
                    HStack(spacing: 5) {
                        CadenceKeylineIcon(.mapPin, size: 12)
                            .foregroundStyle(finishTokens.primary)
                        Text(rawDest.isEmpty ? viewModel.trip.name : rawDest)
                            .lineLimit(1)
                            .truncationMode(.tail)
                        Text("· \(timeline.gateArrivalTime)")
                            .monospacedDigit()
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                    .foregroundStyle(finishTokens.primary)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(finishTokens.surface)
                    .clipShape(Capsule())

                    // Cargo Weight + Archetype Adjustable Pills Row
                    HStack(spacing: 8) {
                        Button {
                            showCargoPopover = true
                        } label: {
                            HStack(spacing: 5) {
                                CadenceKeylineIcon(.luggage, size: 13)
                                    .foregroundStyle(CadenceColors.inkSecondary)
                                Text(String(format: "%.1f kg", cargoKg))
                                    .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption, tabular: true))
                                    .foregroundStyle(CadenceColors.ink)
                                CadenceKeylineIcon(.chevronDown, size: 12)
                                    .foregroundStyle(CadenceColors.inkMuted)
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(CadenceColors.pod)
                            .clipShape(Capsule())
                            .overlay(Capsule().strokeBorder(CadenceColors.hairlineSubtle, lineWidth: 1))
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
                            Text(
                                viewModel.isArriveAtMode
                                    ? (isFr ? "Départ au plus tard" : "Leave by")
                                    : (isFr ? "Départ prévu" : "Depart at")
                            )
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
                            Text(
                                viewModel.sectorForecast?.conditionsSummary != nil
                                    ? (isFr ? "Fin est. \(timeline.gateArrivalTime)" : "Est. \(timeline.gateArrivalTime) finish")
                                    : "\(timeline.gateArrivalTime) \(isFr ? "arrivée" : "finish")"
                            )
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

                // 2x2 Bento KPI Grid (Equal-height rows)
                VStack(spacing: 10) {
                    HStack(alignment: .top, spacing: 10) {
                        // 1. Route Distance
                        bentoKpiPod(
                            label: isFr ? "Distance" : "Route distance",
                            icon: .map,
                            iconColor: CadenceChipTokens.tokens(for: LayeredTokenTheme.rose).primary,
                            value: String(format: "%.1f", viewModel.trip.route.distanceKm),
                            unit: "km",
                            subtitle: routeOriginDestSubtitle
                        )

                        // 2. Saddle Time (Tap to adjust Pace)
                        Button {
                            showPacePopover = true
                        } label: {
                            let condSummary = viewModel.hasFreshSectorConditions ? viewModel.sectorForecast?.conditionsSummary : nil
                            let totalWithStops = formatHoursMinutes(physics.movingTimeSeconds + Double(totalStopsMin * 60))
                            let hasWindDelta = condSummary.map { abs($0.netTimeDeltaMin) >= 4 } ?? false
                            let stopLine: String = {
                                if let s = condSummary, hasWindDelta {
                                    let sign = s.netTimeDeltaMin > 0 ? "+" : ""
                                    return isFr
                                        ? "\(sign)\(s.netTimeDeltaMin) min vent & relief · est."
                                        : "\(sign)\(s.netTimeDeltaMin) min wind & hills · est."
                                }
                                if totalStopsMin > 0 {
                                    return "+\(totalStopsMin) min → \(totalWithStops)"
                                }
                                return String(
                                    format: "~%.1f km/h · %@",
                                    physics.effectiveSpeedKmH,
                                    condSummary != nil ? (isFr ? "Est." : "Est.") : (isFr ? "Allure" : "Pace")
                                )
                            }()
                            bentoKpiPod(
                                label: condSummary != nil
                                    ? (isFr ? "En selle (est.)" : "Saddle time (est.)")
                                    : (isFr ? "En selle" : "Saddle time"),
                                icon: .timer,
                                iconColor: CadenceChipTokens.tokens(for: LayeredTokenTheme.emerald).primary,
                                value: (condSummary != nil ? "~" : "") + formatHoursMinutes(physics.movingTimeSeconds),
                                unit: nil,
                                subtitle: stopLine,
                                subtitleColor: (condSummary?.netTimeDeltaMin ?? 0) >= 6
                                    ? CadenceChipTokens.tokens(for: LayeredTokenTheme.amber).primary
                                    : (totalStopsMin > 0 ? CadenceChipTokens.tokens(for: LayeredTokenTheme.emerald).primary : CadenceColors.inkSecondary)
                            )
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())
                        .popover(isPresented: $showPacePopover) {
                            paceEditorPopover
                                .presentationCompactAdaptation(.popover)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)

                    HStack(alignment: .top, spacing: 10) {
                        // 3. Energy Burn / Fuel
                        bentoKpiPod(
                            label: isFr ? "Énergie" : "Energy burn",
                            icon: .flame,
                            iconColor: CadenceChipTokens.tokens(for: LayeredTokenTheme.orange).primary,
                            value: formatNumber(Int(physics.totalKcalBurn.rounded())),
                            unit: "kcal",
                            subtitle: "\(brief.carbsPerHr) g/h \(isFr ? "glucides" : "carbs")"
                        )

                        // 4. Elevation Gain + Inline Surface Mix Bar (Tap toggles Elevation Strip)
                        Button {
                            Task { @MainActor in CadenceHaptics.selection() }
                            withAnimation(CadenceMotion.standardSpring) {
                                viewModel.showElevationStrip.toggle()
                            }
                        } label: {
                            ConcentricPod(padding: 12) {
                                VStack(alignment: .leading, spacing: 0) {
                                    HStack(spacing: 4) {
                                        Text(isFr ? "Dénivelé" : "Elevation gain")
                                            .font(CadenceFonts.font(size: 12, weight: .medium, voice: .rounded, relativeTo: .caption))
                                            .foregroundStyle(CadenceColors.inkMuted)
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.8)
                                        Spacer(minLength: 2)
                                        CadenceKeylineIcon(.mountains, size: 13)
                                            .foregroundStyle(CadenceChipTokens.tokens(for: LayeredTokenTheme.amber).primary)
                                    }

                                    Spacer(minLength: 4)

                                    VStack(alignment: .leading, spacing: 5) {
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
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.75)
                                    }
                                }
                                .frame(maxWidth: .infinity, minHeight: 76, maxHeight: 76, alignment: .topLeading)
                            }
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }

                // Expandable Interactive Elevation Profile Scrub Strip
                if viewModel.showElevationStrip {
                    CadenceCollapsible(isOpen: true) {
                    if let profile = viewModel.trip.route.elevationProfile, !profile.isEmpty {
                        let minEle = Int((profile.map(\.eleM).min() ?? 0).rounded())
                        let maxEle = Int((profile.map(\.eleM).max() ?? 0).rounded())
                        let totalKm = Int(viewModel.trip.route.distanceKm.rounded())

                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(
                                    (viewModel.sectorForecast?.sectors.isEmpty == false)
                                        ? (isFr ? "EFFORT & VENT SUR LE PARCOURS" : "EFFORT & WIND ALONG ROUTE")
                                        : (isFr ? "PROFIL D'ALTITUDE" : "ELEVATION PROFILE")
                                )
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
                                },
                                windSectors: viewModel.sectorForecast?.sectors ?? [],
                                lang: viewModel.lang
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
            }
            .padding(.horizontal, CadenceGeometry.cardPadding)
            .padding(.bottom, CadenceGeometry.cardPadding)
            }
        }
        .background(CadenceColors.card)
        .clipShape(RoundedRectangle(cornerRadius: CadenceGeometry.cardRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CadenceGeometry.cardRadius, style: .continuous)
                .strokeBorder(CadenceColors.hairline, lineWidth: 1)
        )
        .fullScreenCover(isPresented: $showFullscreenMap) {
            ZStack {
                CadenceMapView(
                    state: viewModel.mapRenderState(for: mapTheme),
                    onSelectAmenity: { amenityId in
                        viewModel.selectedAmenityId = amenityId
                        if amenityId != nil {
                            showFullscreenMap = false
                            viewModel.selectedTab = .fuel
                        }
                    }
                )
                .ignoresSafeArea()

                fullscreenMapOverlayControls
            }
        }
    }

    // MARK: - Compact 3-Icon Liquid Glass Map Ribbon (Show Stops · Offline Map · Fullscreen)

    private func floatingHeroToolbar(isFullscreen: Bool) -> some View {
        let stopsActive = viewModel.showAllMapPOIs
        let isOfflineSaved = viewModel.offlineResult != nil
        let isDownloading = viewModel.isDownloadingOffline

        return HStack(spacing: 2) {
            // 1. Show / Hide Stops on Map
            toolbarIconButton(
                icon: .mapPin,
                label: stopsActive
                    ? (isFr ? "Masquer tous les arrêts" : "Hide all stops")
                    : (isFr ? "Afficher tous les arrêts" : "Show all stops"),
                isActive: stopsActive
            ) {
                viewModel.showAllMapPOIs.toggle()
            }

            // 2. Save Offline Map Pack
            toolbarOfflineButton(
                isDownloading: isDownloading,
                isSaved: isOfflineSaved
            ) {
                Task { await viewModel.downloadOfflinePack(theme: mapTheme) }
            }

            // 3. Fullscreen Map / Close Fullscreen
            toolbarIconButton(
                icon: isFullscreen ? .x : .maximize2,
                label: isFullscreen
                    ? (isFr ? "Quitter le plein écran" : "Exit fullscreen")
                    : (isFr ? "Carte en plein écran" : "Fullscreen map")
            ) {
                showFullscreenMap = !isFullscreen
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .cadenceLiquidGlass(in: Capsule())
    }

    private var fullscreenMapOverlayControls: some View {
        CadenceGlassContainer {
            VStack {
                HStack {
                    Spacer(minLength: 0)
                    floatingHeroToolbar(isFullscreen: true)
                }
                Spacer()
                HStack {
                    Spacer(minLength: 0)
                    fullscreenRecenterButton
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
    }

    private var fullscreenRecenterButton: some View {
        Button {
            Task { @MainActor in CadenceHaptics.selection() }
            viewModel.cameraFitToken += 1
        } label: {
            CadenceKeylineIcon(.compass, size: 17)
                .foregroundStyle(.primary)
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(CadencePressScaleButtonStyle())
        .cadenceLiquidGlass(in: Circle())
        .accessibilityLabel(isFr ? "Recentrer sur l'itinéraire" : "Recenter on route")
    }

    private func toolbarIconButton(
        icon: CadenceIconName,
        label: String,
        isActive: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            Task { @MainActor in CadenceHaptics.selection() }
            action()
        } label: {
            CadenceKeylineIcon(icon, size: 15)
                .foregroundStyle(isActive ? AnyShapeStyle(.primary) : AnyShapeStyle(.primary.opacity(0.78)))
                .frame(width: 36, height: 36)
                .background(
                    Circle()
                        .fill(isActive ? Color.primary.opacity(0.14) : Color.clear)
                )
                .contentShape(Circle())
        }
        .buttonStyle(CadencePressScaleButtonStyle())
        .accessibilityLabel(label)
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }

    private func toolbarOfflineButton(
        isDownloading: Bool,
        isSaved: Bool,
        action: @escaping () -> Void
    ) -> some View {
        let label: String = {
            if isDownloading {
                return isFr ? "Téléchargement hors ligne..." : "Saving offline map..."
            }
            if isSaved {
                return isFr ? "Carte hors ligne prête" : "Offline map saved"
            }
            return isFr ? "Télécharger la carte hors ligne" : "Save map offline"
        }()

        return Button {
            Task { @MainActor in CadenceHaptics.selection() }
            action()
        } label: {
            Group {
                if isDownloading {
                    ProgressView()
                        .controlSize(.mini)
                        .tint(.primary)
                } else {
                    CadenceKeylineIcon(isSaved ? .cloudCheck : .cloudDownload, size: 15)
                        .foregroundStyle(isSaved ? AnyShapeStyle(.primary) : AnyShapeStyle(.primary.opacity(0.78)))
                }
            }
            .frame(width: 36, height: 36)
            .background(
                Circle()
                    .fill(isSaved && !isDownloading ? Color.primary.opacity(0.14) : Color.clear)
            )
            .contentShape(Circle())
        }
        .buttonStyle(CadencePressScaleButtonStyle())
        .disabled(isDownloading)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isSaved ? .isSelected : [])
    }

    // MARK: - Bento Pod & Helpers

    private func bentoKpiPod(
        label: String,
        icon: CadenceIconName,
        iconColor: Color,
        value: String,
        unit: String?,
        subtitle: String,
        subtitleColor: Color = CadenceColors.inkSecondary
    ) -> some View {
        ConcentricPod(padding: 12) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 4) {
                    Text(label)
                        .font(CadenceFonts.font(size: 12, weight: .medium, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(CadenceColors.inkMuted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 2)
                    CadenceKeylineIcon(icon, size: 13)
                        .foregroundStyle(iconColor)
                }

                Spacer(minLength: 4)

                VStack(alignment: .leading, spacing: 4) {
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
                        .monospacedDigit()
                        .foregroundStyle(subtitleColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 76, maxHeight: 76, alignment: .topLeading)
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
        let isEffort = viewModel.trip.route.pacingMode == "effort"
        let ftpWatts = max(80.0, viewModel.physics.ftpWatts)
        let currentWatts = max(60.0, viewModel.trip.route.targetEffortWatts ?? viewModel.basePhysics.baselineLegWatts.rounded())
        let currentFtpPct = Int(((currentWatts / ftpWatts) * 100.0).rounded())
        let yellowVest = CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest)
        let emerald = CadenceChipTokens.tokens(for: LayeredTokenTheme.emerald)

        return VStack(alignment: .leading, spacing: 12) {
            // Mode Switcher: Target Speed vs. Steady Effort (1:1 with web HeroRouteCard.tsx)
            HStack(spacing: 4) {
                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    viewModel.setPacingMode("speed")
                } label: {
                    Text(isFr ? "Allure fixe" : "Hold speed")
                        .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(!isEffort ? emerald.primary : CadenceColors.inkSecondary)
                        .frame(maxWidth: .infinity, minHeight: 32)
                        .background(!isEffort ? emerald.surface : .clear)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)

                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    viewModel.setPacingMode("effort")
                } label: {
                    Text(isFr ? "Effort constant" : "Steady effort")
                        .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(isEffort ? yellowVest.primary : CadenceColors.inkSecondary)
                        .frame(maxWidth: .infinity, minHeight: 32)
                        .background(isEffort ? yellowVest.surface : .clear)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(3)
            .background(CadenceColors.pod)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            if isEffort {
                // Effort Mode: Watts + % FTP slider & nudges
                HStack(alignment: .firstTextBaseline) {
                    Text("\(Int(currentWatts.rounded())) W")
                        .font(CadenceFonts.font(size: 18, weight: .bold, voice: .rounded, relativeTo: .headline))
                        .monospacedDigit()
                        .foregroundStyle(CadenceColors.ink)
                    Text("(\(currentFtpPct)% FTP)")
                        .cadenceFont(.caption, voice: .rounded)
                        .foregroundStyle(CadenceColors.inkSecondary)
                    Spacer()
                    Text(String(format: "→ %.1f km/h · %@", viewModel.physics.effectiveSpeedKmH, viewModel.physics.powerZone))
                        .cadenceFont(.caption, voice: .rounded)
                        .monospacedDigit()
                        .foregroundStyle(CadenceColors.inkSecondary)
                }

                PelotonSlider(
                    value: Binding(
                        get: { min(450, max(80, currentWatts)) },
                        set: { viewModel.updateTargetEffortWatts($0) }
                    ),
                    in: 80...450,
                    step: 5,
                    label: "Target effort watts"
                )

                // Quick % FTP Presets
                HStack(spacing: 6) {
                    ForEach([65, 75, 85, 95], id: \.self) { pct in
                        let isSelected = abs(currentFtpPct - pct) <= 1
                        Button {
                            Task { @MainActor in CadenceHaptics.selection() }
                            let targetW = max(80.0, min(450.0, ((Double(pct) / 100.0) * ftpWatts).rounded()))
                            viewModel.updateTargetEffortWatts(targetW)
                        } label: {
                            Text("\(pct)%")
                                .font(CadenceFonts.font(size: 11.5, weight: .semibold, voice: .rounded, relativeTo: .caption2))
                                .monospacedDigit()
                                .foregroundStyle(isSelected ? yellowVest.primary : CadenceColors.inkSecondary)
                                .frame(maxWidth: .infinity, minHeight: 30)
                                .background(isSelected ? yellowVest.surface : CadenceColors.pod)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())
                    }
                }

                // Watt Nudges
                HStack(spacing: 6) {
                    ForEach([-15, -5, 5, 15], id: \.self) { dw in
                        Button {
                            Task { @MainActor in CadenceHaptics.selection() }
                            viewModel.updateTargetEffortWatts(max(80.0, min(450.0, currentWatts + Double(dw))))
                        } label: {
                            Text(dw > 0 ? "+\(dw) W" : "\(dw) W")
                                .font(CadenceFonts.font(size: 11.5, weight: .semibold, voice: .rounded, relativeTo: .caption2))
                                .monospacedDigit()
                                .foregroundStyle(CadenceColors.ink)
                                .frame(maxWidth: .infinity, minHeight: 30)
                                .background(CadenceColors.pod)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())
                    }
                }
            } else {
                // Speed Mode: km/h slider & nudges
                HStack(alignment: .firstTextBaseline) {
                    Text(String(format: "%.1f km/h", viewModel.trip.route.targetSpeedKmH))
                        .font(CadenceFonts.font(size: 18, weight: .bold, voice: .rounded, relativeTo: .headline))
                        .monospacedDigit()
                        .foregroundStyle(CadenceColors.ink)
                    Spacer()
                    Text("→ \(Int(viewModel.physics.legWatts.rounded())) W · \(viewModel.physics.powerZone)")
                        .cadenceFont(.caption, voice: .rounded)
                        .monospacedDigit()
                        .foregroundStyle(CadenceColors.inkSecondary)
                }

                PelotonSlider(
                    value: Binding(
                        get: { min(42, max(14, viewModel.trip.route.targetSpeedKmH)) },
                        set: { viewModel.updateTargetSpeed($0) }
                    ),
                    in: 14...42,
                    step: 0.5,
                    label: "Target speed"
                )

                // Speed Nudges
                HStack(spacing: 6) {
                    ForEach([-2, -1, 1, 2], id: \.self) { dv in
                        Button {
                            Task { @MainActor in CadenceHaptics.selection() }
                            let next = max(14.0, min(42.0, viewModel.trip.route.targetSpeedKmH + Double(dv)))
                            viewModel.updateTargetSpeed(next)
                        } label: {
                            Text(dv > 0 ? "+\(dv)" : "\(dv)")
                                .font(CadenceFonts.font(size: 11.5, weight: .semibold, voice: .rounded, relativeTo: .caption2))
                                .monospacedDigit()
                                .foregroundStyle(CadenceColors.ink)
                                .frame(maxWidth: .infinity, minHeight: 30)
                                .background(CadenceColors.pod)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())
                    }
                }
            }

            // Live Saddle Time & Timeline Preview
            HStack {
                Text(isFr ? "En selle · Départ" : "Saddle time · Rollout")
                    .cadenceFont(.caption, voice: .sharp)
                    .foregroundStyle(CadenceColors.inkMuted)
                Spacer()
                Text("\(formatHoursMinutes(viewModel.physics.movingTimeSeconds)) · \(viewModel.timeline.hardDepartureTime)")
                    .font(CadenceFonts.font(size: 12.5, weight: .bold, voice: .rounded, relativeTo: .caption))
                    .monospacedDigit()
                    .foregroundStyle(CadenceColors.ink)
            }
            .padding(.top, 2)
        }
        .frame(width: 272)
        .padding(16)
    }

    private var timeEditorPopover: some View {
        let isArrive = viewModel.isArriveAtMode
        let presets = isArrive
            ? ["08:00", "08:30", "09:00", "11:00", "12:00", "15:00", "17:30", "18:00", "19:30"]
            : ["06:30", "07:00", "07:30", "08:00", "08:30", "09:00", "10:00", "14:00", "17:30"]
        let currentAnchor: String = isArrive
            ? (!viewModel.trip.office.targetGateArrivalTime.isEmpty
                ? viewModel.trip.office.targetGateArrivalTime
                : viewModel.timeline.gateArrivalTime)
            : (viewModel.trip.departureTime ?? viewModel.timeline.hardDepartureTime)

        let anchorDateBinding = Binding<Date>(
            get: {
                let parts = currentAnchor.split(separator: ":").compactMap { Int($0) }
                var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
                comps.hour = parts.count >= 1 ? parts[0] : 8
                comps.minute = parts.count >= 2 ? parts[1] : 0
                return Calendar.current.date(from: comps) ?? Date()
            },
            set: { newDate in
                let comps = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                let formatted = String(format: "%02d:%02d", comps.hour ?? 8, comps.minute ?? 0)
                viewModel.updateAnchorTime(formatted)
            }
        )

        return VStack(alignment: .leading, spacing: 12) {
            // Mode Switcher: Arrive by (reverse) vs Depart at (forward)
            HStack(spacing: 4) {
                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    viewModel.setChronometryMode(arriveAt: true)
                } label: {
                    Text(isFr ? "Arrivée à" : "Arrive by")
                        .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(isArrive ? CadenceColors.ink : CadenceColors.inkSecondary)
                        .frame(maxWidth: .infinity, minHeight: 32)
                        .background(isArrive ? CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest).surface : .clear)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)

                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    viewModel.setChronometryMode(arriveAt: false)
                } label: {
                    Text(isFr ? "Départ à" : "Depart at")
                        .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(!isArrive ? CadenceColors.ink : CadenceColors.inkSecondary)
                        .frame(maxWidth: .infinity, minHeight: 32)
                        .background(!isArrive ? CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest).surface : .clear)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(3)
            .background(CadenceColors.pod)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            // Fine-tune +/- 15m + Exact Time Picker
            HStack(spacing: 8) {
                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    viewModel.nudgeAnchorTime(byMinutes: -15)
                } label: {
                    Text("-15m")
                        .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(CadenceColors.ink)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(CadenceColors.pod)
                        .clipShape(Capsule())
                }
                .buttonStyle(CadencePressScaleButtonStyle())

                Spacer()

                DatePicker(
                    "",
                    selection: anchorDateBinding,
                    displayedComponents: .hourAndMinute
                )
                .labelsHidden()

                Spacer()

                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    viewModel.nudgeAnchorTime(byMinutes: 15)
                } label: {
                    Text("+15m")
                        .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(CadenceColors.ink)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(CadenceColors.pod)
                        .clipShape(Capsule())
                }
                .buttonStyle(CadencePressScaleButtonStyle())
            }

            // Quick Presets
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 68), spacing: 8)], spacing: 8) {
                ForEach(presets, id: \.self) { hhmm in
                    CadenceChip(hhmm, theme: .yellowVest, isSelected: currentAnchor == hhmm) {
                        viewModel.updateAnchorTime(hhmm)
                        showTimePopover = false
                    }
                }
            }

            // Live Result Preview
            HStack {
                Text(
                    isArrive
                        ? (isFr ? "Départ calculé" : "Calculated rollout")
                        : (isFr ? "Arrivée estimée" : "Estimated finish")
                )
                    .cadenceFont(.caption, voice: .sharp)
                    .foregroundStyle(CadenceColors.inkMuted)
                Spacer()
                Text("\(viewModel.timeline.hardDepartureTime) → \(viewModel.timeline.gateArrivalTime)")
                    .font(CadenceFonts.font(size: 12.5, weight: .bold, voice: .rounded, relativeTo: .caption))
                    .monospacedDigit()
                    .foregroundStyle(CadenceColors.ink)
            }
            .padding(.top, 2)
        }
        .frame(width: 264)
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
