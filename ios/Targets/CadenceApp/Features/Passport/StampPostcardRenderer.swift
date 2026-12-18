import SwiftUI
import UIKit
import CadenceCore
import CadenceDesignSystem

/// Renders a crisp 1080×1350 (4:5) collectible Passport Stamp Postcard PNG using SwiftUI `ImageRenderer`,
/// ready for native iOS Share Sheet, Messages, Strava, or saving to Photos.
@MainActor
public enum StampPostcardRenderer {
    public static func renderImage(
        stamp: RidePassportStamp,
        style: PassportStampStyle,
        ink: PassportInkColor,
        finish: PassportInkFinish = .glossy,
        note: String,
        mood: PassportRideMood?,
        riderName: String,
        passportNumber: String,
        lang: CadenceLang
    ) -> UIImage? {
        let cardView = StampPostcardCanvasView(
            stamp: stamp,
            style: style,
            ink: ink,
            finish: finish,
            note: note,
            mood: mood,
            riderName: riderName,
            passportNumber: passportNumber,
            lang: lang
        )
        .environment(\.colorScheme, .light)

        let renderer = ImageRenderer(content: cardView)
        renderer.scale = 2.0 // 540×675 pt @2x = 1080×1350 px crisp retina output
        renderer.proposedSize = ProposedViewSize(width: 540, height: 675)
        return renderer.uiImage
    }

    public static func writeTemporaryPNG(
        stamp: RidePassportStamp,
        style: PassportStampStyle,
        ink: PassportInkColor,
        finish: PassportInkFinish = .glossy,
        note: String,
        mood: PassportRideMood?,
        riderName: String,
        passportNumber: String,
        lang: CadenceLang
    ) -> URL? {
        guard let image = renderImage(
            stamp: stamp,
            style: style,
            ink: ink,
            finish: finish,
            note: note,
            mood: mood,
            riderName: riderName,
            passportNumber: passportNumber,
            lang: lang
        ),
        let data = image.pngData() else {
            return nil
        }

        let safeSlug = stamp.serialCode.lowercased().replacingOccurrences(of: " ", with: "-")
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("cadence-stamp-\(safeSlug).png")
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }
}

private struct StampPostcardCanvasView: View {
    let stamp: RidePassportStamp
    let style: PassportStampStyle
    let ink: PassportInkColor
    let finish: PassportInkFinish
    let note: String
    let mood: PassportRideMood?
    let riderName: String
    let passportNumber: String
    let lang: CadenceLang

    private var isFr: Bool { lang == .fr }

    var body: some View {
        ZStack {
            // Outer warm stone frame
            CadenceColors.hex("#E5E3DD")

            // Inner cotton passport sheet
            VStack(spacing: 0) {
                // Folio Header
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(isFr ? "CARNET DE ROUTE · CADENCE" : "RIDE PASSPORT · CADENCE")
                            .font(CadenceFonts.font(size: 11, weight: .heavy, voice: .rounded, relativeTo: .caption2))
                            .tracking(1.4)
                            .foregroundStyle(CadenceColors.hex("#66645E"))
                        Text(riderName)
                            .font(CadenceFonts.font(size: 15, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                            .foregroundStyle(CadenceColors.hex("#111111"))
                    }
                    Spacer()
                    Text(passportNumber)
                        .font(CadenceFonts.font(size: 11, weight: .bold, voice: .rounded, relativeTo: .caption2, tabular: true))
                        .foregroundStyle(CadenceColors.hex("#66645E"))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(CadenceColors.hex("#EFECE3"))
                        .clipShape(Capsule())
                }
                .padding(.bottom, 16)

                Rectangle()
                    .fill(CadenceColors.hex("#E5E0D3"))
                    .frame(height: 1)

                Spacer(minLength: 18)

                // Hero Vibrant Metric Stamp
                VintageStampArtworkView(
                    stamp: stamp,
                    styleOverride: style,
                    inkOverride: ink,
                    finishOverride: finish,
                    isGhost: false,
                    lang: lang,
                    applyNaturalTilt: true,
                    lightTilt: CGPoint(x: 0.28, y: -0.22)
                )
                .frame(maxWidth: 344, maxHeight: 256)
                .frame(height: 264)

                Spacer(minLength: 18)

                // Ride Title + Memory Note
                VStack(spacing: 8) {
                    Text(stamp.tripName)
                        .font(CadenceFonts.font(size: 22, weight: .bold, voice: .rounded, relativeTo: .title3))
                        .foregroundStyle(CadenceColors.hex("#111111"))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)

                    if let mood {
                        HStack(spacing: 5) {
                            CadenceKeylineIcon(mood.keylineIcon, size: 13)
                            Text(mood.label(lang: lang))
                                .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                        }
                        .foregroundStyle(CadenceColors.hex(ink.lightHex))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(CadenceColors.hex(ink.tintLightHex))
                        .clipShape(Capsule())
                    }

                    let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        Text("“\(trimmed)”")
                            .font(CadenceFonts.font(size: 14, weight: .medium, voice: .sharp, relativeTo: .body))
                            .italic()
                            .foregroundStyle(CadenceColors.hex("#3D3C38"))
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .padding(.horizontal, 16)
                    }
                }
                .padding(.bottom, 20)

                // Footer KPI Strip
                HStack(spacing: 10) {
                    statChip(label: isFr ? "Distance" : "Distance", value: stamp.formattedDistance)
                    statChip(label: isFr ? "Dénivelé" : "Climb", value: "+\(stamp.elevationGainM) m")
                    statChip(label: "Croissants", value: stamp.formattedCroissants, icon: .croissant)
                }

                if let scale = stamp.elevationScaleLabel {
                    Text(scale)
                        .font(CadenceFonts.font(size: 11.5, weight: .medium, voice: .sharp, relativeTo: .caption))
                        .foregroundStyle(CadenceColors.hex("#66645E"))
                        .padding(.top, 10)
                }

                Text("ridecadence.cc")
                    .font(CadenceFonts.font(size: 10.5, weight: .medium, voice: .sharp, relativeTo: .caption2))
                    .foregroundStyle(CadenceColors.hex("#84848C"))
                    .padding(.top, 8)
            }
            .padding(28)
            .background(CadenceColors.hex("#FAF8F2"))
            .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 34, style: .continuous)
                    .strokeBorder(CadenceColors.hex("#E4DFD2"), lineWidth: 1.5)
            )
            .padding(24)
            .shadow(color: .black.opacity(0.08), radius: 22, x: 0, y: 10)
        }
        .frame(width: 540, height: 675)
    }

    private func statChip(label: String, value: String, icon: CadenceIconName? = nil) -> some View {
        VStack(spacing: 3) {
            Text(label.uppercased())
                .font(CadenceFonts.font(size: 9.5, weight: .bold, voice: .rounded, relativeTo: .caption2))
                .tracking(0.8)
                .foregroundStyle(CadenceColors.hex("#66645E"))
            HStack(spacing: 4) {
                if let icon {
                    CadenceKeylineIcon(icon, size: 13)
                        .foregroundStyle(CadenceColors.hex("#3D3C38"))
                }
                Text(value)
                    .font(CadenceFonts.font(size: 15, weight: .bold, voice: .rounded, relativeTo: .subheadline, tabular: true))
                    .foregroundStyle(CadenceColors.hex("#111111"))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(CadenceColors.hex("#F2EFE6"))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
