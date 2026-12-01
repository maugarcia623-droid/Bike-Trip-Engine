#if DEBUG
import SwiftUI
import CadenceCore

/// Interactive Xcode Preview showcase for inspecting Light Mode, OLED Dark Mode,
/// and Dynamic Type Accessibility XXL side-by-side before assembling Phase 4 screens.
public struct CadenceDesignSystemCatalogView: View {
    private enum PreviewTab: String, Identifiable, CaseIterable {
        case schedule = "Schedule"
        case fuel = "Fuel"
        case weather = "Weather"
        var id: String { rawValue }
    }

    @State private var selectedTab: PreviewTab = .schedule
    @State private var targetSpeed: Double = 26.5
    @State private var coffeeSelected = true
    @State private var scrubKm: Double?

    public init() {}

    public var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                CadenceSegmentedControl(
                    selection: $selectedTab,
                    options: PreviewTab.allCases,
                    titleProvider: \.rawValue
                )

                CadenceCard(
                    title: "Morning Ride Plan",
                    subtitle: "Paris -> Rambouillet · 72 km",
                    headerIcon: {
                        Image(systemName: "bicycle")
                            .font(.system(size: 16, weight: .semibold))
                    },
                    badge: {
                        CadenceBadge("Good to go", theme: .emerald, systemImage: "checkmark.circle.fill")
                    }
                ) {
                    HStack(spacing: 12) {
                        ReadinessGaugeView(score: 86, level: "good-to-go", label: "Ride readiness")
                        VStack(alignment: .leading, spacing: 8) {
                            MetricPillView(
                                label: "Target Power",
                                value: "218",
                                unit: "W",
                                subValue: "Z2 · 74% FTP",
                                variant: .volt,
                                systemImage: "bolt.fill"
                            )
                            CadenceInsightText(
                                headline: "Leave by 07:15 to beat afternoon gusts",
                                detail: "Steady tailwind on the return leg."
                            )
                        }
                    }

                    LaneDivider()
                        .padding(.vertical, 4)

                    PelotonSlider(
                        value: $targetSpeed,
                        in: 15...45,
                        step: 0.5,
                        label: "Target speed",
                        valueFormatter: { String(format: "%.1f km/h", $0) }
                    )

                    HStack(spacing: 8) {
                        CadenceChip(
                            "Coffee stop",
                            chipTheme: .amber,
                            systemImage: "cup.and.saucer.fill",
                            isSelected: coffeeSelected
                        ) {
                            coffeeSelected.toggle()
                        }
                        CadenceChip(
                            "Yellow vest",
                            chipTheme: .yellowVest,
                            systemImage: "sun.max.fill",
                            isSelected: false
                        ) {}
                    }

                    ElevationTerrainStripView(
                        profile: [
                            ElevationProfilePoint(distKm: 0, eleM: 65, gradePct: 0.4),
                            ElevationProfilePoint(distKm: 18, eleM: 142, gradePct: 3.1),
                            ElevationProfilePoint(distKm: 36, eleM: 98, gradePct: -1.8),
                            ElevationProfilePoint(distKm: 54, eleM: 188, gradePct: 4.9),
                            ElevationProfilePoint(distKm: 72, eleM: 112, gradePct: -2.0),
                        ],
                        totalDistanceKm: 72,
                        scrubDistanceKm: scrubKm,
                        onScrubDistanceKm: { scrubKm = $0 }
                    )

                    YellowVestButton("Start ride", systemImage: "play.fill", fullWidth: true) {}
                }
            }
            .padding(16)
        }
        .background(CadenceColors.canvas)
    }
}

#Preview("Light Mode") {
    CadenceDesignSystemCatalogView()
        .preferredColorScheme(.light)
}

#Preview("OLED Dark Mode") {
    CadenceDesignSystemCatalogView()
        .preferredColorScheme(.dark)
}

#Preview("Accessibility XXL") {
    CadenceDesignSystemCatalogView()
        .dynamicTypeSize(.accessibility2)
}
#endif
