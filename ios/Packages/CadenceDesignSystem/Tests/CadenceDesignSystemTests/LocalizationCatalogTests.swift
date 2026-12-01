import Foundation
import Testing
import CadenceCore
@testable import CadenceDesignSystem

@Suite("Unified EN/FR Localization Catalog")
struct LocalizationCatalogTests {
    @Test("Localizable.xcstrings loads all 1172 keys from Bundle.module")
    func catalogLoadsAllKeys() {
        #expect(CadenceL10n.keyCount == 1172)
    }

    @Test("EN and FR translations resolve cleanly with tu voice")
    func enAndFrResolve() {
        #expect(CadenceL10n.string("activeBikeLabel", lang: .en) == "Your bike")
        #expect(CadenceL10n.string("activeBikeLabel", lang: .fr) == "Ton vélo")
        #expect(CadenceL10n.string("activeBadge", lang: .en) == "Active")
        #expect(CadenceL10n.string("activeBadge", lang: .fr) == "Actif")
    }

    @Test("Named placeholder interpolation substitutes origin, dest, and dist")
    func placeholderInterpolation() {
        let en = CadenceL10n.string(
            "activeCorridorMsg",
            lang: .en,
            args: ["origin": "Paris", "dest": "Rouen", "dist": "135"]
        )
        #expect(en == "Route: Paris → Rouen (135 km)")

        let fr = CadenceL10n.string(
            "activeCorridorMsg",
            lang: .fr,
            args: ["origin": "Paris", "dest": "Rouen", "dist": "135"]
        )
        #expect(fr == "Itinéraire actif : Paris → Rouen (135 km)")
    }
}
