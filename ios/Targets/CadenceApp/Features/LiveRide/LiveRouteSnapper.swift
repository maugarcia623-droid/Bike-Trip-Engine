import Foundation
import CadenceCore

public struct LiveRouteSnapResult: Sendable, Equatable {
    public let progressKm: Double
    public let remainingKm: Double
    public let distanceFromRouteM: Double
    public let isOffRoute: Bool
    public let snappedCoordinate: LatLon
    public let progressFraction: Double
}

public struct LiveUpcomingStop: Sendable, Equatable {
    public let amenity: StageAmenity
    public let distanceAheadKm: Double
    public let etaHHMM: String
    public let isPinned: Bool
    public let openingStatus: ArrivalOpenStatus?
    public let openingDetail: String?
}

public struct LiveUpcomingClimb: Sendable, Equatable {
    public let climb: DetectedClimb
    public let distanceToStartKm: Double
    public let distanceToSummitKm: Double
    public let isCurrentlyClimbing: Bool
}

public struct LiveUpcomingSnapshot: Sendable, Equatable {
    public let nextWater: LiveUpcomingStop?
    public let nextFood: LiveUpcomingStop?
    public let nextClimb: LiveUpcomingClimb?

    public static let empty = LiveUpcomingSnapshot(nextWater: nil, nextFood: nil, nextClimb: nil)
}

/// Pure-Swift geometry snapper for matching live GPS fixes onto a planned cycling polyline
/// and computing live countdowns to upcoming water taps, bakeries, and climbs.
public struct LiveRouteSnapper: Sendable {
    public static let offRouteThresholdMeters: Double = 85.0

    public let coordinates: [LatLon]
    public let cumulativeKm: [Double]
    public let totalDistanceKm: Double

    public init(coordinates: [LatLon], fallbackDistanceKm: Double) {
        self.coordinates = coordinates
        if coordinates.count >= 2 {
            var cum: [Double] = [0]
            cum.reserveCapacity(coordinates.count)
            var running = 0.0
            for i in 1..<coordinates.count {
                running += Self.haversineKm(coordinates[i - 1], coordinates[i])
                cum.append(running)
            }
            self.cumulativeKm = cum
            self.totalDistanceKm = max(running, fallbackDistanceKm, 0.1)
        } else {
            self.cumulativeKm = coordinates.isEmpty ? [] : [0]
            self.totalDistanceKm = max(fallbackDistanceKm, 0.1)
        }
    }

    public func snap(coordinate: LatLon) -> LiveRouteSnapResult {
        guard coordinates.count >= 2 else {
            return LiveRouteSnapResult(
                progressKm: 0,
                remainingKm: totalDistanceKm,
                distanceFromRouteM: 0,
                isOffRoute: false,
                snappedCoordinate: coordinates.first ?? coordinate,
                progressFraction: 0
            )
        }

        let cosLat = max(0.1, cos(coordinate.lat * .pi / 180.0))
        let metersPerDegLat = 111_320.0
        let metersPerDegLon = 111_320.0 * cosLat

        var bestDistSq = Double.greatestFiniteMagnitude
        var bestProgressKm = 0.0
        var bestSnapped = coordinates[0]

        for i in 0..<(coordinates.count - 1) {
            let a = coordinates[i]
            let b = coordinates[i + 1]

            let ax = (a.lon - coordinate.lon) * metersPerDegLon
            let ay = (a.lat - coordinate.lat) * metersPerDegLat
            let bx = (b.lon - coordinate.lon) * metersPerDegLon
            let by = (b.lat - coordinate.lat) * metersPerDegLat

            let dx = bx - ax
            let dy = by - ay
            let lenSq = dx * dx + dy * dy

            let t: Double
            if lenSq > 1e-6 {
                t = max(0.0, min(1.0, (-(ax * dx + ay * dy)) / lenSq))
            } else {
                t = 0.0
            }

            let projX = ax + t * dx
            let projY = ay + t * dy
            let distSq = projX * projX + projY * projY

            if distSq < bestDistSq {
                bestDistSq = distSq
                let segKm = cumulativeKm[i + 1] - cumulativeKm[i]
                bestProgressKm = cumulativeKm[i] + t * segKm
                bestSnapped = LatLon(
                    a.lat + t * (b.lat - a.lat),
                    a.lon + t * (b.lon - a.lon)
                )
            }
        }

        let distMeters = sqrt(bestDistSq)
        let clampedProgress = max(0.0, min(totalDistanceKm, bestProgressKm))
        let remaining = max(0.0, totalDistanceKm - clampedProgress)
        let fraction = totalDistanceKm > 0 ? min(1.0, clampedProgress / totalDistanceKm) : 0

        return LiveRouteSnapResult(
            progressKm: clampedProgress,
            remainingKm: remaining,
            distanceFromRouteM: distMeters,
            isOffRoute: distMeters > Self.offRouteThresholdMeters,
            snappedCoordinate: bestSnapped,
            progressFraction: fraction
        )
    }

    public func coordinate(atDistanceKm targetKm: Double) -> LatLon? {
        guard !coordinates.isEmpty else { return nil }
        if coordinates.count == 1 || targetKm <= 0 {
            return coordinates.first
        }
        guard let lastCum = cumulativeKm.last, lastCum > 0 else {
            return coordinates.last
        }
        if targetKm >= lastCum {
            return coordinates.last
        }

        for i in 0..<(cumulativeKm.count - 1) {
            let startKm = cumulativeKm[i]
            let endKm = cumulativeKm[i + 1]
            if targetKm >= startKm && targetKm <= endKm {
                let seg = max(1e-6, endKm - startKm)
                let t = (targetKm - startKm) / seg
                let a = coordinates[i]
                let b = coordinates[i + 1]
                return LatLon(
                    a.lat + t * (b.lat - a.lat),
                    a.lon + t * (b.lon - a.lon)
                )
            }
        }
        return coordinates.last
    }

    public static func computeUpcoming(
        progressKm: Double,
        amenities: [StageAmenity],
        pinnedIds: Set<String>,
        climbs: [DetectedClimb],
        speedKmH: Double,
        now: Date = Date(),
        targetDateStr: String?,
        lang: CadenceLang
    ) -> LiveUpcomingSnapshot {
        let effectiveSpeed = max(10.0, speedKmH)
        let aheadTolerance = 0.15

        let waterCandidates = amenities
            .filter { ($0.category == .water || $0.category == .cemetery) && $0.routeKm >= (progressKm - aheadTolerance) }
            .sorted { $0.routeKm < $1.routeKm }

        let foodCandidates = amenities
            .filter { ($0.category == .food || $0.category == .essentials) && $0.routeKm >= (progressKm - aheadTolerance) }
            .sorted { $0.routeKm < $1.routeKm }

        func makeStop(_ amenity: StageAmenity) -> LiveUpcomingStop {
            let ahead = max(0.0, amenity.routeKm - progressKm)
            let secondsToArrival = (ahead / effectiveSpeed) * 3600.0
            let etaDate = now.addingTimeInterval(secondsToArrival)
            let etaHHMM = Self.formatHHMM(etaDate)
            let verdict = OpeningHoursParser.evaluateOpeningHoursAtArrival(
                openingHours: amenity.openingHours,
                targetDateStr: targetDateStr,
                arrivalTimeHHMM: etaHHMM,
                lang: lang
            )
            let status = (verdict?.status == .unknown) ? nil : verdict?.status
            return LiveUpcomingStop(
                amenity: amenity,
                distanceAheadKm: ahead,
                etaHHMM: etaHHMM,
                isPinned: pinnedIds.contains(amenity.id),
                openingStatus: status,
                openingDetail: verdict?.detailLabel
            )
        }

        let nextWater = waterCandidates.first.map(makeStop)
        let nextFood = foodCandidates.first.map(makeStop)

        let nextClimb: LiveUpcomingClimb? = climbs
            .filter { $0.endKm > progressKm + 0.05 }
            .sorted { $0.startKm < $1.startKm }
            .first
            .map { climb in
                let isClimbing = progressKm >= climb.startKm - 0.05
                return LiveUpcomingClimb(
                    climb: climb,
                    distanceToStartKm: max(0.0, climb.startKm - progressKm),
                    distanceToSummitKm: max(0.0, climb.endKm - progressKm),
                    isCurrentlyClimbing: isClimbing
                )
            }

        return LiveUpcomingSnapshot(
            nextWater: nextWater,
            nextFood: nextFood,
            nextClimb: nextClimb
        )
    }

    public static func formatHHMM(_ date: Date) -> String {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", comps.hour ?? 0, comps.minute ?? 0)
    }

    public static func haversineKm(_ a: LatLon, _ b: LatLon) -> Double {
        let r = 6371.0
        let dLat = (b.lat - a.lat) * .pi / 180.0
        let dLon = (b.lon - a.lon) * .pi / 180.0
        let lat1 = a.lat * .pi / 180.0
        let lat2 = b.lat * .pi / 180.0
        let sinLat = sin(dLat / 2)
        let sinLon = sin(dLon / 2)
        let h = sinLat * sinLat + cos(lat1) * cos(lat2) * sinLon * sinLon
        return 2 * r * asin(min(1.0, sqrt(h)))
    }
}
