import SwiftUI
import CadenceCore

/// Route-ordered road surface breakdown bar (`paved` sky blue, `gravel` amber + `PaintHatch`,
/// `singletrack` rose + `PaintHatch`) with tire suitability verdict and zero-shift selection ring.
public struct SurfaceProfileBarView: View {
    private let breakdown: SurfaceBreakdown
    private let lang: CadenceLang
    private let activeSegmentId: String?
    private let bare: Bool
    private let onSelectSegment: ((SurfaceSegment?) -> Void)?

    public init(
        breakdown: SurfaceBreakdown,
        lang: CadenceLang = .en,
        activeSegmentId: String? = nil,
        bare: Bool = false,
        onSelectSegment: ((SurfaceSegment?) -> Void)? = nil
    ) {
        self.breakdown = breakdown
        self.lang = lang
        self.activeSegmentId = activeSegmentId
        self.bare = bare
        self.onSelectSegment = onSelectSegment
    }

    private var isFr: Bool { lang == .fr }

    private var fitTheme: LayeredTokenTheme {
        switch breakdown.suitability.overallLevel {
        case .ideal: return .emerald
        case .goodWithCare: return .amber
        case .technicalCaution: return .rose
        }
    }

    private var verdictCopy: String {
        switch breakdown.suitability.overallLevel {
        case .ideal:
            return isFr ? "Parfait pour ce parcours." : "A perfect match for this route."
        case .goodWithCare:
            return isFr ? "Passe partout — prudence sur les secteurs techniques." : "Will cope — take care on technical sectors."
        case .technicalCaution:
            return isFr ? "Secteurs trop techniques — envisagez des pneus plus larges." : "Too technical in places — consider going wider."
        }
    }

    private func segmentColor(_ type: SurfaceType) -> Color {
        switch type {
        case .paved: return CadenceColors.adaptive(lightHex: "#0EA5E9", darkHex: "#38BDF8")
        case .gravel: return CadenceColors.adaptive(lightHex: "#F59E0B", darkHex: "#FBBF24")
        case .singletrack: return CadenceColors.adaptive(lightHex: "#F43F5E", darkHex: "#FB7185")
        }
    }

    private func surfaceTitle(_ type: SurfaceType) -> String {
        switch type {
        case .paved: return isFr ? "Bitume" : "Paved"
        case .gravel: return "Gravel"
        case .singletrack: return isFr ? "Sentier" : "Singletrack"
        }
    }

    public var body: some View {
        let content = VStack(alignment: .leading, spacing: 14) {
            // Tire verdict header
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(isFr ? "VOS PNEUS" : "YOUR TIRES")
                        .cadenceFont(.eyebrow)
                        .tracking(1.4)
                        .foregroundStyle(CadenceColors.inkMuted)
                    Text("\(Int(breakdown.suitability.tireWidthMm))c \(breakdown.suitability.isTubeless ? "Tubeless" : (isFr ? "Chambre" : "Tubes"))")
                        .cadenceFont(.sectionHeading)
                        .foregroundStyle(CadenceColors.ink)
                    Text(verdictCopy)
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceColors.inkSecondary)
                }
                Spacer(minLength: 8)
                CadenceBadge(
                    "\(Int(breakdown.suitability.scorePct))% \(isFr ? "adapté" : "fit")",
                    theme: fitTheme,
                    systemImage: breakdown.suitability.overallLevel == .ideal ? "checkmark.shield.fill" : "exclamationmark.triangle.fill",
                    size: .sm
                )
            }

            // Route-ordered pill track
            GeometryReader { geo in
                let totalSpan = max(1.0, breakdown.segments.reduce(0.0) { $0 + max(0.5, $1.endPct - $1.startPct) })
                let gapCount = max(0, breakdown.segments.count - 1)
                let usableWidth = max(1, geo.size.width - CGFloat(gapCount) * 2.0 - 6.0)

                HStack(spacing: 2) {
                    ForEach(breakdown.segments) { seg in
                        let span = max(0.5, seg.endPct - seg.startPct)
                        let width = max(6, usableWidth * CGFloat(span / totalSpan))
                        let isSelected = activeSegmentId == seg.id

                        Button {
                            Task { @MainActor in
                                CadenceHaptics.selection()
                            }
                            onSelectSegment?(isSelected ? nil : seg)
                        } label: {
                            ZStack {
                                Capsule()
                                    .fill(segmentColor(seg.type))
                                if seg.type != .paved {
                                    PaintHatch()
                                        .clipShape(Capsule())
                                }
                            }
                            .frame(width: width, height: 18)
                            .overlay(
                                Capsule()
                                    .strokeBorder(isSelected ? CadenceColors.ink : .clear, lineWidth: 2)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(surfaceTitle(seg.type)), km \(Int(seg.startKm)) to \(Int(seg.endKm))")
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
                .padding(3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CadenceColors.chip)
                .clipShape(Capsule())
            }
            .frame(height: 24)

            // 3-column composition legend
            HStack(spacing: 12) {
                legendItem(type: .paved, pct: breakdown.pavedPct, km: breakdown.pavedKm)
                legendItem(type: .gravel, pct: breakdown.gravelPct, km: breakdown.gravelKm)
                legendItem(type: .singletrack, pct: breakdown.singletrackPct, km: breakdown.singletrackKm)
            }
        }

        if bare {
            content
        } else {
            ConcentricPod {
                content
            }
        }
    }

    private func legendItem(type: SurfaceType, pct: Double, km: Double) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(segmentColor(type))
                .frame(width: 8, height: 8)
            VStack(alignment: .leading, spacing: 1) {
                Text("\(surfaceTitle(type)) \(Int(pct.rounded()))%")
                    .cadenceFont(.caption, voice: .rounded)
                    .foregroundStyle(CadenceColors.ink)
                Text(String(format: "%.1f km", km))
                    .cadenceFont(.eyebrow)
                    .foregroundStyle(CadenceColors.inkMuted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
