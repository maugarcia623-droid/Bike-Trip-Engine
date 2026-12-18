import SwiftUI
import CadenceCore
import CadenceDesignSystem

public struct FuelResupplyTabView: View {
    @Bindable var viewModel: RidePlanViewModel
    @State private var expandedPhaseIds: Set<String> = []
    @State private var didInitExpanded = false

    private var isFr: Bool { viewModel.lang == .fr }

    public var body: some View {
        VStack(spacing: 16) {
            fuelPlanCard
            resupplyRadarCard
        }
        .onAppear {
            if !didInitExpanded {
                didInitExpanded = true
                expandedPhaseIds = Set(viewModel.nutritionPhases.prefix(2).map(\.phaseId))
            }
        }
    }

    // MARK: - Real-Food Nutrition & Hydration Plan

    private var fuelPlanCard: some View {
        let phases = viewModel.nutritionPhases
        let brief = viewModel.rideBrief
        let totalKcal = Int(viewModel.physics.totalKcalBurn.rounded())

        return CadenceCard(
            title: isFr ? "Nutrition & hydratation" : "Real-food ride nutrition",
            subtitle: isFr
                ? "Ton plan de vrais aliments, calé sur ton heure de départ."
                : "Your food plan: real food, timed around your ride.",
            icon: .utensils,
            iconTheme: .orange
        ) {
            VStack(alignment: .leading, spacing: 12) {
                // Summary Pastel Metric Pills (g/h, kcal, bottles)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        CadenceBadge(
                            "\(brief.carbsPerHr) g/h",
                            theme: .amber,
                            icon: .flame,
                            size: .md
                        )
                        CadenceBadge(
                            "\(formatNumber(totalKcal)) kcal",
                            theme: .orange,
                            icon: .zap,
                            size: .md
                        )
                        CadenceBadge(
                            brief.bottles.badgeLabel,
                            theme: .sky,
                            icon: .droplet,
                            size: .md
                        )
                    }
                }

                // Numbered Collapsible Phase Pods
                VStack(spacing: 8) {
                    ForEach(Array(phases.enumerated()), id: \.element.phaseId) { index, phase in
                        let isExpanded = expandedPhaseIds.contains(phase.phaseId)
                        let phaseCarbs = Int(phase.items.reduce(0.0) { $0 + $1.carbsGrams }.rounded())
                        let phaseKcal = phaseCarbs * 4

                        ConcentricPod(padding: 12) {
                            VStack(alignment: .leading, spacing: 10) {
                                Button {
                                    Task { @MainActor in CadenceHaptics.selection() }
                                    withAnimation(CadenceMotion.standardSpring) {
                                        if isExpanded {
                                            expandedPhaseIds.remove(phase.phaseId)
                                        } else {
                                            expandedPhaseIds.insert(phase.phaseId)
                                        }
                                    }
                                } label: {
                                    HStack(alignment: .top, spacing: 10) {
                                        CadenceIconBadge(
                                            theme: phaseTheme(index),
                                            icon: phaseIcon(index),
                                            size: .md
                                        )

                                        VStack(alignment: .leading, spacing: 3) {
                                            Text("\(index + 1). \(phase.title)")
                                                .font(CadenceFonts.font(size: 14, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                                                .foregroundStyle(CadenceColors.ink)
                                                .multilineTextAlignment(.leading)
                                                .lineLimit(2)
                                                .fixedSize(horizontal: false, vertical: true)

                                            Text("~\(phaseKcal) kcal · \(phaseCarbs) g C")
                                                .font(CadenceFonts.font(size: 11.5, weight: .medium, voice: .rounded, relativeTo: .caption2))
                                                .monospacedDigit()
                                                .foregroundStyle(CadenceColors.inkSecondary)
                                                .lineLimit(1)
                                                .minimumScaleFactor(0.85)
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)

                                        VStack(alignment: .trailing, spacing: 4) {
                                            Text(phase.timeWindow)
                                                .font(CadenceFonts.font(size: 11.5, weight: .bold, voice: .rounded, relativeTo: .caption2))
                                                .monospacedDigit()
                                                .foregroundStyle(CadenceColors.inkMuted)
                                                .lineLimit(1)
                                                .fixedSize(horizontal: true, vertical: false)
                                            Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                                                .font(.system(size: 11, weight: .bold))
                                                .foregroundStyle(CadenceColors.inkMuted)
                                        }
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)

                                if isExpanded {
                                    LaneDivider()
                                    VStack(spacing: 8) {
                                        ForEach(Array(phase.items.enumerated()), id: \.offset) { _, item in
                                            HStack(alignment: .top, spacing: 9) {
                                                BeaconDot(tone: item.isLiquid == true ? .volt : .green, size: 6)
                                                    .padding(.top, 6)
                                                VStack(alignment: .leading, spacing: 2) {
                                                    Text("\(item.quantity) · \(item.name)")
                                                        .font(CadenceFonts.font(size: 13.5, weight: .semibold, voice: .rounded, relativeTo: .subheadline))
                                                        .foregroundStyle(CadenceColors.ink)
                                                    if !item.notes.isEmpty {
                                                        Text(item.notes)
                                                            .cadenceFont(.caption, voice: .sharp, tabular: false)
                                                            .foregroundStyle(CadenceColors.inkSecondary)
                                                    }
                                                }
                                                Spacer(minLength: 6)
                                                Text("\(Int(item.carbsGrams.rounded())) g")
                                                    .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption))
                                                    .monospacedDigit()
                                                    .foregroundStyle(CadenceColors.inkSecondary)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func phaseTheme(_ index: Int) -> LayeredTokenTheme {
        switch index {
        case 0: return .amber
        case 1: return .orange
        case 2: return .lime
        default: return .teal
        }
    }

    private func phaseIcon(_ index: Int) -> CadenceIconName {
        switch index {
        case 0: return .coffee
        case 1: return .banana
        case 2: return .utensils
        default: return .utensils
        }
    }

    // MARK: - Resupply Radar

    private var resupplyRadarCard: some View {
        let gaps = viewModel.waterGaps
        let filtered = viewModel.combinedAmenities.filter { amenity in
            if let cat = viewModel.selectedAmenityCategory {
                return amenity.category == cat
            }
            return true
        }

        return CadenceCard(
            title: isFr ? "Radar ravitaillement" : "Resupply radar",
            subtitle: isFr
                ? "\(viewModel.combinedAmenities.count) points d'eau, boulangeries et abris sur ta trace"
                : "\(viewModel.combinedAmenities.count) water, bakery & bailout stops along your route",
            icon: .droplets,
            iconTheme: .sky,
            action: {
                Button {
                    Task { await viewModel.refreshCorridorAmenities() }
                } label: {
                    CadenceKeylineIcon(.refreshCw, size: 14)
                        .foregroundStyle(CadenceColors.ink)
                        .frame(width: 36, height: 36)
                        .background(CadenceColors.pod)
                        .clipShape(Circle())
                        .overlay(Circle().strokeBorder(CadenceColors.hairlineSubtle, lineWidth: 1))
                }
                .buttonStyle(CadencePressScaleButtonStyle())
            }
        ) {
            VStack(alignment: .leading, spacing: 12) {
                if gaps.status != .clear {
                    ConcentricPod(
                        padding: 12,
                        backgroundColor: CadenceChipTokens.tokens(for: gaps.status == .critical ? LayeredTokenTheme.rose : LayeredTokenTheme.amber).surface
                    ) {
                        CadenceInsightText(
                            headline: isFr
                                ? "Écart sans eau max : \(Int(gaps.maxGapKm.rounded())) km"
                                : "Longest water gap: \(Int(gaps.maxGapKm.rounded())) km",
                            detail: isFr
                                ? "Emporte des bidons pleins avant ce secteur."
                                : "Top up your bottles before this stretch.",
                            compact: true
                        )
                    }
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        CadenceChip(
                            isFr ? "Tous" : "All",
                            theme: .greyscale,
                            isSelected: viewModel.selectedAmenityCategory == nil
                        ) {
                            viewModel.selectedAmenityCategory = nil
                        }
                        ForEach(AmenityCategory.allCases, id: \.self) { cat in
                            CadenceChip(
                                categoryLabel(cat),
                                theme: categoryTheme(cat),
                                isSelected: viewModel.selectedAmenityCategory == cat
                            ) {
                                viewModel.selectedAmenityCategory = cat
                            }
                        }
                    }
                }

                if let pending = viewModel.pendingRerouteAmenity {
                    ConcentricPod(
                        padding: 12,
                        backgroundColor: CadenceChipTokens.tokens(for: LayeredTokenTheme.sky).surface
                    ) {
                        VStack(alignment: .leading, spacing: 8) {
                            CadenceInsightText(
                                headline: isFr
                                    ? "Passer par \(pending.name) ?"
                                    : "Splice \(pending.name) into your route?",
                                detail: isFr
                                    ? "Recalcule la trace et le dénivelé pour passer directement devant cet arrêt."
                                    : "Reroutes your GPX & elevation profile directly through this stop.",
                                compact: true
                            )
                            HStack(spacing: 8) {
                                Button {
                                    Task { await viewModel.spliceAmenityIntoRoute(pending) }
                                } label: {
                                    HStack(spacing: 6) {
                                        if viewModel.isReroutingAmenity {
                                            ProgressView()
                                                .controlSize(.small)
                                                .tint(CadenceColors.hex("#111111"))
                                        }
                                        Text(isFr ? "Intégrer au tracé" : "Splice into route")
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(CadenceColors.hex("#111111"))
                                    }
                                    .padding(.horizontal, 14)
                                    .frame(height: 36)
                                    .background(CadenceColors.volt)
                                    .clipShape(Capsule())
                                }
                                .buttonStyle(CadencePressScaleButtonStyle())
                                .disabled(viewModel.isReroutingAmenity)

                                Button {
                                    viewModel.pendingRerouteAmenity = nil
                                } label: {
                                    Text(isFr ? "Garder hors trace" : "Pin only")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(CadenceColors.ink)
                                        .padding(.horizontal, 14)
                                        .frame(height: 36)
                                        .background(CadenceColors.pod)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(CadencePressScaleButtonStyle())
                            }
                        }
                    }
                }

                if let status = viewModel.rerouteStatusMessage {
                    Text(status)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(CadenceColors.beaconGreen)
                }

                if viewModel.isLoadingAmenities {
                    ProgressView(isFr ? "Recherche des arrêts..." : "Scanning route stops...")
                        .cadenceFont(.caption)
                } else if filtered.isEmpty {
                    CadenceInsightText(
                        headline: isFr ? "Aucun arrêt dans ce filtre" : "No stops in this filter yet",
                        detail: isFr ? "Appuie sur actualiser lorsque tu as du réseau." : "Tap refresh when online to scan OpenStreetMap stops."
                    )
                } else {
                    ForEach(filtered.prefix(20)) { amenity in
                        let isPinned = (viewModel.trip.pinnedAmenities ?? []).contains { $0.id == amenity.id }
                        let etaDetails = OverpassWaterGapEngine.calculateAmenityEtaDetails(
                            departureTime: viewModel.timeline.hardDepartureTime,
                            routeKm: amenity.routeKm,
                            effectiveSpeedKmH: viewModel.physics.effectiveSpeedKmH
                        )
                        let verdict = OpeningHoursParser.evaluateOpeningHoursAtArrival(
                            openingHours: amenity.openingHours,
                            targetDateStr: viewModel.trip.departureDate,
                            arrivalTimeHHMM: etaDetails.etaHHMM,
                            lang: viewModel.lang
                        )

                        let hasSecondaryAction = viewModel.isAmenitySpliced(amenity) || isPinned
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 10) {
                                CadenceIconBadge(
                                    theme: categoryTheme(amenity.category),
                                    icon: categoryIcon(amenity.category),
                                    size: .md,
                                    isSelected: isPinned
                                )
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(amenity.name)
                                        .font(CadenceFonts.font(size: 14, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                                        .foregroundStyle(CadenceColors.ink)
                                        .lineLimit(1)
                                    HStack(spacing: 6) {
                                        Text("km \(String(format: "%.1f", amenity.routeKm)) · ETA \(etaDetails.etaHHMM)")
                                            .font(CadenceFonts.font(size: 11.5, weight: .medium, voice: .rounded, relativeTo: .caption2))
                                            .monospacedDigit()
                                            .foregroundStyle(CadenceColors.inkSecondary)
                                            .lineLimit(1)
                                            .fixedSize(horizontal: true, vertical: false)

                                        if let status = verdict?.status, status != .unknown {
                                            CadenceBadge(
                                                status == .open ? (isFr ? "Ouvert" : "Open")
                                                    : (status == .closingSoon ? (isFr ? "Ferme tôt" : "Closing") : (isFr ? "Fermé" : "Closed")),
                                                theme: status == .open ? .emerald : (status == .closingSoon ? .amber : .rose),
                                                size: .sm
                                            )
                                        }
                                        if viewModel.isAmenitySpliced(amenity) {
                                            CadenceBadge(
                                                isFr ? "Sur trace" : "On route",
                                                theme: .emerald,
                                                size: .sm
                                            )
                                        }
                                    }
                                }
                                Spacer(minLength: 4)
                                if !hasSecondaryAction {
                                    CadenceChip(
                                        isFr ? "Épingler" : "Pin",
                                        theme: .yellowVest,
                                        isSelected: false
                                    ) {
                                        viewModel.togglePinAmenity(amenity)
                                    }
                                    .fixedSize(horizontal: true, vertical: false)
                                }
                            }

                            if hasSecondaryAction {
                                HStack(spacing: 8) {
                                    if viewModel.isAmenitySpliced(amenity) {
                                        CadenceChip(
                                            isFr ? "Retirer détour" : "Remove detour",
                                            theme: .rose,
                                            isSelected: true
                                        ) {
                                            Task { await viewModel.removeAmenityDetour(amenity) }
                                        }
                                        .fixedSize(horizontal: true, vertical: false)
                                    } else if isPinned {
                                        CadenceChip(
                                            isFr ? "Intégrer au tracé" : "Splice into route",
                                            theme: .sky,
                                            isSelected: false
                                        ) {
                                            Task { await viewModel.spliceAmenityIntoRoute(amenity) }
                                        }
                                        .fixedSize(horizontal: true, vertical: false)
                                    }

                                    CadenceChip(
                                        isPinned ? (isFr ? "Épinglé" : "Pinned") : (isFr ? "Épingler" : "Pin"),
                                        theme: .yellowVest,
                                        isSelected: isPinned
                                    ) {
                                        viewModel.togglePinAmenity(amenity)
                                    }
                                    .fixedSize(horizontal: true, vertical: false)

                                    Spacer(minLength: 0)
                                }
                                .padding(.leading, 46)
                            }
                        }
                        .padding(10)
                        .background(CadenceColors.pod)
                        .clipShape(RoundedRectangle(cornerRadius: CadenceGeometry.podRadius, style: .continuous))
                    }
                }
            }
        }
    }

    private func formatNumber(_ value: Int) -> String {
        let fmt = NumberFormatter()
        fmt.numberStyle = .decimal
        return fmt.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    private func categoryLabel(_ cat: AmenityCategory) -> String {
        switch cat {
        case .water: return isFr ? "Eau" : "Water"
        case .cemetery: return isFr ? "Fontaines" : "Taps"
        case .food: return isFr ? "Boulangeries" : "Food"
        case .mechanix: return isFr ? "Mécanique" : "Bike shop"
        case .essentials: return isFr ? "Supérettes" : "Shops"
        case .bailout: return isFr ? "Gares" : "Bailout"
        }
    }

    private func categoryTheme(_ cat: AmenityCategory) -> LayeredTokenTheme {
        switch cat {
        case .water: return .sky
        case .cemetery: return .purple
        case .food: return .orange
        case .mechanix: return .greyscale
        case .essentials: return .teal
        case .bailout: return .amber
        }
    }

    private func categoryIcon(_ cat: AmenityCategory) -> CadenceIconName {
        switch cat {
        case .water: return .droplet
        case .cemetery: return .droplets
        case .food: return .baguette
        case .mechanix: return .wrench
        case .essentials: return .briefcase
        case .bailout: return .mapPin
        }
    }
}
