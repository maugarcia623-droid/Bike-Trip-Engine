import Foundation
import Testing
import CadenceCore
@testable import CadenceServices

@Suite("OvernightFinderService Tests")
struct OvernightFinderServiceTests {
    @Test("condensePlaceLabel cleans street-level addresses to village or town names")
    func condensePlaceLabels() {
        #expect(OvernightFinderService.condensePlaceLabel("Rue de la Gare (Redon)") == "Redon")
        #expect(OvernightFinderService.condensePlaceLabel("12 Avenue Foch, Chartres, France") == "Chartres")
        #expect(OvernightFinderService.condensePlaceLabel("48.8566°N, 2.3522°E") == "")
        #expect(OvernightFinderService.condensePlaceLabel("Blois") == "Blois")
    }

    @Test("mergeAndRankSpots deduplicates by kind+name and prioritizes campsites near cuts")
    func mergeAndRankSpots() {
        let input = [
            OvernightSpot(id: "1", name: "Hôtel du Centre", kind: .lodging, lat: 47.5, lon: 1.3, distanceFromCutKm: 1.0),
            OvernightSpot(id: "2", name: "Camping Municipal", kind: .campsite, lat: 47.5, lon: 1.3, distanceFromCutKm: 1.2),
            OvernightSpot(id: "3", name: "camping municipal", kind: .campsite, lat: 47.5, lon: 1.3, distanceFromCutKm: 2.5),
            OvernightSpot(id: "4", name: "Gare de Blois", kind: .station, lat: 47.5, lon: 1.3, distanceFromCutKm: 1.0),
        ]

        let ranked = OvernightFinderService.mergeAndRankSpots(input)
        #expect(ranked.count == 3)
        #expect(ranked[0].name == "Camping Municipal")
        #expect(ranked[1].name == "Gare de Blois")
        #expect(ranked[2].name == "Hôtel du Centre")
    }
}
