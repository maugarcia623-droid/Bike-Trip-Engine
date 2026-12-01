import Foundation
import Testing
import CadenceCore
@testable import CadenceDesignSystem

@Suite("Design System Component Logic")
struct ComponentLogicTests {
    @Test("ReadinessGaugeGeometry maps 0..100 scores to exact segment clock angles")
    func readinessGaugeAngles() {
        #expect(ReadinessGaugeGeometry.knobAngle(score: 0) == 230)
        #expect(ReadinessGaugeGeometry.knobAngle(score: 44) == 298)
        #expect(ReadinessGaugeGeometry.knobAngle(score: 45) == 326)
        #expect(ReadinessGaugeGeometry.knobAngle(score: 74) == 394)
        #expect(ReadinessGaugeGeometry.knobAngle(score: 75) == 422)
        #expect(ReadinessGaugeGeometry.knobAngle(score: 100) == 490)
        #expect(ReadinessGaugeGeometry.knobAngle(score: -10) == 230)
        #expect(ReadinessGaugeGeometry.knobAngle(score: 120) == 490)
    }

    @Test("PelotonSliderMath snaps and round-trips fractions accurately")
    func pelotonSliderMath() {
        let range = 15.0...45.0
        #expect(PelotonSliderMath.snap(26.3, in: range, step: 0.5) == 26.5)
        #expect(PelotonSliderMath.snap(10.0, in: range, step: 0.5) == 15.0)
        #expect(PelotonSliderMath.snap(52.0, in: range, step: 0.5) == 45.0)

        let frac = PelotonSliderMath.fraction(for: 30.0, in: range)
        #expect(abs(frac - 0.5) < 0.0001)
        #expect(PelotonSliderMath.value(forFraction: frac, in: range, step: 0.5) == 30.0)
    }

    @Test("ElevationStripSampler projects coordinates and samples nearest distance point")
    func elevationStripSampler() throws {
        let profile = [
            ElevationProfilePoint(distKm: 0.0, eleM: 100, gradePct: 0.0),
            ElevationProfilePoint(distKm: 10.0, eleM: 250, gradePct: 3.5),
            ElevationProfilePoint(distKm: 20.0, eleM: 180, gradePct: -1.4),
        ]

        let mid = try #require(ElevationStripSampler.samplePoint(atFraction: 0.5, in: profile))
        #expect(mid.distKm == 10.0)
        #expect(mid.eleM == 250)

        let coords = ElevationStripSampler.normalizedCoordinates(for: profile, width: 200, height: 80, padding: 10)
        #expect(coords.count == 3)
        #expect(coords[0].x == 0)
        #expect(coords[2].x == 200)
        #expect(coords[1].y == 10) // peak sits at top padding

        #expect(ElevationStripSampler.samplePoint(atFraction: 0.5, in: []) == nil)
        #expect(ElevationStripSampler.normalizedCoordinates(for: [], width: 200, height: 80).isEmpty)
    }
}
