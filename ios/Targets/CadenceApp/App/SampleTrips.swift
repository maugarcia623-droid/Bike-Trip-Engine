import Foundation
import CadenceCore

/// Pre-seeded realistic rides shown on first launch when the local store is empty,
/// so the user immediately sees a real interactive map, climb profile, and schedule.
public enum SampleTrips {
    public static var defaultTrips: [TripProfile] {
        [gravelLoop, morningCommute]
    }

    public static var gravelLoop: TripProfile {
        let coords: [LatLon] = [
            LatLon(48.8566, 2.3522),
            LatLon(48.8380, 2.3100),
            LatLon(48.8150, 2.2650),
            LatLon(48.7980, 2.2120),
            LatLon(48.7750, 2.1560),
            LatLon(48.7520, 2.1040),
            LatLon(48.7290, 2.0540),
            LatLon(48.7050, 2.0080),
            LatLon(48.6850, 1.9560),
            LatLon(48.6680, 1.9040),
            LatLon(48.6510, 1.8560),
            LatLon(48.6435, 1.8295),
            LatLon(48.6590, 1.8720),
            LatLon(48.6840, 1.9180),
            LatLon(48.7120, 1.9690),
            LatLon(48.7450, 2.0250),
            LatLon(48.7780, 2.0880),
            LatLon(48.8090, 2.1640),
            LatLon(48.8340, 2.2480),
            LatLon(48.8566, 2.3522),
        ]

        let elevations: [ElevationProfilePoint] = [
            ElevationProfilePoint(distKm: 0, eleM: 38, gradePct: 0.4, surfaceType: .paved),
            ElevationProfilePoint(distKm: 10, eleM: 92, gradePct: 1.8, surfaceType: .paved),
            ElevationProfilePoint(distKm: 20, eleM: 158, gradePct: 3.4, surfaceType: .gravel),
            ElevationProfilePoint(distKm: 30, eleM: 124, gradePct: -1.5, surfaceType: .gravel),
            ElevationProfilePoint(distKm: 42, eleM: 186, gradePct: 4.1, surfaceType: .gravel),
            ElevationProfilePoint(distKm: 54, eleM: 148, gradePct: -1.6, surfaceType: .singletrack),
            ElevationProfilePoint(distKm: 66, eleM: 172, gradePct: 2.3, surfaceType: .paved),
            ElevationProfilePoint(distKm: 76, eleM: 96, gradePct: -2.4, surfaceType: .paved),
            ElevationProfilePoint(distKm: 84, eleM: 40, gradePct: -1.1, surfaceType: .paved),
        ]

        let today = ISO8601DateFormatter.string(
            from: Date().addingTimeInterval(86400),
            timeZone: .current,
            formatOptions: [.withFullDate]
        )

        return TripProfile(
            departureDate: today,
            departureTime: "07:30",
            id: "sample-gravel-rambouillet",
            name: "Paris → Rambouillet Gravel Loop",
            tag: "gravel",
            description: "Mixed tarmac and forest gravel loop through Vallée de Chevreuse.",
            physics: PhysicsParams(
                riderWeightKg: 72,
                bikeWeightKg: 9.8,
                gearWeightKg: 2.0,
                cda: 0.34,
                crr: 0.0055
            ),
            route: RouteParams(
                elevationGainM: 720,
                elevationLossM: 720,
                origin: "Paris",
                destination: "Rambouillet",
                distanceKm: 84,
                targetSpeedKmH: 25.0,
                pacingMode: "speed",
                coordinates: coords,
                routeMode: "gpx",
                originCoords: coords.first,
                destCoords: coords[11],
                elevationProfile: elevations,
                waypoints: [
                    RouteWaypoint(id: "wp-1", name: "Chevreuse", coordinates: coords[6], distanceFromStartKm: 26),
                    RouteWaypoint(id: "wp-2", name: "Rambouillet", coordinates: coords[11], distanceFromStartKm: 42),
                ]
            ),
            office: OfficeConstraints(
                shiftStartTime: "12:00",
                targetGateArrivalTime: "11:30",
                gateName: "Finish"
            ),
            weather: WeatherCondition(
                source: "planned",
                isHeadwindActive: true,
                baseWindSpeedKmH: 14,
                windDirection: "cross-headwind",
                windDirectionDegrees: 245,
                temperatureC: 15,
                precipitationRiskPercent: 10,
                estuaryGustKmH: 22,
                visibilityKm: 18,
                weatherCode: 2,
                isDay: true
            ),
            customChips: ["coffee-stop", "resupply-points"],
            arriveAtMode: false
        )
    }

    public static var morningCommute: TripProfile {
        let coords: [LatLon] = [
            LatLon(48.8420, 2.3210),
            LatLon(48.8510, 2.3380),
            LatLon(48.8615, 2.3540),
            LatLon(48.8720, 2.3710),
            LatLon(48.8810, 2.3840),
        ]

        let elevations: [ElevationProfilePoint] = [
            ElevationProfilePoint(distKm: 0, eleM: 42, gradePct: 0.5, surfaceType: .paved),
            ElevationProfilePoint(distKm: 6, eleM: 64, gradePct: 1.2, surfaceType: .paved),
            ElevationProfilePoint(distKm: 12, eleM: 55, gradePct: -0.6, surfaceType: .paved),
            ElevationProfilePoint(distKm: 18, eleM: 78, gradePct: 2.1, surfaceType: .paved),
            ElevationProfilePoint(distKm: 22, eleM: 48, gradePct: -1.4, surfaceType: .paved),
        ]

        let today = ISO8601DateFormatter.string(
            from: Date(),
            timeZone: .current,
            formatOptions: [.withFullDate]
        )

        return TripProfile(
            departureDate: today,
            departureTime: "07:40",
            id: "sample-morning-commute",
            name: "Morning Bike Commute",
            tag: "commute",
            description: "Fast paved commute across town with shower & locker buffer.",
            physics: PhysicsParams(
                riderWeightKg: 72,
                bikeWeightKg: 10.5,
                gearWeightKg: 3.0,
                cda: 0.36,
                crr: 0.0048
            ),
            route: RouteParams(
                elevationGainM: 180,
                elevationLossM: 174,
                origin: "Home",
                destination: "Studio",
                distanceKm: 22,
                targetSpeedKmH: 26.0,
                pacingMode: "speed",
                coordinates: coords,
                routeMode: "corridor",
                originCoords: coords.first,
                destCoords: coords.last,
                elevationProfile: elevations
            ),
            office: OfficeConstraints(
                shiftStartTime: "09:00",
                targetGateArrivalTime: "08:45",
                gateName: "Main Gate",
                lockerRefuelMinutes: 10,
                showerChangeMinutes: 12
            ),
            weather: WeatherCondition(
                source: "planned",
                isHeadwindActive: false,
                baseWindSpeedKmH: 9,
                windDirection: "calm",
                windDirectionDegrees: 180,
                temperatureC: 13,
                precipitationRiskPercent: 15,
                estuaryGustKmH: 14,
                visibilityKm: 16,
                weatherCode: 1,
                isDay: true
            ),
            customChips: ["shower-locker"],
            arriveAtMode: true
        )
    }
}
