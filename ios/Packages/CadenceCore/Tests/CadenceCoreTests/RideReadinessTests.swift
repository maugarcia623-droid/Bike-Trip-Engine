import Foundation
import Testing
@testable import CadenceCore

@Suite("RideReadinessEngine Golden Parity")
struct RideReadinessTests {
    @Test("Matches all 6 rideReadiness.golden.json cases")
    func matchesGolden() throws {
        let data = try GoldenFixtureLoader.loadData(fileName: "rideReadiness.golden.json")
        let root = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        let cases = root["cases"] as! [[String: Any]]
        let decoder = JSONDecoder()

        func caseById(_ id: String) -> [String: Any] {
            cases.first(where: { ($0["id"] as? String) == id })!
        }

        // 1. readiness-bands
        do {
            let c = caseById("readiness-bands")
            let input = c["input"] as! [String: Any]
            let scores = input["scores"] as! [Int]
            let exp = c["expected"] as! [String: Any]
            let expBands = try decoder.decode([String: ReadinessBandRange].self, from: JSONSerialization.data(withJSONObject: exp["bands"]!))
            #expect(RideReadinessEngine.readinessBands == expBands)
            let expLevels = exp["levels"] as! [[String: Any]]
            for (idx, s) in scores.enumerated() {
                #expect(RideReadinessEngine.getReadinessLevel(s) == (expLevels[idx]["level"] as! String))
            }
        }

        // 2. perfect-en-and-fr
        do {
            let c = caseById("perfect-en-and-fr")
            let input = c["input"] as! [String: Any]
            let exp = c["expected"] as! [String: Any]
            for key in ["en", "fr"] {
                let inp = try decoder.decode(RideReadinessInput.self, from: JSONSerialization.data(withJSONObject: input[key]!))
                let expRes = try decoder.decode(RideReadinessResult.self, from: JSONSerialization.data(withJSONObject: exp[key]!))
                #expect(RideReadinessEngine.computeRideReadiness(inp) == expRes)
            }
        }

        // 3. terrain-mismatch-vs-gravel
        do {
            let c = caseById("terrain-mismatch-vs-gravel")
            let input = c["input"] as! [String: Any]
            let exp = c["expected"] as! [String: Any]
            for key in ["roadOnGravel", "gravelOnGravel"] {
                let inp = try decoder.decode(RideReadinessInput.self, from: JSONSerialization.data(withJSONObject: input[key]!))
                let expRes = try decoder.decode(RideReadinessResult.self, from: JSONSerialization.data(withJSONObject: exp[key]!))
                #expect(RideReadinessEngine.computeRideReadiness(inp) == expRes)
            }
        }

        // 4. checklist-critical-and-empty
        do {
            let c = caseById("checklist-critical-and-empty")
            let input = c["input"] as! [String: Any]
            let exp = c["expected"] as! [String: Any]
            for key in ["critMissing", "optMissing", "emptyChecklist"] {
                let inp = try decoder.decode(RideReadinessInput.self, from: JSONSerialization.data(withJSONObject: input[key]!))
                let expRes = try decoder.decode(RideReadinessResult.self, from: JSONSerialization.data(withJSONObject: exp[key]!))
                #expect(RideReadinessEngine.computeRideReadiness(inp) == expRes)
            }
        }

        // 5. effort-stop-relief-and-predawn
        do {
            let c = caseById("effort-stop-relief-and-predawn")
            let input = c["input"] as! [String: Any]
            let exp = c["expected"] as! [String: Any]
            for key in ["longWithoutStop", "longWithStop", "preDawnWinter"] {
                let inp = try decoder.decode(RideReadinessInput.self, from: JSONSerialization.data(withJSONObject: input[key]!))
                let expRes = try decoder.decode(RideReadinessResult.self, from: JSONSerialization.data(withJSONObject: exp[key]!))
                #expect(RideReadinessEngine.computeRideReadiness(inp) == expRes)
            }
        }

        // 6. weakest-link-drag-and-nogo-cap
        do {
            let c = caseById("weakest-link-drag-and-nogo-cap")
            let input = c["input"] as! [String: Any]
            let exp = c["expected"] as! [String: Any]
            for key in ["criticalRoute", "stormNoGo"] {
                let inp = try decoder.decode(RideReadinessInput.self, from: JSONSerialization.data(withJSONObject: input[key]!))
                let expRes = try decoder.decode(RideReadinessResult.self, from: JSONSerialization.data(withJSONObject: exp[key]!))
                #expect(RideReadinessEngine.computeRideReadiness(inp) == expRes)
            }
        }
    }

    @Test("Effective checklist never misclassifies built-in/legacy items as custom and avoids false lights alert")
    func personalizedChecklistClassificationAndSafetyNotes() {
        var trip = TripProfile(
            id: "commute-test",
            name: "Winter Commute",
            tag: "COMMUTE",
            route: RouteParams(distanceKm: 70),
            weather: WeatherCondition(temperatureC: 5, precipitationRiskPercent: 10, visibilityKm: 12, isDay: false),
            checklist: [
                // Legacy / web-synced built-in items that must NOT become isCustom = true
                ChecklistItem(id: "tire-setup-tubeless", label: "Tubeless kit", category: "gear", checked: true, critical: true),
                ChecklistItem(id: "chk-lights", label: "Legacy lights", category: "gear", checked: false, critical: true),
                ChecklistItem(id: "chip-night-beam", label: "Front headlight & rear light charged", category: "mechanics", checked: true, critical: true),
                // Genuine user-added custom item
                ChecklistItem(id: "custom-123", label: "Sunglasses", category: "gear", checked: false, critical: false, isCustom: true),
            ],
            customChips: ["night-ride"]
        )

        // Marking reflective vest (chip-night-hivis) unowned while front light (chip-night-beam) is checked
        // must NOT trigger the "lights marked as not owned" alert.
        var specs = RiderBikeSpecs.defaultSpecs
        specs.unownedChecklistIds = ["chip-night-hivis"]

        let state1 = RideReadinessEngine.buildEffectiveChecklistState(trip, riderSpecs: specs, lang: .en)
        #expect(state1.items.contains(where: { $0.id == "tire-setup-tubeless" && ($0.isCustom ?? false) == false }))
        #expect(!state1.items.contains(where: { $0.id == "chk-lights" }))
        #expect(state1.items.contains(where: { $0.id == "custom-123" && $0.isCustom == true }))
        #expect(state1.hiddenUnowned.contains(where: { $0.id == "chip-night-hivis" }))
        #expect(state1.safetyNotes.isEmpty)

        // Marking the actual headlight (chip-night-beam) unowned SHOULD emit the quiet lights safety note
        specs.unownedChecklistIds = ["chip-night-beam"]
        let state2 = RideReadinessEngine.buildEffectiveChecklistState(trip, riderSpecs: specs, lang: .en)
        #expect(state2.safetyNotes.contains(where: { $0.id == "note-lights" }))

        // Even if another legacy light ID were in unownedChecklistIds, having chip-night-beam active suppresses the lights alert
        specs.unownedChecklistIds = ["vis-lowlight-beam", "chk-lights"]
        trip.checklist = [
            ChecklistItem(id: "chip-night-beam", label: "Front headlight & rear light charged", category: "mechanics", checked: true, critical: true),
        ]
        let state3 = RideReadinessEngine.buildEffectiveChecklistState(trip, riderSpecs: specs, lang: .en)
        #expect(!state3.safetyNotes.contains(where: { $0.id == "note-lights" }))
    }
}
