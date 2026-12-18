import Foundation
import UIKit
import CoreGraphics
import CadenceCore
import CadenceDesignSystem

/// Pixel-exact native CoreGraphics renderer for Cadence's 1080×1920 (9:16) Peloton Ride Receipt
/// and Transparent Photo Overlay cards — 1:1 visual parity with `src/utils/renderTelemetryCard.ts`.
public enum ShareTelemetryCardRenderer {
    public static let canvasWidth: CGFloat = 1080
    public static let canvasHeight: CGFloat = 1920
    public static let canvasSize = CGSize(width: canvasWidth, height: canvasHeight)

    private static let ticketX: CGFloat = 44
    private static let ticketY: CGFloat = 240
    private static let ticketWidth: CGFloat = 992
    private static let ticketHeight: CGFloat = 1440
    private static let ticketRadius: CGFloat = 64

    private static let notchY: CGFloat = 890
    private static let notchRadius: CGFloat = 34
    private static let notchLeftCX: CGFloat = 44
    private static let notchRightCX: CGFloat = 1036

    // Palette matching DESIGN_SYSTEM.md & renderTelemetryCard.ts
    private static let colorCanvas = uiColor("#E5E3DD")
    private static let colorCard = uiColor("#FFFFFF")
    private static let colorPod = uiColor("#F4F3EF")
    private static let colorChip = uiColor("#EBE9E3")
    private static let colorInk = uiColor("#111111")
    private static let colorInkMuted = uiColor("#66645E")
    private static let colorUnit = uiColor("#84848C")
    private static let colorLaneDash = uiColor("#D5D3CD")
    private static let colorDivider = uiColor("#EBE9E3")
    private static let colorPodHairline = uiColor("#E2E0D8")
    private static let colorRibbonGreen = uiColor("#94A814")
    private static let colorRibbonGlow = UIColor(red: 163 / 255, green: 179 / 255, blue: 0 / 255, alpha: 0.18)
    private static let colorVolt = uiColor("#F2F455")
    private static let colorStamp = uiColor("#DCDBD6")
    private static let colorBeaconGreen = uiColor("#3D9A00")

    /// Renders a crisp 1080×1920 `UIImage` (preserving full alpha transparency in `.transparent` mode).
    public static func renderImage(
        data: ShareTelemetryCardData,
        mode: ShareTelemetryCardMode = .solid,
        lang: CadenceLang = .en
    ) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = (mode == .solid)
        format.preferredRange = .standard

        let renderer = UIGraphicsImageRenderer(size: canvasSize, format: format)
        return renderer.image { rendererCtx in
            let ctx = rendererCtx.cgContext
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldAntialias(true)
            ctx.interpolationQuality = .high

            drawTicketGeometry(ctx: ctx, mode: mode)
            drawTopMetricChips(ctx: ctx, data: data)
            drawPassportStamp(ctx: ctx)
            drawTitleAndDate(ctx: ctx, data: data)
            drawTopRouteTrace(ctx: ctx, data: data)
            drawPhysicsLedger(ctx: ctx, data: data, lang: lang)
            drawBottomFooterPod(ctx: ctx, data: data, lang: lang)
        }
    }

    /// Renders lossless 1080×1920 PNG data ready for Photos, ShareLink, Pasteboard, or Instagram Stories.
    public static func renderPNGData(
        data: ShareTelemetryCardData,
        mode: ShareTelemetryCardMode = .solid,
        lang: CadenceLang = .en
    ) -> Data? {
        renderImage(data: data, mode: mode, lang: lang).pngData()
    }

    // MARK: - 1. Ticket Geometry & Perforation

    private static func drawTicketGeometry(ctx: CGContext, mode: ShareTelemetryCardMode) {
        ctx.saveGState()

        if mode == .transparent {
            ctx.clear(CGRect(origin: .zero, size: canvasSize))
        } else {
            ctx.setFillColor(colorCanvas.cgColor)
            ctx.fill(CGRect(origin: .zero, size: canvasSize))
        }

        let ticketRect = CGRect(x: ticketX, y: ticketY, width: ticketWidth, height: ticketHeight)
        let ticketPath = UIBezierPath(roundedRect: ticketRect, cornerRadius: ticketRadius).cgPath

        // White Ticket Card + soft ambient shadow
        ctx.saveGState()
        ctx.setShadow(
            offset: CGSize(width: 0, height: 12),
            blur: 32,
            color: UIColor.black.withAlphaComponent(0.08).cgColor
        )
        ctx.addPath(ticketPath)
        ctx.setFillColor(colorCard.cgColor)
        ctx.fillPath()
        ctx.restoreGState()

        // Semicircular ticket perforation cutouts at y = 890
        let leftNotchRect = CGRect(
            x: notchLeftCX - notchRadius,
            y: notchY - notchRadius,
            width: notchRadius * 2,
            height: notchRadius * 2
        )
        let rightNotchRect = CGRect(
            x: notchRightCX - notchRadius,
            y: notchY - notchRadius,
            width: notchRadius * 2,
            height: notchRadius * 2
        )

        ctx.saveGState()
        if mode == .transparent {
            ctx.setBlendMode(.clear)
            ctx.setFillColor(UIColor.clear.cgColor)
        } else {
            ctx.setFillColor(colorCanvas.cgColor)
        }
        ctx.fillEllipse(in: leftNotchRect)
        ctx.fillEllipse(in: rightNotchRect)
        ctx.restoreGState()

        // Horizontal dashed lane-divider (x = 96...984)
        ctx.saveGState()
        ctx.setStrokeColor(colorLaneDash.cgColor)
        ctx.setLineWidth(4)
        ctx.setLineCap(.round)
        ctx.setLineDash(phase: 0, lengths: [18, 16])
        ctx.move(to: CGPoint(x: 96, y: notchY))
        ctx.addLine(to: CGPoint(x: 984, y: notchY))
        ctx.strokePath()
        ctx.restoreGState()

        ctx.restoreGState()
    }

    // MARK: - 2. Top-Left Metric Chips

    private static func drawTopMetricChips(ctx: CGContext, data: ShareTelemetryCardData) {
        ctx.saveGState()

        let chipsY: CGFloat = 320
        let chipHeight: CGFloat = 48
        let chipRadius: CGFloat = chipHeight / 2
        let gap: CGFloat = 14

        let items = [
            String(format: "%.1f km", data.distanceKm),
            "+\(data.elevationGainM) m",
            "\(data.avgPowerWatts) W",
        ]

        let font = CadenceFonts.fixedUIFont(size: 22, weight: .bold, voice: .rounded, tabular: true)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: colorInk,
        ]

        var curX: CGFloat = 116
        for label in items {
            let textSize = (label as NSString).size(withAttributes: attrs)
            let chipW = ceil(textSize.width) + 48
            let rect = CGRect(x: curX, y: chipsY, width: chipW, height: chipHeight)

            let pillPath = UIBezierPath(roundedRect: rect, cornerRadius: chipRadius).cgPath
            ctx.addPath(pillPath)
            ctx.setFillColor(colorChip.cgColor)
            ctx.fillPath()

            let textRect = CGRect(
                x: curX + (chipW - textSize.width) / 2,
                y: chipsY + (chipHeight - textSize.height) / 2,
                width: textSize.width,
                height: textSize.height
            )
            (label as NSString).draw(in: textRect, withAttributes: attrs)

            curX += chipW + gap
        }

        ctx.restoreGState()
    }

    // MARK: - 3. Top-Right Serrated Passport Stamp

    private static func drawPassportStamp(ctx: CGContext) {
        ctx.saveGState()

        let ticketRect = CGRect(x: ticketX, y: ticketY, width: ticketWidth, height: ticketHeight)
        ctx.addPath(UIBezierPath(roundedRect: ticketRect, cornerRadius: ticketRadius).cgPath)
        ctx.clip()

        ctx.translateBy(x: 875, y: 385)
        ctx.rotate(by: -15.0 * .pi / 180.0)

        // 1. Outer scalloped seal (r = 165, 36 teeth)
        let outerR: CGFloat = 165
        let teeth = 36
        let toothDepth: CGFloat = 5.5
        let angleStep = (.pi * 2.0) / CGFloat(teeth)

        ctx.setStrokeColor(colorStamp.cgColor)
        ctx.setLineWidth(2.5)
        ctx.beginPath()

        for i in 0..<teeth {
            let a1 = CGFloat(i) * angleStep
            let a2 = CGFloat(i + 1) * angleStep
            let am = (CGFloat(i) + 0.5) * angleStep

            let p1 = CGPoint(x: outerR * cos(a1), y: outerR * sin(a1))
            let p2 = CGPoint(x: outerR * cos(a2), y: outerR * sin(a2))
            let cp = CGPoint(x: (outerR + toothDepth) * cos(am), y: (outerR + toothDepth) * sin(am))

            if i == 0 {
                ctx.move(to: p1)
            }
            ctx.addQuadCurve(to: p2, control: cp)
        }
        ctx.closePath()
        ctx.strokePath()

        // 2. Two concentric inner rings (r = 146 & r = 96)
        ctx.setLineWidth(2.0)
        ctx.strokeEllipse(in: CGRect(x: -146, y: -146, width: 292, height: 292))
        ctx.strokeEllipse(in: CGRect(x: -96, y: -96, width: 192, height: 192))

        // 3. Curved circular stamp text along r = 120
        let textRadius: CGFloat = 120
        let stampText = "• Cadence - Nutrition - Weather / Aerodynamics "
        let stampFont = CadenceFonts.fixedUIFont(size: 20, weight: .heavy, voice: .rounded)
        let stampAttrs: [NSAttributedString.Key: Any] = [
            .font: stampFont,
            .foregroundColor: colorStamp,
        ]

        var currentAngle: CGFloat = -.pi / 2.0 - 0.2
        for ch in stampText {
            let s = String(ch) as NSString
            let size = s.size(withAttributes: stampAttrs)
            let charAngle = (size.width / textRadius) * 1.04
            let midAngle = currentAngle + charAngle / 2.0

            ctx.saveGState()
            ctx.rotate(by: midAngle)
            ctx.translateBy(x: 0, y: -textRadius)
            s.draw(
                at: CGPoint(x: -size.width / 2.0, y: -size.height / 2.0),
                withAttributes: stampAttrs
            )
            ctx.restoreGState()

            currentAngle += charAngle
        }

        // 4. Center minimal geometric cyclist glyph
        ctx.setStrokeColor(colorStamp.cgColor)
        ctx.setFillColor(colorStamp.cgColor)
        ctx.setLineWidth(3.8)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        // Rear & front wheels (r = 14)
        ctx.strokeEllipse(in: CGRect(x: -26 - 14, y: 18 - 14, width: 28, height: 28))
        ctx.strokeEllipse(in: CGRect(x: 32 - 14, y: 18 - 14, width: 28, height: 28))

        // Bottom bracket pin
        ctx.fillEllipse(in: CGRect(x: 3 - 3.5, y: 18 - 3.5, width: 7, height: 7))

        // Rear triangle
        ctx.beginPath()
        ctx.move(to: CGPoint(x: -26, y: 18))
        ctx.addLine(to: CGPoint(x: 3, y: 18))
        ctx.addLine(to: CGPoint(x: -8, y: -4))
        ctx.addLine(to: CGPoint(x: -26, y: 18))
        ctx.strokePath()

        // Main triangle & fork
        ctx.beginPath()
        ctx.move(to: CGPoint(x: 3, y: 18))
        ctx.addLine(to: CGPoint(x: 20, y: -4))
        ctx.addLine(to: CGPoint(x: -8, y: -4))
        ctx.strokePath()

        ctx.beginPath()
        ctx.move(to: CGPoint(x: 20, y: -4))
        ctx.addLine(to: CGPoint(x: 32, y: 18))
        ctx.strokePath()

        // Rider head
        ctx.fillEllipse(in: CGRect(x: 26 - 9.5, y: -26 - 9.5, width: 19, height: 19))

        // Rider torso, arm & leg
        ctx.beginPath()
        ctx.move(to: CGPoint(x: -10, y: -3))
        ctx.addLine(to: CGPoint(x: 18, y: -16))
        ctx.addLine(to: CGPoint(x: 26, y: -5))
        ctx.strokePath()

        ctx.beginPath()
        ctx.move(to: CGPoint(x: -10, y: -3))
        ctx.addLine(to: CGPoint(x: 8, y: 4))
        ctx.addLine(to: CGPoint(x: 3, y: 18))
        ctx.strokePath()

        ctx.restoreGState()
    }

    // MARK: - 4. Centered Editorial Title & Uppercase Date

    private static func drawTitleAndDate(ctx: CGContext, data: ShareTelemetryCardData) {
        ctx.saveGState()

        let centerX: CGFloat = 540
        let maxTitleW: CGFloat = 860
        let lineHeight: CGFloat = 72
        let titleFont = CadenceFonts.fixedUIFont(size: 60, weight: .heavy, voice: .rounded)
        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: titleFont,
            .foregroundColor: colorInk,
        ]

        let lines = splitTitleLines(data.routeName, font: titleFont, maxWidth: maxTitleW)
        let startY: CGFloat = lines.count == 1 ? 520 : 495

        for (idx, line) in lines.enumerated() {
            let lineStr = line as NSString
            let size = lineStr.size(withAttributes: titleAttrs)
            let drawW = min(size.width, maxTitleW)
            let drawRect = CGRect(
                x: centerX - drawW / 2,
                y: startY + CGFloat(idx) * lineHeight,
                width: drawW,
                height: lineHeight
            )
            let para = NSMutableParagraphStyle()
            para.alignment = .center
            para.lineBreakMode = .byTruncatingTail
            var lineAttrs = titleAttrs
            lineAttrs[.paragraphStyle] = para
            lineStr.draw(in: drawRect, withAttributes: lineAttrs)
        }

        let titleBottomY = startY + CGFloat(lines.count) * lineHeight
        let dateY = titleBottomY + 20
        let dateFont = CadenceFonts.fixedUIFont(size: 21, weight: .medium, voice: .sharp)
        let datePara = NSMutableParagraphStyle()
        datePara.alignment = .center
        let dateAttrs: [NSAttributedString.Key: Any] = [
            .font: dateFont,
            .foregroundColor: colorInkMuted,
            .kern: 0.84,
            .paragraphStyle: datePara,
        ]
        let dateRect = CGRect(x: 90, y: dateY, width: 900, height: 32)
        (data.editorialDate as NSString).draw(in: dateRect, withAttributes: dateAttrs)

        ctx.restoreGState()
    }

    private static func splitTitleLines(_ title: String, font: UIFont, maxWidth: CGFloat) -> [String] {
        let attrs: [NSAttributedString.Key: Any] = [.font: font]

        if title.contains("\n") {
            let parts = title
                .components(separatedBy: "\n")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            return Array(parts.prefix(2))
        }

        if let parenRange = title.range(of: "("),
           parenRange.lowerBound > title.startIndex,
           (title as NSString).size(withAttributes: attrs).width > maxWidth {
            let first = String(title[..<parenRange.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            let second = String(title[parenRange.lowerBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
            return [first, second]
        }

        let words = title.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        guard let firstWord = words.first else { return [title] }

        var lines: [String] = []
        var curLine = firstWord
        for i in 1..<words.count {
            let candidate = "\(curLine) \(words[i])"
            if (candidate as NSString).size(withAttributes: attrs).width <= maxWidth {
                curLine = candidate
            } else {
                lines.append(curLine)
                curLine = words[i...].joined(separator: " ")
                break
            }
        }
        if !curLine.isEmpty {
            lines.append(curLine)
        }
        return Array(lines.prefix(2))
    }

    // MARK: - 5. Real GPX Route Trace & Yellow-Vest Badges

    private static func drawTopRouteTrace(ctx: CGContext, data: ShareTelemetryCardData) {
        let layout = ShareTelemetryEngine.projectRouteTrace(coordinates: data.coordinates)
        guard let firstPt = layout.points.first, let lastPt = layout.points.last else { return }

        ctx.saveGState()

        let badgeLeft = CGPoint(x: layout.badgeLeftX, y: layout.badgeLeftY)
        let badgeRight = CGPoint(x: layout.badgeRightX, y: layout.badgeRightY)

        let tracePath = CGMutablePath()
        tracePath.move(to: badgeLeft)
        tracePath.addLine(to: CGPoint(x: firstPt.x, y: firstPt.y))
        for pt in layout.points.dropFirst() {
            tracePath.addLine(to: CGPoint(x: pt.x, y: pt.y))
        }
        tracePath.addLine(to: badgeRight)
        _ = lastPt

        // Under-glow stroke
        ctx.saveGState()
        ctx.addPath(tracePath)
        ctx.setStrokeColor(colorRibbonGlow.cgColor)
        ctx.setLineWidth(10)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.strokePath()
        ctx.restoreGState()

        // Main GPX ribbon stroke
        ctx.saveGState()
        ctx.addPath(tracePath)
        ctx.setStrokeColor(colorRibbonGreen.cgColor)
        ctx.setLineWidth(5)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.strokePath()
        ctx.restoreGState()

        let badgeR: CGFloat = 28

        // Left Start Badge (Yellow-Vest circle + filled pennant flag)
        drawYellowVestBadgeCircle(ctx: ctx, center: badgeLeft, radius: badgeR)
        let poleX = badgeLeft.x - 6
        let poleTopY = badgeLeft.y - 11
        let poleBottomY = badgeLeft.y + 12

        ctx.setStrokeColor(colorInk.cgColor)
        ctx.setLineWidth(2.5)
        ctx.setLineCap(.round)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: poleX, y: poleTopY))
        ctx.addLine(to: CGPoint(x: poleX, y: poleBottomY))
        ctx.strokePath()

        ctx.setFillColor(colorInk.cgColor)
        ctx.fillEllipse(in: CGRect(x: poleX - 1.8, y: poleTopY - 1.8, width: 3.6, height: 3.6))

        let flagTopY = poleTopY + 1
        let flagBottomY = poleTopY + 13
        ctx.beginPath()
        ctx.move(to: CGPoint(x: poleX, y: flagTopY))
        ctx.addLine(to: CGPoint(x: badgeLeft.x + 9, y: (flagTopY + flagBottomY) / 2))
        ctx.addLine(to: CGPoint(x: poleX, y: flagBottomY))
        ctx.closePath()
        ctx.fillPath()

        // Right Finish Badge (Yellow-Vest circle + crisp play triangle)
        drawYellowVestBadgeCircle(ctx: ctx, center: badgeRight, radius: badgeR)
        ctx.setFillColor(colorInk.cgColor)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: badgeRight.x - 5, y: badgeRight.y - 9))
        ctx.addLine(to: CGPoint(x: badgeRight.x + 9, y: badgeRight.y))
        ctx.addLine(to: CGPoint(x: badgeRight.x - 5, y: badgeRight.y + 9))
        ctx.closePath()
        ctx.fillPath()

        ctx.restoreGState()
    }

    private static func drawYellowVestBadgeCircle(ctx: CGContext, center: CGPoint, radius: CGFloat) {
        let rect = CGRect(
            x: center.x - radius,
            y: center.y - radius,
            width: radius * 2,
            height: radius * 2
        )
        ctx.setFillColor(colorVolt.cgColor)
        ctx.fillEllipse(in: rect)
        ctx.setStrokeColor(colorRibbonGreen.cgColor)
        ctx.setLineWidth(2.5)
        ctx.strokeEllipse(in: rect)
    }

    // MARK: - 6. Enriched 4-Row Middle Receipt Ledger

    private static func drawPhysicsLedger(ctx: CGContext, data: ShareTelemetryCardData, lang: CadenceLang) {
        ctx.saveGState()
        let isFr = lang == .fr

        let startY: CGFloat = 935
        let rowHeight: CGFloat = 112

        struct LedgerRow {
            let title: String
            let caption: String
            let value: String
            let unit: String
        }

        let rows: [LedgerRow] = [
            LedgerRow(
                title: isFr ? "EFFET DU VENT" : "WIND IMPACT",
                caption: isFr ? "Résistance aérodynamique du vent" : "Aero wind resistance",
                value: data.signedWindTaxString,
                unit: "WATTS"
            ),
            LedgerRow(
                title: isFr ? "GLUCIDES" : "CARB BURN",
                caption: isFr ? "Dépense horaire estimée" : "Hourly carb energy",
                value: "\(data.carbBurnGramsPerHour)",
                unit: "G/H"
            ),
            LedgerRow(
                title: isFr ? "DENSITÉ DE L’AIR" : "AIR DENSITY",
                caption: isFr ? "Densité atmosphérique locale (ρ)" : "Local air density (ρ)",
                value: String(format: "%.2f", data.airDensityRho),
                unit: "KG/M³"
            ),
            LedgerRow(
                title: isFr ? "ZONE D’EFFORT" : "EFFORT ZONE",
                caption: "",
                value: "\(data.avgPowerWatts)",
                unit: "W"
            ),
        ]

        let titleFont = CadenceFonts.fixedUIFont(size: 22, weight: .bold, voice: .sharp)
        let captionFont = CadenceFonts.fixedUIFont(size: 19, weight: .medium, voice: .sharp)
        let numberFont = CadenceFonts.fixedUIFont(size: 68, weight: .heavy, voice: .rounded, tabular: true)
        let unitFont = CadenceFonts.fixedUIFont(size: 22, weight: .semibold, voice: .sharp)
        let zoneFont = CadenceFonts.fixedUIFont(size: 24, weight: .bold, voice: .rounded)

        let titleAttrs: [NSAttributedString.Key: Any] = [.font: titleFont, .foregroundColor: colorInk]
        let captionAttrs: [NSAttributedString.Key: Any] = [.font: captionFont, .foregroundColor: colorUnit]
        let numberAttrs: [NSAttributedString.Key: Any] = [.font: numberFont, .foregroundColor: colorInk]
        let unitAttrs: [NSAttributedString.Key: Any] = [.font: unitFont, .foregroundColor: colorUnit]

        for (i, row) in rows.enumerated() {
            let rowY = startY + CGFloat(i) * rowHeight
            let baselineY = rowY + 74

            if i < 3 {
                drawAlphabetic(row.title, atX: 100, baselineY: rowY + 44, font: titleFont, attrs: titleAttrs)
                drawAlphabetic(row.caption, atX: 100, baselineY: rowY + 72, font: captionFont, attrs: captionAttrs)
            } else {
                drawAlphabetic(row.title, atX: 100, baselineY: rowY + 34, font: titleFont, attrs: titleAttrs)

                let zone = data.powerZone
                let zoneLabel = zone.label(lang: lang)
                let zoneTextAttrs: [NSAttributedString.Key: Any] = [
                    .font: zoneFont,
                    .foregroundColor: uiColor(zone.textHex),
                ]
                let zoneSize = (zoneLabel as NSString).size(withAttributes: zoneTextAttrs)
                let pillRect = CGRect(
                    x: 100,
                    y: rowY + 46,
                    width: ceil(zoneSize.width) + 36,
                    height: 46
                )
                let pillPath = UIBezierPath(roundedRect: pillRect, cornerRadius: 23).cgPath

                ctx.addPath(pillPath)
                ctx.setFillColor(uiColor(zone.backgroundHex).cgColor)
                ctx.fillPath()

                ctx.addPath(pillPath)
                ctx.setStrokeColor(uiColor(zone.ringHex).cgColor)
                ctx.setLineWidth(2)
                ctx.strokePath()

                let zoneTextOrigin = CGPoint(
                    x: pillRect.minX + (pillRect.width - zoneSize.width) / 2,
                    y: pillRect.minY + (pillRect.height - zoneSize.height) / 2
                )
                (zoneLabel as NSString).draw(at: zoneTextOrigin, withAttributes: zoneTextAttrs)
            }

            // Right-aligned big metric number at x = 855
            let numWidth = (row.value as NSString).size(withAttributes: numberAttrs).width
            drawAlphabetic(row.value, atX: 855 - numWidth, baselineY: baselineY, font: numberFont, attrs: numberAttrs)

            // Left-aligned unit at x = 875
            drawAlphabetic(row.unit, atX: 875, baselineY: baselineY - 4, font: unitFont, attrs: unitAttrs)

            // Divider line under rows 0, 1, 2
            if i < 3 {
                ctx.saveGState()
                ctx.setStrokeColor(colorDivider.cgColor)
                ctx.setLineWidth(2)
                ctx.move(to: CGPoint(x: 100, y: rowY + rowHeight))
                ctx.addLine(to: CGPoint(x: 980, y: rowY + rowHeight))
                ctx.strokePath()
                ctx.restoreGState()
            }
        }

        ctx.restoreGState()
    }

    // MARK: - 7. 3-Column Peloton Summary Pod

    private static func drawBottomFooterPod(ctx: CGContext, data: ShareTelemetryCardData, lang: CadenceLang) {
        ctx.saveGState()
        let isFr = lang == .fr

        let podRect = CGRect(x: 92, y: 1430, width: 896, height: 196)
        ctx.addPath(UIBezierPath(roundedRect: podRect, cornerRadius: 32).cgPath)
        ctx.setFillColor(colorPod.cgColor)
        ctx.fillPath()

        // Two vertical 2px #E2E0D8 hairlines
        ctx.setStrokeColor(colorPodHairline.cgColor)
        ctx.setLineWidth(2)
        ctx.move(to: CGPoint(x: 391, y: 1466))
        ctx.addLine(to: CGPoint(x: 391, y: 1590))
        ctx.move(to: CGPoint(x: 689, y: 1466))
        ctx.addLine(to: CGPoint(x: 689, y: 1590))
        ctx.strokePath()

        struct PodCol {
            let x: CGFloat
            let label: String
            let value: String
            let subLabel: String
            let valueColor: UIColor
        }

        let columns: [PodCol] = [
            PodCol(
                x: 136,
                label: isFr ? "TRAVAIL TOTAL" : "TOTAL WORK",
                value: "\(data.totalWorkKj) kJ",
                subLabel: isFr ? "Énergie dépensée" : "Energy spent",
                valueColor: colorInk
            ),
            PodCol(
                x: 425,
                label: isFr ? "HYDRATATION" : "HYDRATION",
                value: data.bottlesLabel(lang: lang),
                subLabel: isFr ? "~\(data.bottleVolumeMl) ml par bidon" : "~\(data.bottleVolumeMl) ml / bottle",
                valueColor: colorInk
            ),
            PodCol(
                x: 715,
                label: isFr ? "RAVITAILLEMENT" : "FUELING",
                value: isFr ? "Prêt" : "Ready",
                subLabel: isFr ? "Plan vérifié" : "Plan ready",
                valueColor: colorBeaconGreen
            ),
        ]

        let labelFont = CadenceFonts.fixedUIFont(size: 18, weight: .semibold, voice: .sharp)
        let valueFont = CadenceFonts.fixedUIFont(size: 44, weight: .heavy, voice: .rounded, tabular: true)
        let subFont = CadenceFonts.fixedUIFont(size: 18, weight: .medium, voice: .sharp)

        let labelAttrs: [NSAttributedString.Key: Any] = [.font: labelFont, .foregroundColor: colorInkMuted]
        let subAttrs: [NSAttributedString.Key: Any] = [.font: subFont, .foregroundColor: colorUnit]

        for col in columns {
            let valueAttrs: [NSAttributedString.Key: Any] = [.font: valueFont, .foregroundColor: col.valueColor]
            drawAlphabetic(col.label, atX: col.x, baselineY: podRect.minY + 50, font: labelFont, attrs: labelAttrs)
            drawAlphabetic(col.value, atX: col.x, baselineY: podRect.minY + 110, font: valueFont, attrs: valueAttrs)
            drawAlphabetic(col.subLabel, atX: col.x, baselineY: podRect.minY + 148, font: subFont, attrs: subAttrs)
        }

        // Subtle organic attribution mark in ticket footer band (y = 1626..1680)
        let brandText = "CADENCE  ·  ridecadence.cc"
        let brandFont = CadenceFonts.fixedUIFont(size: 17, weight: .semibold, voice: .rounded)
        let brandAttrs: [NSAttributedString.Key: Any] = [.font: brandFont, .foregroundColor: colorUnit]
        let brandSize = (brandText as NSString).size(withAttributes: brandAttrs)
        let brandX = (canvasSize.width - brandSize.width) / 2.0
        drawAlphabetic(brandText, atX: brandX, baselineY: 1659, font: brandFont, attrs: brandAttrs)

        ctx.restoreGState()
    }

    // MARK: - Helpers

    private static func drawAlphabetic(
        _ text: String,
        atX x: CGFloat,
        baselineY: CGFloat,
        font: UIFont,
        attrs: [NSAttributedString.Key: Any]
    ) {
        let topY = baselineY - font.ascender
        (text as NSString).draw(at: CGPoint(x: x, y: topY), withAttributes: attrs)
    }

    private static func uiColor(_ hex: String) -> UIColor {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r = CGFloat((int >> 16) & 0xFF) / 255.0
        let g = CGFloat((int >> 8) & 0xFF) / 255.0
        let b = CGFloat(int & 0xFF) / 255.0
        return UIColor(red: r, green: g, blue: b, alpha: 1.0)
    }
}
