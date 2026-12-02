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

        VStack(alignment: .leading, spacing: 0) {
            // 1. Full-Bleed Top Map Canvas with Smooth Bottom Fade into Card
            ZStack(alignment: .top) {
                CadenceMapView(
                    state: viewModel.mapRenderState(for: mapTheme),
                    edgePadding: UIEdgeInsets(top: 56, left: 28, bottom: 52, right: 28),
                    onSelectAmenity: { amenityId in
                        viewModel.selectedAmenityId = amenityId
                        if amenityId != nil {
                            viewModel.selectedTab = .fuel
                        }
                    }
                )
                .frame(height: 256)

                // Soft dissolve into the white card body below
                VStack {
                    Spacer()
                    LinearGradient(
                        stops: [
                            .init(color: CadenceColors.card.opacity(0.0), location: 0.0),
                            .init(color: CadenceColors.card.opacity(0.65), location: 0.62),
                            .init(color: CadenceColors.card, location: 1.0),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 60)
                    .allowsHitTesting(false)
                }

                // Floating Top Map Controls (Left: POI Toggle · Right: Offline + Fullscreen)
                HStack(spacing: 8) {
                    poiTogglePill
                    Spacer()
                    offlinePackButton
                    Button {
                        showFullscreenMap = true
                    } label: {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(CadenceColors.ink)
                            .frame(width: 36, height: 36)
                            .background(.ultraThinMaterial)
                            .background(CadenceColors.card.opacity(0.75))
                            .clipShape(Circle())
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                    .accessibilityLabel(isFr ? "Agrandir la carte" : "Fullscreen map")
                }
                .padding(.horizontal, 12)
                .padding(.top, 12)
            }

            // 2. Title, Subtitle, Status Pills, 5 Bento KPI Pods & Elevation Strip
            VStack(alignment: .leading, spacing: 14) {
                // Header: Big Bold Allo Rounded Title + Description
                VStack(alignment: .leading, spacing: 6) {
                    Text(viewModel.trip.name)
                        .font(CadenceFonts.font(size: 24, weight: .heavy, voice: .rounded, relativeTo: .title2))
                        .tracking(-0.5)
                        .foregroundStyle(CadenceColors.ink)
                        .fixedSize(horizontal: false, vertical: true)

                    if !viewModel.trip.description.isEmpty {
                        Text(viewModel.trip.description)
                            .cadenceFont(.cardSubtitle, tabular: false)
                            .foregroundStyle(CadenceColors.inkSecondary)
                            .lineLimit(2)
                    }

                    // Pastel Status Badges Row
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            let style = rideStyleBadgeInfo(viewModel.trip.tag)
                            CadenceBadge(style.label, theme: style.theme, systemImage: style.icon, size: .sm)

                            CadenceBadge(
                                brief.readiness.label,
                                theme: brief.readiness.level == "good-to-go" ? .emerald : (brief.readiness.level == "worth-tweak" ? .amber : .rose),
                                systemImage: brief.readiness.level == "good-to-go" ? "checkmark.circle.fill" : "exclamationmark.circle.fill",
                                size: .sm
                            )

                            CadenceBadge(
                                "→ \(timeline.gateArrivalTime)",
                                theme: .rose,
                                systemImage: "flag.checkered",
                                size: .sm
                            )
                        }
                    }
                    .padding(.top, 2)
                }

                // 5 Signature Bento KPI Pods (Matching Cadence Cockpit)
                VStack(spacing: 8) {
                    // Row 1: Leave by (Yellow-Vest Hero Pod) + Route distance
                    HStack(spacing: 8) {
                        Button {
                            showTimePopover = true
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 5) {
                                    BeaconDot(tone: .green, size: 6)
                                    Text(isFr ? "Départ" : "Leave by")
                                        .cadenceFont(.caption, voice: .rounded)
                                        .foregroundStyle(yellowVest.primary)
                                    Spacer(minLength: 2)
                                    Image(systemName: "clock")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(yellowVest.primary.opacity(0.8))
                                }

                                Text(timeline.hardDepartureTime)
                                    .font(CadenceFonts.font(size: 26, weight: .heavy, voice: .rounded, relativeTo: .title2))
                                    .monospacedDigit()
                                    .tracking(-0.5)
                                    .foregroundStyle(CadenceColors.ink)

                                Text(
                                    viewModel.trip.arriveAtMode == true
                                        ? "\(viewModel.trip.office.targetGateArrivalTime) \(isFr ? "cible" : "target")"
                                        : (isFr ? "Modifier l'heure" : "Tap to adjust")
                                )
                                .font(CadenceFonts.font(size: 11, weight: .medium, voice: .sharp, relativeTo: .caption2))
                                .foregroundStyle(yellowVest.primary.opacity(0.85))
                                .lineLimit(1)
                            }
                            .padding(12)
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

                        bentoKpiPod(
                            label: isFr ? "Distance" : "Route distance",
                            icon: "map.fill",
                            iconColor: CadenceChipTokens.tokens(for: LayeredTokenTheme.rose).primary,
                            value: String(format: "%.1f", viewModel.trip.route.distanceKm),
                            unit: "km",
                            subtitle: routeOriginDestSubtitle
                        )
                    }

                    // Row 2: Saddle time (tap to tune pace) + Energy burn
                    HStack(spacing: 8) {
                        Button {
                            showPacePopover = true
                        } label: {
                            bentoKpiPod(
                                label: isFr ? "En selle" : "Saddle time",
                                icon: "timer",
                                iconColor: CadenceChipTokens.tokens(for: LayeredTokenTheme.emerald).primary,
                                value: formatHoursMinutes(physics.movingTimeSeconds),
                                unit: nil,
                                subtitle: String(format: "%.1f km/h · %@", physics.effectiveSpeedKmH, isFr ? "Allure" : "Pace")
                            )
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())
                        .popover(isPresented: $showPacePopover) {
                            paceEditorPopover
                                .presentationCompactAdaptation(.popover)
                        }

                        bentoKpiPod(
                            label: isFr ? "Énergie" : "Energy burn",
                            icon: "flame.fill",
                            iconColor: CadenceChipTokens.tokens(for: LayeredTokenTheme.orange).primary,
                            value: formatNumber(Int(physics.totalKcalBurn.rounded())),
                            unit: "kcal",
                            subtitle: "\(brief.carbsPerHr) g/h \(isFr ? "glucides" : "carbs")"
                        )
                    }

                    // Row 3: Full-Width Elevation Gain + Inline Surface Mix Bar
                    ConcentricPod(padding: 12) {
                        HStack(alignment: .center, spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 5) {
                                    Text(isFr ? "Dénivelé positif" : "Elevation gain")
                                        .cadenceFont(.caption, voice: .rounded)
                                        .foregroundStyle(CadenceColors.inkMuted)
                                    Image(systemName: "mountain.2.fill")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(CadenceChipTokens.tokens(for: LayeredTokenTheme.amber).primary)
                                }
                                HStack(alignment: .firstTextBaseline, spacing: 3) {
                                    Text("+\(elevGain)")
                                        .font(CadenceFonts.font(size: 22, weight: .heavy, voice: .rounded, relativeTo: .title3))
                                        .monospacedDigit()
                                        .tracking(-0.4)
                                        .foregroundStyle(CadenceColors.ink)
                                    Text("m")
                                        .cadenceFont(.caption, voice: .rounded)
                                        .foregroundStyle(CadenceColors.inkMuted)
                                }
                            }

                            Spacer(minLength: 8)

                            VStack(alignment: .trailing, spacing: 6) {
                                // Inline Surface Mini-Bar (Paved blue · Gravel amber · Singletrack rose)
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
                                .frame(width: 122, height: 6)

                                Text(
                                    isFr
                                        ? "\(pavedPct)% bitume · \(unpavedPct)% chemins"
                                        : "\(pavedPct)% paved · \(unpavedPct)% unpaved"
                                )
                                .font(CadenceFonts.font(size: 11, weight: .medium, voice: .rounded, relativeTo: .caption2))
                                .foregroundStyle(CadenceColors.inkSecondary)
                            }
                        }
                    }
                }

                // 3. Labeled Interactive Elevation Scrub Strip synced 1:1 with CadenceMapView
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
                        .font(CadenceFonts.font(size: 10.5, weight: .semibold, voice: .rounded, relativeTo: .caption2))
                        .monospacedDigit()
                        .foregroundStyle(CadenceColors.inkMuted)
                        .padding(.horizontal, 4)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
            .padding(.top, 2)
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

    // MARK: - Subcomponents

    private var poiTogglePill: some View {
        let count = viewModel.combinedAmenities.count
        let pinnedCount = (viewModel.trip.pinnedAmenities ?? []).count
        let yellowVest = CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest)

        return Button {
            Task { @MainActor in CadenceHaptics.selection() }
            withAnimation(CadenceMotion.snappySpring) {
                viewModel.showAllMapPOIs.toggle()
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: viewModel.showAllMapPOIs ? "mappin.and.ellipse" : "mappin")
                    .font(.system(size: 12, weight: .bold))
                Text(
                    viewModel.showAllMapPOIs
                        ? (isFr ? "Arrêts (\(count))" : "Stops (\(count))")
                        : (pinnedCount > 0 ? (isFr ? "Épinglés (\(pinnedCount))" : "Pinned (\(pinnedCount))") : (isFr ? "Arrêts" : "Stops"))
                )
                .font(CadenceFonts.font(size: 11.5, weight: .bold, voice: .rounded, relativeTo: .caption2))
            }
            .foregroundStyle(viewModel.showAllMapPOIs ? yellowVest.primary : CadenceColors.ink)
            .padding(.horizontal, 11)
            .frame(height: 36)
            .background {
                if viewModel.showAllMapPOIs {
                    Capsule()
                        .fill(yellowVest.surface)
                        .overlay(Capsule().strokeBorder(yellowVest.selectedRing, lineWidth: 1.5))
                } else {
                    Capsule()
                        .fill(.ultraThinMaterial)
                        .overlay(Capsule().fill(CadenceColors.card.opacity(0.75)))
                }
            }
        }
        .buttonStyle(CadencePressScaleButtonStyle())
    }

    private var offlinePackButton: some View {
        Button {
            Task { await viewModel.downloadOfflinePack() }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: viewModel.offlineResult != nil ? "checkmark.icloud.fill" : "arrow.down.circle.fill")
                    .font(.system(size: 12.5, weight: .bold))
                if viewModel.isDownloadingOffline, let prog = viewModel.offlineProgress {
                    Text("\(Int((prog.overallFraction * 100).rounded()))%")
                        .cadenceFont(.eyebrow)
                } else if viewModel.offlineResult != nil {
                    Text(isFr ? "Hors ligne" : "Offline")
                        .cadenceFont(.eyebrow)
                }
            }
            .foregroundStyle(viewModel.offlineResult != nil ? CadenceColors.beaconGreen : CadenceColors.ink)
            .padding(.horizontal, 10)
            .frame(minWidth: 36, minHeight: 36)
            .background(.ultraThinMaterial)
            .background(CadenceColors.card.opacity(0.75))
            .clipShape(Capsule())
        }
        .buttonStyle(CadencePressScaleButtonStyle())
        .accessibilityLabel(isFr ? "Télécharger pour hors ligne" : "Download offline map")
    }

    private func bentoKpiPod(
        label: String,
        icon: String,
        iconColor: Color,
        value: String,
        unit: String?,
        subtitle: String
    ) -> some View {
        ConcentricPod(padding: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 4) {
                    Text(label)
                        .cadenceFont(.caption, voice: .rounded)
                        .foregroundStyle(CadenceColors.inkMuted)
                        .lineLimit(1)
                    Spacer(minLength: 2)
                    Image(systemName: icon)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(iconColor)
                }

                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(value)
                        .font(CadenceFonts.font(size: 24, weight: .heavy, voice: .rounded, relativeTo: .title2))
                        .monospacedDigit()
                        .tracking(-0.5)
                        .foregroundStyle(CadenceColors.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    if let unit {
                        Text(unit)
                            .cadenceFont(.caption, voice: .rounded)
                            .foregroundStyle(CadenceColors.inkMuted)
                    }
                }

                Text(subtitle)
                    .font(CadenceFonts.font(size: 11, weight: .medium, voice: .sharp, relativeTo: .caption2))
                    .foregroundStyle(CadenceColors.inkSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var routeOriginDestSubtitle: String {
        let o = (viewModel.trip.route.origin ?? "").trimmingCharacters(in: .whitespaces)
        let d = (viewModel.trip.route.destination ?? "").trimmingCharacters(in: .whitespaces)
        if !o.isEmpty && !d.isEmpty && o != d {
            return "\(o) → \(d)"
        }
        if !o.isEmpty { return o }
        return isFr ? "Boucle locale" : "Local loop"
    }

    private func formatHoursMinutes(_ seconds: Double) -> String {
        let totalMin = max(1, Int((seconds / 60.0).rounded()))
        let h = totalMin / 60
        let m = totalMin % 60
        return String(format: "%02d:%02d", h, m)
    }

    private func formatNumber(_ value: Int) -> String {
        let fmt = NumberFormatter()
        fmt.numberStyle = .decimal
        return fmt.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    private func rideStyleBadgeInfo(_ tag: String) -> (label: String, theme: LayeredTokenTheme, icon: String) {
        switch tag.lowercased() {
        case "commute", "vélotaf":
            return (isFr ? "Vélotaf" : "Commute", .sky, "briefcase.fill")
        case "gravel":
            return ("Gravel", .amber, "mountain.2.fill")
        case "sport", "road":
            return (isFr ? "Route" : "Road", .purple, "bolt.fill")
        case "bikepacking":
            return ("Bikepacking", .orange, "tent.fill")
        default:
            return (tag.capitalized, .teal, "bicycle")
        }
    }

    private var paceEditorPopover: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(isFr ? "Allure cible" : "Target speed")
                .cadenceFont(.sectionHeading)
            Text(String(format: "%.1f km/h · %d W", viewModel.trip.route.targetSpeedKmH, Int(viewModel.physics.legWatts.rounded())))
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
        let presets = ["06:30", "07:00", "07:30", "08:00", "08:30", "09:00", "10:00"]
        return VStack(alignment: .leading, spacing: 10) {
            Text(isFr ? "Heure de départ" : "Departure time")
                .cadenceFont(.sectionHeading)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 8)], spacing: 8) {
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
}
