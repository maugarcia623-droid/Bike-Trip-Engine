import SwiftUI
import PDFKit
import UIKit
import CadenceCore
import CadenceDesignSystem

public enum PrintPreviewMode: String, CaseIterable, Identifiable, Sendable, Equatable {
    case rideSheet
    case stemSticker

    public var id: String { rawValue }
}

private enum PrintCopyCount: Int, CaseIterable, Identifiable, Sendable {
    case one = 1
    case two = 2

    var id: Int { rawValue }
    var label: String { "\(rawValue)×" }
}

public struct PrintPreviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    public let trip: TripProfile
    public let riderSpecs: RiderBikeSpecs
    public let amenities: [StageAmenity]
    public let lang: CadenceLang
    public let initialMode: PrintPreviewMode

    @State private var mode: PrintPreviewMode
    @State private var presetId: String = "gravel"
    @State private var copies: Int = 2
    @State private var showRuler: Bool = true
    @State private var includeFuelCues: Bool = true
    @State private var includeClimbs: Bool = true
    @State private var customNotes: [StemStickerNote] = []
    @State private var newNoteKm: String = ""
    @State private var newNoteLabel: String = ""
    @State private var pdfData: Data = Data()
    @State private var shareURL: URL?

    public init(
        trip: TripProfile,
        riderSpecs: RiderBikeSpecs,
        amenities: [StageAmenity],
        lang: CadenceLang = .en,
        initialMode: PrintPreviewMode = .rideSheet
    ) {
        self.trip = trip
        self.riderSpecs = riderSpecs
        self.amenities = amenities
        self.lang = lang
        self.initialMode = initialMode
        self._mode = State(initialValue: initialMode)
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                CadenceSegmentedControl(
                    selection: $mode,
                    options: PrintPreviewMode.allCases,
                    titleProvider: { option in
                        switch option {
                        case .rideSheet: return lang == .fr ? "Fiche A4" : "A4 Ride Sheet"
                        case .stemSticker: return lang == .fr ? "Autocollant potence" : "Stem Sticker"
                        }
                    }
                )
                .padding(.horizontal, 16)
                .padding(.vertical, 10)

                if mode == .stemSticker {
                    stemStickerControls
                }

                PDFKitRepresentedView(data: pdfData)
                    .background(CadenceColors.card)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(CadenceColors.hairline, lineWidth: 1)
                    )
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)

                HStack(spacing: 12) {
                    Button {
                        presentAirPrint()
                    } label: {
                        Label(lang == .fr ? "Imprimer" : "Print", systemImage: "printer.fill")
                            .font(CadenceFonts.font(size: 14.5, weight: .semibold, voice: .rounded, relativeTo: .subheadline))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .foregroundStyle(CadenceColors.ink)
                            .padding(.horizontal, 16)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(CadenceColors.pod)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .strokeBorder(CadenceColors.hairline, lineWidth: 1)
                            )
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())

                    if let shareURL {
                        ShareLink(item: shareURL) {
                            Label(lang == .fr ? "Partager PDF" : "Share PDF", systemImage: "square.and.arrow.up")
                                .font(CadenceFonts.font(size: 14.5, weight: .semibold, voice: .rounded, relativeTo: .subheadline))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .foregroundStyle(CadenceColors.inkInverse)
                                .padding(.horizontal, 16)
                                .frame(maxWidth: .infinity)
                                .frame(height: 46)
                                .background(CadenceColors.ink)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(CadenceColors.canvas)
            .navigationTitle(mode == .rideSheet ? "A4 Ride Sheet" : "Top-Tube Stem Sticker")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear { regeneratePDF() }
            .onChange(of: mode) { _, _ in regeneratePDF() }
            .onChange(of: presetId) { _, _ in regeneratePDF() }
            .onChange(of: copies) { _, _ in regeneratePDF() }
            .onChange(of: showRuler) { _, _ in regeneratePDF() }
            .onChange(of: includeFuelCues) { _, _ in regeneratePDF() }
            .onChange(of: includeClimbs) { _, _ in regeneratePDF() }
            .onChange(of: customNotes) { _, _ in regeneratePDF() }
        }
    }

    private var stemStickerControls: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                CadenceChip("Road 36mm", theme: .sky, isSelected: presetId == "road") {
                    presetId = "road"
                }
                .fixedSize(horizontal: true, vertical: false)
                CadenceChip("Gravel 46mm", theme: .emerald, isSelected: presetId == "gravel") {
                    presetId = "gravel"
                }
                .fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: 4)
                CadenceSegmentedControl(
                    selection: Binding(
                        get: { PrintCopyCount(rawValue: copies) ?? .two },
                        set: { copies = $0.rawValue }
                    ),
                    options: PrintCopyCount.allCases,
                    compact: true,
                    titleProvider: \.label
                )
                .frame(width: 96)
            }

            HStack(spacing: 8) {
                CadenceChip("5 cm Ruler", theme: .amber, isSelected: showRuler) {
                    showRuler.toggle()
                }
                CadenceChip("Fuel Cues", theme: .emerald, isSelected: includeFuelCues) {
                    includeFuelCues.toggle()
                }
                CadenceChip("Climbs", theme: .sky, isSelected: includeClimbs) {
                    includeClimbs.toggle()
                }
            }

            HStack(spacing: 8) {
                ConcentricPod(padding: 10) {
                    TextField("km", text: $newNoteKm)
                        .keyboardType(.decimalPad)
                        .cadenceFont(.body, voice: .sharp, tabular: true)
                }
                .frame(width: 66)
                ConcentricPod(padding: 10) {
                    TextField("Custom stem cue (e.g. Right at bridge)", text: $newNoteLabel)
                        .cadenceFont(.body, voice: .sharp, tabular: false)
                }
                Button {
                    let km = Double(newNoteKm.replacingOccurrences(of: ",", with: ".")) ?? 0
                    let trimmed = newNoteLabel.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return }
                    customNotes.append(StemStickerNote(id: UUID().uuidString, km: max(0, km), label: trimmed))
                    newNoteKm = ""
                    newNoteLabel = ""
                } label: {
                    Text(lang == .fr ? "Ajouter" : "Add")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(CadenceColors.hex("#111111"))
                        .padding(.horizontal, 14)
                        .frame(height: 40)
                        .background(CadenceColors.volt)
                        .clipShape(Capsule())
                }
                .buttonStyle(CadencePressScaleButtonStyle())
            }

            if !customNotes.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(customNotes, id: \.id) { note in
                            Button {
                                customNotes.removeAll { $0.id == note.id }
                            } label: {
                                HStack(spacing: 4) {
                                    Text(String(format: "km %.0f: %@", note.km, note.label))
                                        .font(.caption.weight(.medium))
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.caption2)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(CadenceColors.pod)
                                .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
    }

    private func regeneratePDF() {
        let data: Data
        let filename: String
        if mode == .rideSheet {
            data = CadencePDFRenderer.renderA4RideSheet(
                trip: trip,
                riderSpecs: riderSpecs,
                amenities: amenities,
                lang: lang
            )
            filename = "cadence-ride-sheet.pdf"
        } else {
            let preset = StemStickerEngine.presets[presetId] ?? StemStickerPreset(
                id: "gravel",
                widthMm: 46,
                minHeightMm: 105,
                maxRows: 12,
                labelEn: "Gravel / Adventure",
                labelFr: "Gravel / Aventure",
                dimLabel: "46 × 105 mm"
            )
            let stickerData = StemStickerEngine.buildStemStickerData(
                trip: trip,
                riderSpecs: riderSpecs,
                amenities: amenities,
                customNotes: customNotes,
                presetId: preset.id,
                includeFuelCues: includeFuelCues,
                includeClimbs: includeClimbs,
                lang: lang
            )
            data = CadencePDFRenderer.renderStemStickerPDF(
                data: stickerData,
                preset: preset,
                copies: copies,
                showRuler: showRuler,
                lang: lang
            )
            filename = "cadence-stem-sticker-\(preset.id).pdf"
        }

        pdfData = data
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        try? data.write(to: tempURL, options: .atomic)
        shareURL = tempURL
    }

    private func presentAirPrint() {
        let printController = UIPrintInteractionController.shared
        let printInfo = UIPrintInfo(dictionary: nil)
        printInfo.outputType = .general
        printInfo.jobName = mode == .rideSheet ? "\(trip.name) — Ride Sheet" : "\(trip.name) — Stem Sticker"
        printController.printInfo = printInfo
        printController.printingItem = pdfData
        printController.present(animated: true)
    }
}

private struct PDFKitRepresentedView: UIViewRepresentable {
    let data: Data

    func makeUIView(context: Context) -> PDFView {
        let pdfView = PDFView()
        pdfView.autoScales = true
        pdfView.displayMode = .singlePageContinuous
        pdfView.displayDirection = .vertical
        return pdfView
    }

    func updateUIView(_ pdfView: PDFView, context: Context) {
        if pdfView.document?.dataRepresentation() != data {
            pdfView.document = PDFDocument(data: data)
        }
    }
}
