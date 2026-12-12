import SwiftUI
import CadenceCore

/// Dedicated wind ribbon aligned 1:1 horizontally beneath an elevation profile.
/// Each segment is tinted by wind direction relative to rider heading (rose = headwind,
/// amber = cross-headwind, sky = crosswind, emerald = tailwind) with a rotated arrow
/// showing wind flow relative to the left-to-right route axis (`←` = headwind, `→` = tailwind).
public struct RouteWindRibbonView: View {
    private let sectors: [RouteSectorForecast]
    private let lang: CadenceLang
    private let activeDistanceKm: Double?
    private let compact: Bool
    private let showLegend: Bool

    private var isFr: Bool { lang == .fr }

    public init(
        sectors: [RouteSectorForecast],
        lang: CadenceLang = .en,
        activeDistanceKm: Double? = nil,
        compact: Bool = false,
        showLegend: Bool = true
    ) {
        self.sectors = sectors
        self.lang = lang
        self.activeDistanceKm = activeDistanceKm
        self.compact = compact
        self.showLegend = showLegend
    }

    public static func category(for sector: RouteSectorForecast) -> RouteSectorWindCategory {
        if let cat = sector.windCategory { return cat }
        let rel = sector.relativeWindAngleDeg ?? (sector.windDirectionDegrees - sector.bearingDeg)
        return RouteConditionsEngine.classifySectorWind(
            windSpeedKmH: sector.windSpeedKmH,
            relativeAngleDeg: rel
        )
    }

    /// Arrow rotation in degrees where base arrow points RIGHT (→ = 0°):
    /// 0° relative (headwind) => 180° (←), ±180° (tailwind) => 0° (→).
    public static func arrowRotationDegrees(for sector: RouteSectorForecast) -> Double {
        let rel = sector.relativeWindAngleDeg ?? (sector.windDirectionDegrees - sector.bearingDeg)
        return 180.0 + rel
    }

    public static func shortWindLabel(for sector: RouteSectorForecast, lang: CadenceLang) -> String {
        let isFr = (lang == .fr)
        let cat = category(for: sector)
        let spd = Int(sector.windSpeedKmH.rounded())
        let effHw = Int(abs(sector.effectiveHeadwindKmH).rounded())
        switch cat {
        case .calm:
            return isFr ? "Calme (\(spd) km/h)" : "Calm (\(spd) km/h)"
        case .headwind:
            return isFr ? "Face \(effHw) km/h" : "Head \(effHw) km/h"
        case .crossHeadwind:
            return isFr ? "3/4 face \(spd) km/h" : "Cross-head \(spd) km/h"
        case .crosswind:
            return isFr ? "Travers \(spd) km/h" : "Cross \(spd) km/h"
        case .crossTailwind:
            return isFr ? "3/4 dos \(spd) km/h" : "Cross-tail \(spd) km/h"
        case .tailwind:
            return isFr ? "Dos \(effHw) km/h" : "Tail \(effHw) km/h"
        }
    }

    private func segmentColors(for cat: RouteSectorWindCategory) -> (bg: Color, fg: Color, ring: Color) {
        switch cat {
        case .headwind:
            return (
                Color(red: 0.96, green: 0.25, blue: 0.37).opacity(0.22),
                Color(red: 0.88, green: 0.11, blue: 0.28),
                Color(red: 0.96, green: 0.25, blue: 0.37).opacity(0.65)
            )
        case .crossHeadwind:
            return (
                Color(red: 0.96, green: 0.62, blue: 0.04).opacity(0.24),
                Color(red: 0.71, green: 0.33, blue: 0.04),
                Color(red: 0.96, green: 0.62, blue: 0.04).opacity(0.65)
            )
        case .crosswind:
            return (
                Color(red: 0.05, green: 0.65, blue: 0.91).opacity(0.18),
                Color(red: 0.01, green: 0.52, blue: 0.78),
                Color(red: 0.05, green: 0.65, blue: 0.91).opacity(0.6)
            )
        case .crossTailwind, .tailwind:
            return (
                Color(red: 0.06, green: 0.73, blue: 0.51).opacity(0.22),
                Color(red: 0.02, green: 0.47, blue: 0.34),
                Color(red: 0.06, green: 0.73, blue: 0.51).opacity(0.65)
            )
        case .calm:
            return (
                CadenceColors.chip,
                CadenceColors.inkMuted,
                CadenceColors.ink.opacity(0.3)
            )
        }
    }

    public var body: some View {
        if !sectors.isEmpty {
            let totalDist = max(0.5, sectors.reduce(0.0) { $0 + max(0.1, $1.distanceKm) })
            let ribbonHeight: CGFloat = compact ? 24 : 28

            VStack(alignment: .leading, spacing: 5) {
                GeometryReader { geo in
                    let spacing: CGFloat = 2
                    let availableW = max(1, geo.size.width - spacing * CGFloat(max(0, sectors.count - 1)))
                    HStack(spacing: spacing) {
                        ForEach(sectors, id: \.index) { sec in
                            let cat = Self.category(for: sec)
                            let colors = segmentColors(for: cat)
                            let rotDeg = Self.arrowRotationDegrees(for: sec)
                            let segW = max(14, availableW * CGFloat(max(0.1, sec.distanceKm) / totalDist))
                            let isActive: Bool = {
                                guard let active = activeDistanceKm else { return false }
                                return active >= sec.startKm - 0.05 && active <= sec.endKm + 0.05
                            }()

                            ZStack {
                                Capsule()
                                    .fill(colors.bg)
                                if isActive {
                                    Capsule()
                                        .strokeBorder(colors.ring, lineWidth: 1.5)
                                }

                                if cat == .calm {
                                    Circle()
                                        .fill(colors.fg.opacity(0.6))
                                        .frame(width: 5, height: 5)
                                } else {
                                    HStack(spacing: 2) {
                                        Image(systemName: "arrow.right")
                                            .font(.system(size: compact ? 9.5 : 10.5, weight: .bold))
                                            .rotationEffect(.degrees(rotDeg))
                                        if !compact && segW >= 42 {
                                            Text("\(Int(sec.windSpeedKmH.rounded()))")
                                                .font(CadenceFonts.font(size: 9.5, weight: .bold, voice: .rounded, relativeTo: .caption2, tabular: true))
                                        }
                                    }
                                    .foregroundStyle(colors.fg)
                                }
                            }
                            .frame(width: segW, height: ribbonHeight - 4)
                        }
                    }
                    .padding(2)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .frame(height: ribbonHeight)
                .background(CadenceColors.chip.opacity(0.65))
                .clipShape(Capsule())

                if showLegend {
                    HStack(spacing: 8) {
                        legendDot(color: Color(red: 0.96, green: 0.25, blue: 0.37), text: isFr ? "← Face" : "← Head")
                        legendDot(color: Color(red: 0.96, green: 0.62, blue: 0.04), text: isFr ? "↙ 3/4" : "↙ Cross-head")
                        legendDot(color: Color(red: 0.05, green: 0.65, blue: 0.91), text: isFr ? "↕ Travers" : "↕ Cross")
                        legendDot(color: Color(red: 0.06, green: 0.73, blue: 0.51), text: isFr ? "→ Dos" : "→ Tail")
                        Spacer(minLength: 4)
                        Text(isFr ? "Vent prévu (est.)" : "Forecast (est.)")
                            .font(CadenceFonts.font(size: 9.5, weight: .medium, voice: .rounded, relativeTo: .caption2))
                            .foregroundStyle(CadenceColors.inkMuted)
                    }
                }
            }
        }
    }

    private func legendDot(color: Color, text: String) -> some View {
        HStack(spacing: 3) {
            Circle()
                .fill(color.opacity(0.8))
                .frame(width: 6, height: 6)
            Text(text)
                .font(CadenceFonts.font(size: 9.5, weight: .semibold, voice: .rounded, relativeTo: .caption2))
                .foregroundStyle(CadenceColors.inkMuted)
        }
    }
}
