import Foundation
import UIKit
import CadenceCore

public enum CadencePDFRenderer {
    /// Standard A4 dimensions in PDF points (210mm x 297mm @ 72 DPI)
    public static let a4Size = CGSize(width: 595.28, height: 841.89)
    /// Exact conversion from millimeters to PDF points (72 pt / 25.4 mm)
    public static let mmToPt: CGFloat = 72.0 / 25.4

    private static let ink = UIColor(red: 17 / 255, green: 24 / 255, blue: 39 / 255, alpha: 1)
    private static let muted = UIColor(red: 100 / 255, green: 116 / 255, blue: 139 / 255, alpha: 1)
    private static let rule = UIColor(red: 226 / 255, green: 232 / 255, blue: 240 / 255, alpha: 1)
    private static let tintBg = UIColor(red: 248 / 255, green: 250 / 255, blue: 252 / 255, alpha: 1)
    private static let amberBg = UIColor(red: 254 / 255, green: 243 / 255, blue: 199 / 255, alpha: 1)
    private static let accentLime = UIColor(red: 163 / 255, green: 230 / 255, blue: 53 / 255, alpha: 1)

    // MARK: - Printable A4 Ride Sheet PDF

    public static func renderA4RideSheet(
        trip: TripProfile,
        riderSpecs: RiderBikeSpecs,
        amenities: [StageAmenity],
        lang: CadenceLang
    ) -> Data {
        let isFr = lang == .fr
        let physics = PhysicsEngine.calculatePhysics(
            physics: trip.physics,
            route: trip.route,
            weather: trip.weather,
            lang: lang,
            ftpOverride: riderSpecs.ftpWatts,
            riderSpecs: riderSpecs
        )
        let activeStageDate: String? = {
            guard let stages = trip.stages, !stages.isEmpty else { return trip.departureDate }
            let idx = max(0, min(trip.activeStageIndex ?? 0, stages.count - 1))
            return stages[idx].departureDate.isEmpty ? trip.departureDate : stages[idx].departureDate
        }()
        let extraBuffer = Int(ArchetypeChipsEngine.getChipsExtraBufferMinutes(for: trip).rounded())
        let timeline = TimelineEngine.calculateReverseTimeline(
            route: trip.route,
            office: trip.office,
            weather: trip.weather,
            tripTag: trip.tag,
            destinationName: trip.route.destination ?? "",
            lang: lang,
            extraBufferMinutes: extraBuffer,
            customChips: trip.customChips ?? [],
            physicsSpeedOverride: ReverseTimelinePhysicsOverride(
                effectiveSpeedKmH: physics.effectiveSpeedKmH,
                calmSpeedKmH: physics.calmSpeedKmH,
                arriveAtMode: trip.arriveAtMode,
                departureTime: trip.departureTime,
                movingTimeSeconds: physics.movingTimeSeconds,
                logistics: trip.ruleSettings,
                pinnedAmenities: trip.pinnedAmenities,
                departureDate: activeStageDate,
                isMultiDayTour: (trip.stages?.count ?? 0) > 1
            ),
            riderSpecs: riderSpecs
        )
        let climbs = ClimbSplitsEngine.computeClimbSplitsAndFueling(
            trip,
            physicsResult: physics,
            lang: lang,
            riderSpecs: riderSpecs
        )
        let activeBike = BikeSpecsCatalog.getActiveBike(riderSpecs)
        let cargoKg = trip.physics.luggageWeightKg ?? trip.physics.gearWeightKg
        let pressure = TyrePressureEngine.calculate(TyrePressureInput(
            systemMassKg: riderSpecs.riderWeightKg + activeBike.weightKg + cargoKg,
            tireWidthMm: activeBike.tireWidthMm ?? 32,
            isTubeless: activeBike.isTubeless,
            pavedPct: activeBike.bikeCategory == .gravel ? 50 : 95,
            gravelPct: activeBike.bikeCategory == .gravel ? 45 : 5,
            singletrackPct: activeBike.bikeCategory == .mtb ? 60 : 0,
            bikeCategory: activeBike.bikeCategory,
            isHookless: activeBike.isHookless
        ))
        let rideHours = max(0.25, physics.movingTimeSeconds / 3600.0)
        let bidonSizeMl = Double(riderSpecs.bidonSizeMl ?? 650)
        let totalCarbsG = climbs.recommendedCarbsGPerHr * rideHours
        let totalFluidLiters = (Double(climbs.targetFluidMlPerHr) * rideHours) / 1000.0
        let totalBottlesNeeded = max(1, Int(ceil((Double(climbs.targetFluidMlPerHr) * rideHours) / max(300.0, bidonSizeMl))))

        let checklist = RideReadinessEngine.generateTripChecklist(
            tag: trip.tag,
            distanceKm: trip.route.distanceKm,
            weather: trip.weather,
            options: ChecklistGenerationOptions(
                lang: lang,
                customChips: trip.customChips ?? [],
                totalDays: max(1, trip.stages?.count ?? 1),
                isTubeless: activeBike.isTubeless,
                carbTargetGPerHr: climbs.recommendedCarbsGPerHr,
                nutritionPreference: riderSpecs.nutritionPreference,
                bidonSizeMl: riderSpecs.bidonSizeMl ?? 650,
                frameBottleSlots: riderSpecs.frameBottleSlots ?? 2,
                rideHours: rideHours
            ),
            riderSpecs: riderSpecs
        )

        let bounds = CGRect(origin: .zero, size: a4Size)
        let renderer = UIGraphicsPDFRenderer(bounds: bounds)

        return renderer.pdfData { ctx in
            let margin: CGFloat = 36
            let contentWidth = a4Size.width - margin * 2
            var y: CGFloat = margin
            var pageNumber = 1

            func drawPageFooter() {
                let footerY = a4Size.height - 24
                let footerText = "Cadence Ride Sheet · \(trip.name) · Page \(pageNumber)"
                drawText(
                    footerText,
                    at: CGPoint(x: margin, y: footerY),
                    width: contentWidth,
                    font: .systemFont(ofSize: 8.5, weight: .medium),
                    color: muted,
                    align: .right
                )
            }

            func startNewPage() {
                drawPageFooter()
                ctx.beginPage()
                pageNumber += 1
                y = margin
            }

            func ensureSpace(_ height: CGFloat) {
                if y + height > a4Size.height - 42 {
                    startNewPage()
                }
            }

            func drawSectionHeader(_ title: String) {
                ensureSpace(28)
                y += 8
                drawText(
                    title.uppercased(),
                    at: CGPoint(x: margin, y: y),
                    width: contentWidth,
                    font: .systemFont(ofSize: 9.5, weight: .bold),
                    color: muted
                )
                y += 14
                let linePath = UIBezierPath()
                linePath.move(to: CGPoint(x: margin, y: y))
                linePath.addLine(to: CGPoint(x: margin + contentWidth, y: y))
                rule.setStroke()
                linePath.lineWidth = 1
                linePath.stroke()
                y += 8
            }

            ctx.beginPage()

            // Top Banner
            let bannerRect = CGRect(x: margin, y: y, width: contentWidth, height: 68)
            let bannerPath = UIBezierPath(roundedRect: bannerRect, cornerRadius: 10)
            ink.setFill()
            bannerPath.fill()

            let subtitle = [
                trip.route.origin,
                trip.route.destination
            ].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " → ")

            drawText(
                "CADENCE · \(trip.tag.uppercased())",
                at: CGPoint(x: margin + 14, y: y + 10),
                width: contentWidth - 28,
                font: .systemFont(ofSize: 9, weight: .bold),
                color: accentLime
            )
            drawText(
                trip.name,
                at: CGPoint(x: margin + 14, y: y + 23),
                width: contentWidth - 28,
                font: .systemFont(ofSize: 17, weight: .bold),
                color: .white
            )
            let elevGainM = Int((trip.route.elevationGainM ?? 0).rounded())
            drawText(
                subtitle.isEmpty
                    ? String(format: "%.1f km · %d m D+", trip.route.distanceKm, elevGainM)
                    : "\(subtitle) · \(String(format: "%.1f km", trip.route.distanceKm)) · \(elevGainM) m D+",
                at: CGPoint(x: margin + 14, y: y + 46),
                width: contentWidth - 28,
                font: .systemFont(ofSize: 10, weight: .medium),
                color: UIColor(white: 0.85, alpha: 1)
            )
            y += 78

            // Summary KPIs Grid
            let movingH = Int(physics.movingTimeSeconds) / 3600
            let movingM = (Int(physics.movingTimeSeconds) % 3600) / 60
            let movingLabel = movingH > 0 ? "\(movingH)h \(String(format: "%02d", movingM))m" : "\(movingM)m"
            let kpis: [(String, String)] = [
                (isFr ? "Distance / D+" : "Distance / Elev", String(format: "%.1f km · %d m", trip.route.distanceKm, elevGainM)),
                (isFr ? "Temps roulé" : "Moving Time", "\(movingLabel) @ \(String(format: "%.1f", physics.effectiveSpeedKmH)) km/h"),
                (isFr ? "Départ → Arrivée" : "Depart → Finish", "\(timeline.hardDepartureTime) → \(timeline.gateArrivalTime)"),
                (isFr ? "Météo" : "Weather", "\(Int(trip.weather.temperatureC.rounded()))°C · \(Int(trip.weather.baseWindSpeedKmH.rounded())) km/h \(PhysicsEngine.degreesToCompassCardinal(trip.weather.windDirectionDegrees, lang: lang))"),
                (isFr ? "Effort" : "Effort", "\(Int(physics.legWatts.rounded())) W · \(Int(physics.ftpPercent.rounded()))% FTP"),
                (isFr ? "Pression pneus" : "Tyre Pressure", String(format: "%.1f / %.1f bar (%.0f / %.0f psi)", pressure.frontBar, pressure.rearBar, pressure.frontPsi, pressure.rearPsi))
            ]

            let colW = (contentWidth - 12) / 3
            for rowIdx in 0..<2 {
                ensureSpace(44)
                for colIdx in 0..<3 {
                    let idx = rowIdx * 3 + colIdx
                    let x = margin + CGFloat(colIdx) * (colW + 6)
                    let boxRect = CGRect(x: x, y: y, width: colW, height: 38)
                    tintBg.setFill()
                    UIBezierPath(roundedRect: boxRect, cornerRadius: 6).fill()
                    drawText(kpis[idx].0, at: CGPoint(x: x + 8, y: y + 6), width: colW - 16, font: .systemFont(ofSize: 8, weight: .semibold), color: muted)
                    drawText(kpis[idx].1, at: CGPoint(x: x + 8, y: y + 18), width: colW - 16, font: .systemFont(ofSize: 10, weight: .bold), color: ink)
                }
                y += 44
            }

            // Route Timeline
            drawSectionHeader(isFr ? "Chronologie du parcours" : "Route Timeline")
            for step in timeline.steps {
                ensureSpace(22)
                drawText(step.time, at: CGPoint(x: margin, y: y), width: 46, font: .monospacedDigitSystemFont(ofSize: 9.5, weight: .bold), color: ink)
                drawText(step.title, at: CGPoint(x: margin + 52, y: y), width: contentWidth - 140, font: .systemFont(ofSize: 9.5, weight: .semibold), color: ink)
                let detail = step.formattedDuration ?? step.location
                if !detail.isEmpty {
                    drawText(detail, at: CGPoint(x: margin + contentWidth - 88, y: y), width: 88, font: .systemFont(ofSize: 8.5, weight: .regular), color: muted, align: .right)
                }
                y += 17
            }

            // Pinned & Resupply Stops
            let pinnedIds = Set((trip.pinnedAmenities ?? []).map(\.id))
            let pinnedStops = amenities.filter { pinnedIds.contains($0.id) }
            let displayStops = pinnedStops.isEmpty ? Array(amenities.prefix(8)) : pinnedStops
            if !displayStops.isEmpty {
                drawSectionHeader(isFr ? "Ravitaillements & Points d'eau" : "Resupply & Water Stops")
                for stop in displayStops {
                    ensureSpace(20)
                    let pinMark = pinnedIds.contains(stop.id) ? "★ " : "• "
                    drawText(
                        String(format: "km %.1f", stop.routeKm),
                        at: CGPoint(x: margin, y: y),
                        width: 54,
                        font: .monospacedDigitSystemFont(ofSize: 9.5, weight: .bold),
                        color: ink
                    )
                    drawText(
                        "\(pinMark)\(stop.name) (\(stop.category.rawValue))",
                        at: CGPoint(x: margin + 58, y: y),
                        width: contentWidth - 130,
                        font: .systemFont(ofSize: 9.5, weight: .medium),
                        color: ink
                    )
                    if let hours = stop.openingHours, !hours.isEmpty {
                        drawText(hours, at: CGPoint(x: margin + contentWidth - 70, y: y), width: 70, font: .systemFont(ofSize: 8, weight: .regular), color: muted, align: .right)
                    }
                    y += 16
                }
            }

            // Climb Splits & Fueling
            drawSectionHeader(isFr ? "Cols & Nutrition" : "Climbs & Fueling")
            let fuelSummary = isFr
                ? String(format: "Cible glucides : %.0f g/h (Total %.0f g) · Hydratation : %.1f L (%d bidons)", climbs.recommendedCarbsGPerHr, totalCarbsG, totalFluidLiters, totalBottlesNeeded)
                : String(format: "Carb target: %.0f g/hr (Total %.0f g) · Hydration: %.1f L (%d bottles)", climbs.recommendedCarbsGPerHr, totalCarbsG, totalFluidLiters, totalBottlesNeeded)
            ensureSpace(24)
            drawText(fuelSummary, at: CGPoint(x: margin, y: y), width: contentWidth, font: .systemFont(ofSize: 9.5, weight: .semibold), color: ink)
            y += 18

            for climb in climbs.climbs {
                ensureSpace(20)
                let climbText = String(format: "%@ · km %.1f–%.1f · %.1f km @ %.1f%% (%d m D+)", climb.name, climb.startKm, climb.endKm, climb.lengthKm, climb.avgGradePct, climb.elevationGainM)
                drawText(climbText, at: CGPoint(x: margin, y: y), width: contentWidth - 110, font: .systemFont(ofSize: 9.5, weight: .medium), color: ink)
                drawText(climb.fuelingCue, at: CGPoint(x: margin + contentWidth - 108, y: y), width: 108, font: .systemFont(ofSize: 8.5, weight: .semibold), color: muted, align: .right)
                y += 16
            }

            // Packing & Kit Checklist
            drawSectionHeader(isFr ? "Équipement & Sécurité" : "Kit & Safety Checklist")
            let twoColW = (contentWidth - 14) / 2
            var col = 0
            for item in checklist.prefix(18) {
                if col == 0 {
                    ensureSpace(18)
                }
                let x = margin + CGFloat(col) * (twoColW + 14)
                drawText("☐  \(item.label)", at: CGPoint(x: x, y: y), width: twoColW, font: .systemFont(ofSize: 9, weight: .regular), color: ink)
                if col == 1 {
                    y += 15
                    col = 0
                } else {
                    col = 1
                }
            }
            if col == 1 { y += 15 }

            drawPageFooter()
        }
    }

    // MARK: - Real-Scale Top-Tube Stem Sticker PDF

    public static func renderStemStickerPDF(
        data: StemStickerData,
        preset: StemStickerPreset,
        copies: Int,
        showRuler: Bool,
        lang: CadenceLang
    ) -> Data {
        let isFr = lang == .fr
        let bounds = CGRect(origin: .zero, size: a4Size)
        let renderer = UIGraphicsPDFRenderer(bounds: bounds)
        let clampedCopies = max(1, min(2, copies))

        let stripW = CGFloat(preset.widthMm) * mmToPt
        let minStripH = CGFloat(preset.minHeightMm) * mmToPt
        let headerH: CGFloat = 54
        let metaH: CGFloat = 28
        let footerH: CGFloat = 24
        let rowH: CGFloat = 24
        let computedH = max(minStripH, headerH + metaH + CGFloat(data.rows.count) * rowH + footerH + 8)

        return renderer.pdfData { ctx in
            ctx.beginPage()

            let margin: CGFloat = 36
            var y: CGFloat = 32

            drawText(
                isFr ? "CADENCE · AUTOCOLLANT POTENCE (ÉCHELLE 1:1 — IMPRIMER À 100%)" : "CADENCE · TOP-TUBE STEM STICKER (REAL SCALE 1:1 — PRINT AT 100%)",
                at: CGPoint(x: margin, y: y),
                width: a4Size.width - margin * 2,
                font: .systemFont(ofSize: 9.5, weight: .bold),
                color: ink
            )
            y += 14
            drawText(
                "\(data.title) · \(isFr ? preset.labelFr : preset.labelEn) (\(preset.dimLabel))",
                at: CGPoint(x: margin, y: y),
                width: a4Size.width - margin * 2,
                font: .systemFont(ofSize: 9, weight: .medium),
                color: muted
            )
            y += 18

            // 5 cm / 50 mm Calibration Ruler
            if showRuler {
                let rulerW = 50.0 * mmToPt
                let rulerY = y
                let rulerPath = UIBezierPath()
                rulerPath.move(to: CGPoint(x: margin, y: rulerY + 12))
                rulerPath.addLine(to: CGPoint(x: margin + rulerW, y: rulerY + 12))
                for mm in stride(from: 0, through: 50, by: 5) {
                    let tx = margin + CGFloat(mm) * mmToPt
                    let tickH: CGFloat = (mm % 10 == 0) ? 10 : 5
                    rulerPath.move(to: CGPoint(x: tx, y: rulerY + 12 - tickH))
                    rulerPath.addLine(to: CGPoint(x: tx, y: rulerY + 12))
                }
                ink.setStroke()
                rulerPath.lineWidth = 0.8
                rulerPath.stroke()

                drawText(
                    isFr ? "5 cm (50 mm) — Vérifiez à la règle avant découpe" : "5 cm (50 mm) — Verify with a ruler before cutting",
                    at: CGPoint(x: margin + rulerW + 10, y: rulerY + 2),
                    width: a4Size.width - margin * 2 - rulerW - 10,
                    font: .systemFont(ofSize: 8, weight: .semibold),
                    color: muted
                )
                y += 26
            }

            // Draw 1 or 2 real-scale strips side-by-side
            let gap: CGFloat = 28
            for copyIdx in 0..<clampedCopies {
                let stripX = margin + CGFloat(copyIdx) * (stripW + gap)
                let stripRect = CGRect(x: stripX, y: y, width: stripW, height: computedH)
                if stripRect.maxX > a4Size.width - 20 { break }

                // Corner crop marks
                drawCropMarks(around: stripRect)

                // Outer border
                ink.setStroke()
                let border = UIBezierPath(rect: stripRect)
                border.lineWidth = 0.75
                border.stroke()

                var curY = y

                // Header band
                let headRect = CGRect(x: stripX, y: curY, width: stripW, height: headerH)
                ink.setFill()
                UIBezierPath(rect: headRect).fill()

                drawText(
                    data.title,
                    at: CGPoint(x: stripX + 4, y: curY + 3),
                    width: stripW - 8,
                    font: .systemFont(ofSize: 8.2, weight: .bold),
                    color: .white,
                    maxLines: 2
                )
                drawText(
                    String(format: "%.1f km · %d m D+ · %@", data.distanceKm, data.elevationGainM, data.movingLabel),
                    at: CGPoint(x: stripX + 4, y: curY + 26),
                    width: stripW - 8,
                    font: .monospacedDigitSystemFont(ofSize: 6.8, weight: .semibold),
                    color: accentLime
                )
                drawText(
                    "\(data.startTime) → \(data.finishHHMM)",
                    at: CGPoint(x: stripX + 4, y: curY + 38),
                    width: stripW - 8,
                    font: .monospacedDigitSystemFont(ofSize: 6.8, weight: .medium),
                    color: UIColor(white: 0.85, alpha: 1)
                )
                curY += headerH

                // Meta strip
                let metaRect = CGRect(x: stripX, y: curY, width: stripW, height: metaH)
                tintBg.setFill()
                UIBezierPath(rect: metaRect).fill()
                drawText(
                    data.fuelCueLine,
                    at: CGPoint(x: stripX + 4, y: curY + 3),
                    width: stripW - 8,
                    font: .systemFont(ofSize: 6.5, weight: .bold),
                    color: ink
                )
                drawText(
                    data.tyrePressureLine,
                    at: CGPoint(x: stripX + 4, y: curY + 14),
                    width: stripW - 8,
                    font: .systemFont(ofSize: 6.5, weight: .medium),
                    color: muted
                )
                curY += metaH

                // Cue rows
                for row in data.rows {
                    if curY + rowH > y + computedH - footerH { break }
                    let rowRect = CGRect(x: stripX, y: curY, width: stripW, height: rowH)
                    let isWarning = row.kind == "warning"
                    let isEmphasized = row.emphasis == true

                    if isWarning {
                        ink.setFill()
                        UIBezierPath(rect: rowRect).fill()
                    } else if isEmphasized {
                        amberBg.setFill()
                        UIBezierPath(rect: rowRect).fill()
                    }

                    let primaryColor: UIColor = isWarning ? .white : ink
                    let secondaryColor: UIColor = isWarning ? UIColor(white: 0.85, alpha: 1) : muted

                    let kmText = String(format: "%.0f", row.km)
                    drawText(
                        kmText,
                        at: CGPoint(x: stripX + 3, y: curY + 2),
                        width: 22,
                        font: .monospacedDigitSystemFont(ofSize: 7.5, weight: .bold),
                        color: primaryColor
                    )
                    if let eta = row.etaHHMM {
                        drawText(
                            eta,
                            at: CGPoint(x: stripX + 3, y: curY + 11),
                            width: 24,
                            font: .monospacedDigitSystemFont(ofSize: 5.5, weight: .regular),
                            color: secondaryColor
                        )
                    }

                    let titleWidth = stripW - 50
                    drawText(
                        row.title,
                        at: CGPoint(x: stripX + 27, y: curY + 2),
                        width: titleWidth,
                        font: .systemFont(ofSize: 6.6, weight: .bold),
                        color: primaryColor,
                        maxLines: 2
                    )
                    if let detail = row.detail, !detail.isEmpty {
                        drawText(
                            detail,
                            at: CGPoint(x: stripX + 27, y: curY + 14.5),
                            width: titleWidth,
                            font: .systemFont(ofSize: 5.5, weight: .regular),
                            color: secondaryColor
                        )
                    }
                    if let tag = row.tag, !tag.isEmpty {
                        drawText(
                            tag,
                            at: CGPoint(x: stripX + stripW - 23, y: curY + 5),
                            width: 20,
                            font: .systemFont(ofSize: 5.3, weight: .bold),
                            color: isWarning ? accentLime : muted,
                            align: .right
                        )
                    }

                    // Bottom hairline
                    let line = UIBezierPath()
                    line.move(to: CGPoint(x: stripX, y: curY + rowH))
                    line.addLine(to: CGPoint(x: stripX + stripW, y: curY + rowH))
                    rule.setStroke()
                    line.lineWidth = 0.5
                    line.stroke()

                    curY += rowH
                }

                // Clear-tape footer
                let footY = y + computedH - footerH
                drawText(
                    isFr ? "Scotch transparent · Repères coupe" : "Cover with clear tape · Cut marks",
                    at: CGPoint(x: stripX + 3, y: footY + 4),
                    width: stripW - 6,
                    font: .systemFont(ofSize: 5.5, weight: .semibold),
                    color: muted,
                    align: .center,
                    maxLines: 2
                )
            }
        }
    }

    private static func drawCropMarks(around rect: CGRect) {
        let markLen: CGFloat = 7
        let offset: CGFloat = 3
        let path = UIBezierPath()

        // Top-left
        path.move(to: CGPoint(x: rect.minX - offset - markLen, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX - offset, y: rect.minY))
        path.move(to: CGPoint(x: rect.minX, y: rect.minY - offset - markLen))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY - offset))

        // Top-right
        path.move(to: CGPoint(x: rect.maxX + offset, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX + offset + markLen, y: rect.minY))
        path.move(to: CGPoint(x: rect.maxX, y: rect.minY - offset - markLen))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY - offset))

        // Bottom-left
        path.move(to: CGPoint(x: rect.minX - offset - markLen, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX - offset, y: rect.maxY))
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY + offset))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY + offset + markLen))

        // Bottom-right
        path.move(to: CGPoint(x: rect.maxX + offset, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX + offset + markLen, y: rect.maxY))
        path.move(to: CGPoint(x: rect.maxX, y: rect.maxY + offset))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY + offset + markLen))

        ink.setStroke()
        path.lineWidth = 0.6
        path.stroke()
    }

    private static func drawText(
        _ text: String,
        at origin: CGPoint,
        width: CGFloat,
        font: UIFont,
        color: UIColor,
        align: NSTextAlignment = .left,
        maxLines: Int = 1
    ) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = align
        paragraph.lineBreakMode = maxLines > 1 ? .byWordWrapping : .byTruncatingTail
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: paragraph
        ]
        let height = font.lineHeight * CGFloat(max(1, maxLines)) * 1.18
        let rect = CGRect(x: origin.x, y: origin.y, width: width, height: height)
        (text as NSString).draw(in: rect, withAttributes: attrs)
    }
}
