import SwiftUI
import CadenceCore

/// Thin compatibility wrapper forwarding to the full 4-section `ConfiguratorView`.
public struct TripSetupSheet: View {
    private let trip: TripProfile

    public init(trip: TripProfile) {
        self.trip = trip
    }

    public var body: some View {
        ConfiguratorView(trip: trip)
    }
}
