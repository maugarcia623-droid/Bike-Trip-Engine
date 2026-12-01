import Foundation
import Testing
import CadenceCore
@testable import CadenceDesignSystem

@Suite("Design Tokens, Allo Variable & HIG Contrast")
struct DesignTokensAndContrastTests {
    @Test("AlloVariable.ttf is bundled and registers cleanly with CoreText")
    func alloFontRegisters() throws {
        let url = try #require(CadenceFonts.bundledFontURL)
        #expect(FileManager.default.fileExists(atPath: url.path))
        #expect(CadenceFonts.registerFontsIfNeeded() == true)
    }

    @Test("Concentric corner geometry formula holds across Card -> Pod -> SubPod")
    func concentricRadiusMath() {
        #expect(
            CadenceGeometry.innerRadius(
                outerRadius: CadenceGeometry.cardRadius,
                padding: CadenceGeometry.cardPadding
            ) == CadenceGeometry.podRadius
        )
        #expect(
            CadenceGeometry.innerRadius(
                outerRadius: CadenceGeometry.podRadius,
                padding: CadenceGeometry.podPadding
            ) == CadenceGeometry.subPodRadius
        )
        #expect(CadenceGeometry.minTouchTarget >= 44)
        #expect(CadenceGeometry.rideModeTouchTarget >= 48)
    }

    @Test("WCAG AA/AAA contrast ratios pass for Light and OLED Dark typography")
    func contrastRatiosPass() throws {
        let ink = try #require(CadenceColors.semanticPairs["ink"])
        let card = try #require(CadenceColors.semanticPairs["card"])
        let canvas = try #require(CadenceColors.semanticPairs["canvas"])
        let pod = try #require(CadenceColors.semanticPairs["pod"])
        let inkSec = try #require(CadenceColors.semanticPairs["inkSecondary"])
        let inkMuted = try #require(CadenceColors.semanticPairs["inkMuted"])
        let volt = try #require(CadenceColors.semanticPairs["volt"])
        let voltText = try #require(CadenceColors.semanticPairs["voltText"])

        #expect(try #require(CadenceColorContrast.contrastRatio(hex1: ink.lightHex, hex2: card.lightHex)) >= 10.0)
        #expect(try #require(CadenceColorContrast.contrastRatio(hex1: ink.darkHex, hex2: card.darkHex)) >= 10.0)
        #expect(try #require(CadenceColorContrast.contrastRatio(hex1: ink.lightHex, hex2: canvas.lightHex)) >= 10.0)
        #expect(try #require(CadenceColorContrast.contrastRatio(hex1: ink.darkHex, hex2: canvas.darkHex)) >= 10.0)

        #expect(try #require(CadenceColorContrast.contrastRatio(hex1: inkSec.lightHex, hex2: pod.lightHex)) >= 4.5)
        #expect(try #require(CadenceColorContrast.contrastRatio(hex1: inkSec.darkHex, hex2: pod.darkHex)) >= 4.5)

        #expect(try #require(CadenceColorContrast.contrastRatio(hex1: inkMuted.lightHex, hex2: card.lightHex)) >= 4.5)
        #expect(try #require(CadenceColorContrast.contrastRatio(hex1: inkMuted.darkHex, hex2: card.darkHex)) >= 4.5)

        #expect(try #require(CadenceColorContrast.contrastRatio(hex1: voltText.lightHex, hex2: volt.lightHex)) >= 4.5)
    }

    @Test("All 10 ChipTheme palettes and greyscale resolve non-empty tokens")
    func allChipPalettesResolve() {
        for chipTheme in ChipTheme.allCases {
            let tokens = CadenceChipTokens.tokens(for: chipTheme)
            #expect(!tokens.primaryHex.lightHex.isEmpty)
            #expect(!tokens.primaryHex.darkHex.isEmpty)
        }
        let grey = CadenceChipTokens.tokens(for: .greyscale)
        #expect(grey.primaryHex.lightHex == "#52525B")
    }
}
