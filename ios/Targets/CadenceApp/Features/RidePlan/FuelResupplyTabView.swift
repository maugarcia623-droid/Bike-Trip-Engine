import SwiftUI
import CadenceCore
import CadenceDesignSystem

public struct FuelResupplyTabView: View {
    @Bindable var viewModel: RidePlanViewModel
    private var isFr: Bool { viewModel.lang == .fr }

    public var body: some View {
        VStack(spacing: 16) {
            fuelPlanCard
            resupplyRadarCard
        }
    }

    // MARK: - Nutrition & Hydration Plan

    private var fuelPlanCard: some View {
        let phases = viewModel.nutritionPhases
        let totalCarbs = Int(viewModel.physics.totalCarbsBurnedGrams.rounded())

        return CadenceCard(
            title: isFr ? "Plan nutrition & eau" : "Fuel & hydration",
            subtitle: isFr
                ? "Environ \(totalCarbs) g de glucides brûlés au total."
                : "Estimated \(totalCarbs) g total carbs burned.",
            headerIcon: { Image(systemName: "fork.knife") }
        ) {
            VStack(spacing: 12) {
                ForEach(phases, id: \.phaseId) { phase in
                    ConcentricPod(padding: 12) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(phase.title)
                                    .cadenceFont(.sectionHeading)
                                    .foregroundStyle(CadenceColors.ink)
                                Spacer()
                                Text(phase.timeWindow)
                                    .cadenceFont(.caption, voice: .rounded)
                                    .foregroundStyle(CadenceColors.inkMuted)
                            }

                            ForEach(Array(phase.items.enumerated()), id: \.offset) { _, item in
                                HStack(alignment: .top, spacing: 8) {
                                    BeaconDot(tone: item.isLiquid == true ? .volt : .green, size: 6)
                                        .padding(.top, 6)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("\(item.quantity) · \(item.name)")
                                            .cadenceFont(.body, voice: .rounded)
                                            .foregroundStyle(CadenceColors.ink)
                                        if !item.notes.isEmpty {
                                            Text(item.notes)
                                                .cadenceFont(.caption, voice: .sharp)
                                                .foregroundStyle(CadenceColors.inkSecondary)
                                        }
                                    }
                                    Spacer()
                                    Text("\(Int(item.carbsGrams.rounded())) g")
                                        .cadenceFont(.caption, voice: .rounded)
                                        .foregroundStyle(CadenceColors.inkMuted)
                                }
                            }
                        }
                    }
                }
            }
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
                ? "\(viewModel.combinedAmenities.count) points d'eau, boulangeries et abris"
                : "\(viewModel.combinedAmenities.count) water, bakery & bailout stops along route",
            headerIcon: { Image(systemName: "drop.fill") },
            action: {
                Button {
                    Task { await viewModel.refreshCorridorAmenities() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(CadenceColors.ink)
                        .frame(width: 36, height: 36)
                        .background(CadenceColors.pod)
                        .clipShape(Circle())
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 12) {
                if gaps.status != .clear {
                    ConcentricPod(
                        padding: 10,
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
                                cat.rawValue.capitalized,
                                theme: categoryTheme(cat),
                                isSelected: viewModel.selectedAmenityCategory == cat
                            ) {
                                viewModel.selectedAmenityCategory = cat
                            }
                        }
                    }
                }

                if viewModel.isLoadingAmenities {
                    ProgressView(isFr ? "Recherche des points..." : "Scanning route stops...")
                        .cadenceFont(.caption)
                } else if filtered.isEmpty {
                    CadenceInsightText(
                        headline: isFr ? "Aucun arrêt trouvé dans cette catégorie" : "No stops in this filter yet",
                        detail: isFr ? "Appuie sur actualiser lorsque tu as du réseau." : "Tap refresh when online to scan OpenStreetMap stops."
                    )
                } else {
                    ForEach(filtered.prefix(20)) { amenity in
                        let isPinned = (viewModel.trip.pinnedAmenities ?? []).contains { $0.id == amenity.id }
                        HStack(spacing: 10) {
                            CadenceIconBadge(
                                theme: categoryTheme(amenity.category),
                                systemImage: categoryIcon(amenity.category),
                                size: .md,
                                isSelected: isPinned
                            )
                            VStack(alignment: .leading, spacing: 2) {
                                Text(amenity.name)
                                    .cadenceFont(.sectionHeading)
                                    .foregroundStyle(CadenceColors.ink)
                                    .lineLimit(1)
                                Text("km \(String(format: "%.1f", amenity.routeKm)) · +\(Int(amenity.detourMeters.rounded())) m")
                                    .cadenceFont(.caption, voice: .rounded)
                                    .foregroundStyle(CadenceColors.inkSecondary)
                            }
                            Spacer()
                            CadenceChip(
                                isPinned ? (isFr ? "Épinglé" : "Pinned") : (isFr ? "Épingler" : "Pin"),
                                theme: .yellowVest,
                                isSelected: isPinned
                            ) {
                                viewModel.togglePinAmenity(amenity)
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

    private func categoryIcon(_ cat: AmenityCategory) -> String {
        switch cat {
        case .water: return "drop.fill"
        case .cemetery: return "cross.fill"
        case .food: return "takeoutbag.and.cup.and.straw.fill"
        case .mechanix: return "wrench.fill"
        case .essentials: return "bag.fill"
        case .bailout: return "tram.fill"
        }
    }
}
