import Foundation
import CadenceCore

/// Pre-seeded realistic rides shown on first launch when the local store is empty,
/// so the user immediately sees a real interactive map, climb profile, and schedule.
public enum SampleTrips {
    public static var defaultTrips: [TripProfile] {
        [gravelLoop, morningCommute]
    }

    public static var gravelLoop: TripProfile {
        // Genuine 36-point clockwise scenic loop:
        // Paris (Porte de Saint-Cloud) -> Meudon -> Jouy-en-Josas -> Vallée de Chevreuse
        // -> Dampierre -> Les Vaux-de-Cernay -> Clairefontaine -> Auffargis -> Montfort
        // -> Saint-Quentin -> Versailles -> Saint-Cloud -> Paris.
        let coords: [LatLon] = [
            LatLon(48.8380, 2.2565), // Start: Porte de Saint-Cloud
            LatLon(48.8265, 2.2380),
            LatLon(48.8120, 2.2260), // Meudon forest edge
            LatLon(48.7955, 2.2120),
            LatLon(48.7785, 2.1890), // Bièvres
            LatLon(48.7640, 2.1640), // Jouy-en-Josas
            LatLon(48.7510, 2.1380),
            LatLon(48.7360, 2.1140), // Gif-sur-Yvette
            LatLon(48.7205, 2.0840), // Saint-Rémy-lès-Chevreuse
            LatLon(48.7075, 2.0430), // Chevreuse
            LatLon(48.7040, 1.9990), // Dampierre
            LatLon(48.6930, 1.9640),
            LatLon(48.6790, 1.9360), // Les Vaux-de-Cernay
            LatLon(48.6620, 1.9180),
            LatLon(48.6475, 1.9110), // Cernay-la-Ville
            LatLon(48.6360, 1.9080),
            LatLon(48.6245, 1.9060), // Clairefontaine-en-Yvelines
            LatLon(48.6280, 1.8820),
            LatLon(48.6400, 1.8620), // Rambouillet forest east
            LatLon(48.6545, 1.8560),
            LatLon(48.6710, 1.8680), // Auffargis
            LatLon(48.6880, 1.8860),
            LatLon(48.7060, 1.9030), // Les Essarts-le-Roi
            LatLon(48.7245, 1.9220),
            LatLon(48.7420, 1.9460), // Coignières north ridge
            LatLon(48.7590, 1.9760),
            LatLon(48.7745, 2.0120), // Saint-Quentin-en-Yvelines
            LatLon(48.7875, 2.0540), // Saint-Cyr-l'École
            LatLon(48.7980, 2.0980),
            LatLon(48.8045, 2.1340), // Versailles Parc
            LatLon(48.8140, 2.1680), // Ville-d'Avray
            LatLon(48.8260, 2.1980), // Parc de Saint-Cloud
            LatLon(48.8365, 2.2260), // Pont de Saint-Cloud
            LatLon(48.8400, 2.2450),
            LatLon(48.8388, 2.2540), // Finish near start
        ]

        let elevations: [ElevationProfilePoint] = [
            ElevationProfilePoint(distKm: 0, eleM: 42, gradePct: 0.4, surfaceType: .paved),
            ElevationProfilePoint(distKm: 5, eleM: 118, gradePct: 3.1, surfaceType: .paved),
            ElevationProfilePoint(distKm: 11, eleM: 156, gradePct: 2.2, surfaceType: .gravel),
            ElevationProfilePoint(distKm: 17, eleM: 108, gradePct: -1.8, surfaceType: .paved),
            ElevationProfilePoint(distKm: 23, eleM: 162, gradePct: 3.5, surfaceType: .gravel),
            ElevationProfilePoint(distKm: 29, eleM: 112, gradePct: -2.0, surfaceType: .paved),
            ElevationProfilePoint(distKm: 35, eleM: 174, gradePct: 3.8, surfaceType: .gravel),
            ElevationProfilePoint(distKm: 41, eleM: 146, gradePct: -1.2, surfaceType: .gravel),
            ElevationProfilePoint(distKm: 47, eleM: 168, gradePct: 1.9, surfaceType: .singletrack),
            ElevationProfilePoint(distKm: 54, eleM: 148, gradePct: -0.9, surfaceType: .gravel),
            ElevationProfilePoint(distKm: 61, eleM: 164, gradePct: 1.5, surfaceType: .paved),
            ElevationProfilePoint(distKm: 68, eleM: 122, gradePct: -2.2, surfaceType: .paved),
            ElevationProfilePoint(distKm: 74, eleM: 44, gradePct: -2.4, surfaceType: .paved),
        ]

        let tomorrow = ISO8601DateFormatter.string(
            from: Date().addingTimeInterval(86400),
            timeZone: .current,
            formatOptions: [.withFullDate]
        )

        return TripProfile(
            departureDate: tomorrow,
            departureTime: "08:00",
            id: "sample-gravel-rambouillet",
            name: "Vallée de Chevreuse Gravel Loop",
            tag: "ESCAPADE",
            description: "Rolling tarmac and forest gravel loop via Dampierre, Vaux-de-Cernay, and Versailles.",
            physics: PhysicsParams(
                riderWeightKg: 72,
                bikeWeightKg: 9.8,
                gearWeightKg: 1.5,
                cda: 0.34,
                crr: 0.0052
            ),
            route: RouteParams(
                elevationGainM: 480,
                elevationLossM: 478,
                origin: "Paris",
                destination: "Chevreuse",
                distanceKm: 74,
                targetSpeedKmH: 22.5,
                pacingMode: "speed",
                coordinates: coords,
                routeMode: "gpx",
                originCoords: coords.first,
                destCoords: coords.last,
                gpxFileName: "Vallee_de_Chevreuse_Gravel.gpx",
                elevationProfile: elevations,
                waypoints: [
                    RouteWaypoint(id: "wp-1", name: "Dampierre", coordinates: coords[10], distanceFromStartKm: 24),
                    RouteWaypoint(id: "wp-2", name: "Clairefontaine", coordinates: coords[16], distanceFromStartKm: 39),
                ]
            ),
            office: OfficeConstraints(
                shiftStartTime: "12:30",
                targetGateArrivalTime: "12:00",
                gateName: "Finish"
            ),
            weather: WeatherCondition(
                source: "planned",
                isHeadwindActive: false,
                baseWindSpeedKmH: 11,
                windDirection: "crosswind",
                windDirectionDegrees: 225,
                temperatureC: 16,
                precipitationRiskPercent: 10,
                estuaryGustKmH: 18,
                visibilityKm: 20,
                weatherCode: 1,
                isDay: true
            ),
            customChips: ["gravel-trail-master", "coffee-stop", "resupply-points"],
            arriveAtMode: false
        )
    }

    public static var morningCommute: TripProfile {
        let coords: [LatLon] = [
            LatLon(48.8390, 2.3160),
            LatLon(48.8445, 2.3270),
            LatLon(48.8495, 2.3390),
            LatLon(48.8548, 2.3490),
            LatLon(48.8602, 2.3565),
            LatLon(48.8670, 2.3655),
            LatLon(48.8732, 2.3740),
            LatLon(48.8795, 2.3820),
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
            departureTime: "07:45",
            id: "sample-morning-commute",
            name: "Morning Bike Commute",
            tag: "COMMUTE",
            description: "Fast paved commute across town with shower & locker buffer.",
            physics: PhysicsParams(
                riderWeightKg: 72,
                bikeWeightKg: 10.5,
                gearWeightKg: 3.0,
                cda: 0.36,
                crr: 0.0048
            ),
            route: RouteParams(
                elevationGainM: 165,
                elevationLossM: 159,
                origin: "Home",
                destination: "Studio",
                distanceKm: 22,
                targetSpeedKmH: 23.0,
                pacingMode: "speed",
                coordinates: coords,
                routeMode: "corridor",
                originCoords: coords.first,
                destCoords: coords.last,
                elevationProfile: elevations
            ),
            office: OfficeConstraints(
                shiftStartTime: "09:15",
                targetGateArrivalTime: "08:55",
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
                temperatureC: 14,
                precipitationRiskPercent: 10,
                estuaryGustKmH: 14,
                visibilityKm: 18,
                weatherCode: 1,
                isDay: true
            ),
            customChips: ["shower-locker"],
            arriveAtMode: true
        )
    }
}
