import SwiftUI
import CoreLocation
import CadenceCore
import CadenceMap
import CadenceDesignSystem

private enum LiveRideDisplayMode: String, CaseIterable, Identifiable {
    case cockpit
    case map

    var id: String { rawValue }
}

public struct LiveRideModeView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var session: LiveRideSessionManager
    let onEndSession: () -> Void

    @State private var displayMode: LiveRideDisplayMode = .cockpit

    private var isFr: Bool { session.lang == .fr }

    public init(
        session: LiveRideSessionManager,
        onEndSession: @escaping () -> Void
    ) {
        self.session = session
        self.onEndSession = onEndSession
    }

    public var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if session.isFinished {
                finishedSummaryView
            } else {
                VStack(spacing: 12) {
                    topBar
                        .padding(.horizontal, 16)
                        .padding(.top, 8)

                    if session.isOffRoute {
                        offRouteBanner
                            .padding(.horizontal, 16)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }

                    if displayMode == .cockpit {
                        ScrollView(showsIndicators: false) {
                            VStack(spacing: 12) {
                                primaryTelemetryCard
                                upcomingRadarCard
                                fuelHydrationTimersRow
                            }
                            .padding(.horizontal, 16)
                            .padding(.bottom, 12)
                        }
                    } else {
                        liveMapPanel
                    }

                    bottomControlBar
                        .padding(.horizontal, 16)
                        .padding(.bottom, 12)
                }
            }
        }
        .preferredColorScheme(.dark)
        .animation(CadenceMotion.standardSpring, value: session.isOffRoute)
        .animation(CadenceMotion.standardSpring, value: session.isFinished)
        .onAppear {
            if !session.isRunning && !session.isFinished {
                session.start()
            }
        }
    }

    // MARK: - Top Bar

    private var topBar: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    CadenceHaptics.selection()
                    dismiss()
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .background(Color(white: 0.14))
                        .clipShape(Circle())
                        .overlay(Circle().strokeBorder(CadenceColors.hairline, lineWidth: 1))
                }
                .buttonStyle(CadencePressScaleButtonStyle())
                .accessibilityLabel(isFr ? "Réduire" : "Minimize")

                VStack(alignment: .leading, spacing: 2) {
                    Text(session.trip.name)
                        .font(CadenceFonts.font(size: 15, weight: .bold, voice: .rounded, relativeTo: .headline))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    gpsStatusBadge
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                // Demo preview toggle when indoors / no GPS fix yet
                if !session.hasGpsFix || session.isSimulating {
                    Button {
                        session.toggleSimulation()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: session.isSimulating ? "stop.fill" : "play.fill")
                                .font(.system(size: 10, weight: .bold))
                            Text(session.isSimulating ? (isFr ? "Stop démo" : "Stop Demo") : (isFr ? "Démo" : "Demo"))
                                .font(.caption2.weight(.bold))
                                .lineLimit(1)
                        }
                        .foregroundStyle(session.isSimulating ? CadenceColors.hex("#111111") : .white)
                        .padding(.horizontal, 11)
                        .frame(height: 34)
                        .background(session.isSimulating ? CadenceColors.volt : Color(white: 0.16))
                        .clipShape(Capsule())
                        .overlay(
                            Capsule().strokeBorder(
                                session.isSimulating ? CadenceColors.volt : CadenceColors.hairline,
                                lineWidth: 1
                            )
                        )
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                }

                Button {
                    CadenceHaptics.selection()
                    session.keepScreenAwake.toggle()
                } label: {
                    Image(systemName: session.keepScreenAwake ? "sun.max.fill" : "sun.min")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(session.keepScreenAwake ? CadenceColors.volt : Color(white: 0.6))
                        .frame(width: 38, height: 38)
                        .background(Color(white: 0.14))
                        .clipShape(Circle())
                        .overlay(Circle().strokeBorder(CadenceColors.hairline, lineWidth: 1))
                }
                .buttonStyle(CadencePressScaleButtonStyle())
                .accessibilityLabel(isFr ? "Garder l'écran allumé" : "Keep screen awake")
            }

            CadenceSegmentedControl(
                selection: $displayMode,
                options: LiveRideDisplayMode.allCases,
                titleProvider: { mode in
                    switch mode {
                    case .cockpit: return isFr ? "Compteur" : "Cockpit"
                    case .map: return isFr ? "Carte" : "Map"
                    }
                }
            )
        }
    }

    @ViewBuilder
    private var gpsStatusBadge: some View {
        if session.isSimulating {
            HStack(spacing: 5) {
                Circle().fill(CadenceColors.volt).frame(width: 7, height: 7)
                Text(isFr ? "Mode démo (4×)" : "Demo preview (4×)")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(CadenceColors.volt)
            }
        } else if session.hasGpsFix {
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Circle().fill(CadenceColors.beaconGreen).frame(width: 7, height: 7)
                    Text(isFr ? "GPS verrouillé" : "GPS locked")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(CadenceColors.beaconGreen)
                }
                freeRidePill
            }
        } else if session.gpsAuthorizationStatus == .denied || session.gpsAuthorizationStatus == .restricted {
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Circle().fill(CadenceColors.beaconRed).frame(width: 7, height: 7)
                    Text(isFr ? "GPS désactivé dans Réglages" : "GPS disabled in Settings")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(CadenceColors.beaconRed)
                }
                freeRidePill
            }
        } else {
            HStack(spacing: 8) {
                Button {
                    session.requestLocationPermissionIfNeeded()
                } label: {
                    HStack(spacing: 5) {
                        Circle().fill(CadenceColors.beaconAmber).frame(width: 7, height: 7)
                        Text(isFr ? "Recherche GPS…" : "Searching GPS…")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(CadenceColors.beaconAmber)
                    }
                }
                .buttonStyle(.plain)
                freeRidePill
            }
        }
    }

    @ViewBuilder
    private var freeRidePill: some View {
        if session.isFreeRideMode {
            Button {
                session.toggleFreeRideMode()
            } label: {
                HStack(spacing: 4) {
                    CadenceKeylineIcon(.compass, size: 11)
                    Text(isFr ? "Trajet libre" : "Free ride")
                        .font(.caption2.weight(.semibold))
                }
                .foregroundStyle(Color(white: 0.85))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color.white.opacity(0.14))
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(!session.hasPlannedPolyline)
        }
    }

    // MARK: - Off-Route Warning

    private var offRouteBanner: some View {
        HStack(spacing: 10) {
            CadenceKeylineIcon(.triangleAlert, size: 18)
                .foregroundStyle(.white)
            VStack(alignment: .leading, spacing: 1) {
                Text(isFr ? "Hors trace" : "Off route")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                Text(
                    isFr
                        ? "À \(Int(session.distanceFromRouteM.rounded())) m de l'itinéraire prévu"
                        : "\(Int(session.distanceFromRouteM.rounded())) m away from planned route"
                )
                .font(.caption.weight(.medium))
                .foregroundStyle(.white.opacity(0.9))
            }
            Spacer(minLength: 6)
            Button {
                withAnimation(CadenceMotion.standardSpring) {
                    session.enableFreeRideMode()
                }
            } label: {
                Text(isFr ? "Ignorer" : "Ignore route")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(CadenceColors.beaconRed)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(.white)
                    .clipShape(Capsule())
            }
            .buttonStyle(CadencePressScaleButtonStyle())
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(CadenceColors.beaconRed)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Primary Telemetry Card

    private var primaryTelemetryCard: some View {
        VStack(spacing: 14) {
            HStack(alignment: .lastTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(isFr ? "VITESSE" : "SPEED")
                        .font(.caption2.weight(.bold))
                        .tracking(0.8)
                        .foregroundStyle(Color(white: 0.58))
                    HStack(alignment: .lastTextBaseline, spacing: 4) {
                        Text(String(format: "%.1f", session.currentSpeedKmH))
                            .font(CadenceFonts.font(size: 52, weight: .bold, voice: .rounded, relativeTo: .largeTitle, tabular: true))
                            .foregroundStyle(.white)
                        Text("km/h")
                            .font(CadenceFonts.font(size: 15, weight: .semibold, voice: .rounded, relativeTo: .subheadline))
                            .foregroundStyle(Color(white: 0.6))
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 6) {
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(isFr ? "ARRIVÉE EST." : "LIVE ETA")
                            .font(.caption2.weight(.bold))
                            .tracking(0.8)
                            .foregroundStyle(Color(white: 0.58))
                        Text(session.liveEtaHHMM)
                            .font(CadenceFonts.font(size: 24, weight: .bold, voice: .rounded, relativeTo: .title2, tabular: true))
                            .foregroundStyle(CadenceColors.volt)
                    }
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(isFr ? "CHRONO" : "ELAPSED")
                            .font(.caption2.weight(.bold))
                            .tracking(0.8)
                            .foregroundStyle(Color(white: 0.58))
                        Text(formatHMS(session.elapsedSeconds))
                            .font(CadenceFonts.font(size: 16, weight: .bold, voice: .rounded, relativeTo: .headline, tabular: true))
                            .foregroundStyle(.white)
                    }
                }
            }

            // Route progress strip
            VStack(spacing: 6) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color(white: 0.16))
                        Capsule()
                            .fill(CadenceColors.volt)
                            .frame(width: max(8, geo.size.width * session.progressFraction))
                    }
                }
                .frame(height: 8)

                HStack {
                    Text(String(format: isFr ? "%.1f km parcourus" : "%.1f km ridden", session.progressKm))
                        .font(CadenceFonts.font(size: 12.5, weight: .semibold, voice: .rounded, relativeTo: .caption, tabular: true))
                        .foregroundStyle(Color(white: 0.72))
                    Spacer()
                    Text(String(format: isFr ? "%.1f km restants" : "%.1f km left", session.remainingKm))
                        .font(CadenceFonts.font(size: 12.5, weight: .bold, voice: .rounded, relativeTo: .caption, tabular: true))
                        .foregroundStyle(.white)
                }
            }
        }
        .padding(16)
        .background(CadenceColors.card)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(CadenceColors.hairline, lineWidth: 1)
        )
    }

    // MARK: - Next Up Radar (Water, Bakery & Climb)

    private var upcomingRadarCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(isFr ? "PROCHAINS REPÈRES" : "UP NEXT ON ROUTE")
                .font(.caption2.weight(.bold))
                .tracking(0.8)
                .foregroundStyle(Color(white: 0.56))

            // Next Water
            upcomingRow(
                icon: .droplet,
                tint: CadenceColors.hex("#38BDF8"),
                title: session.upcoming.nextWater?.amenity.name ?? (isFr ? "Aucun point d'eau détecté" : "No water stop scanned yet"),
                subtitle: session.upcoming.nextWater.map { stop in
                    String(format: "ETA %@%@", stop.etaHHMM, stop.isPinned ? (isFr ? " · Épinglé" : " · Pinned") : "")
                } ?? (isFr ? "Actualise le radar ravitaillement" : "Refresh Resupply Radar when online"),
                distanceText: session.upcoming.nextWater.map { formatKmAhead($0.distanceAheadKm) } ?? "—",
                badgeText: nil,
                badgeColor: nil
            )

            Divider().overlay(CadenceColors.dividerHairline)

            // Next Bakery / Food
            let food = session.upcoming.nextFood
            let foodBadge: (String, Color)? = {
                guard let status = food?.openingStatus else { return nil }
                switch status {
                case .open:
                    return (isFr ? "Ouvert" : "Open", CadenceColors.beaconGreen)
                case .closingSoon:
                    return (isFr ? "Ferme tôt" : "Closing", CadenceColors.beaconAmber)
                case .closed:
                    return (isFr ? "Fermé" : "Closed", CadenceColors.beaconRed)
                case .unknown:
                    return nil
                }
            }()

            upcomingRow(
                icon: .baguette,
                tint: CadenceColors.hex("#FB923C"),
                title: food?.amenity.name ?? (isFr ? "Aucune boulangerie détectée" : "No bakery / food stop ahead"),
                subtitle: food.map { stop in
                    if let detail = stop.openingDetail, !detail.isEmpty {
                        return "ETA \(stop.etaHHMM) · \(detail)"
                    }
                    return "ETA \(stop.etaHHMM)"
                } ?? (isFr ? "Emporte assez de vivres" : "Carry enough snacks for the stretch"),
                distanceText: food.map { formatKmAhead($0.distanceAheadKm) } ?? "—",
                badgeText: foodBadge?.0,
                badgeColor: foodBadge?.1
            )

            if let climb = session.upcoming.nextClimb {
                Divider().overlay(CadenceColors.dividerHairline)

                upcomingRow(
                    icon: .mountain,
                    tint: CadenceColors.volt,
                    title: climb.climb.name,
                    subtitle: climb.isCurrentlyClimbing
                        ? (isFr
                           ? "En montée · +\(climb.climb.elevationGainM) m · \(String(format: "%.1f%%", climb.climb.avgGradePct))"
                           : "Climbing now · +\(climb.climb.elevationGainM) m · \(String(format: "%.1f%%", climb.climb.avgGradePct))")
                        : "+\(climb.climb.elevationGainM) m · \(String(format: "%.1f%%", climb.climb.avgGradePct)) · \(String(format: "%.1f km", climb.climb.lengthKm))",
                    distanceText: climb.isCurrentlyClimbing
                        ? formatKmAhead(climb.distanceToSummitKm)
                        : formatKmAhead(climb.distanceToStartKm),
                    badgeText: climb.climb.category == .hill ? nil : "Cat \(climb.climb.category.rawValue)",
                    badgeColor: CadenceColors.volt
                )
            }
        }
        .padding(16)
        .background(CadenceColors.card)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(CadenceColors.hairline, lineWidth: 1)
        )
    }

    private func upcomingRow(
        icon: CadenceIconName,
        tint: Color,
        title: String,
        subtitle: String,
        distanceText: String,
        badgeText: String?,
        badgeColor: Color?
    ) -> some View {
        HStack(spacing: 12) {
            CadenceKeylineIcon(icon, size: 16)
                .foregroundStyle(tint)
                .frame(width: 36, height: 36)
                .background(tint.opacity(0.16))
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(title)
                        .font(CadenceFonts.font(size: 14.5, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    if let badgeText, let badgeColor {
                        Text(badgeText)
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(badgeColor == CadenceColors.volt ? CadenceColors.hex("#111111") : .white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(badgeColor)
                            .clipShape(Capsule())
                    }
                }
                Text(subtitle)
                    .font(CadenceFonts.font(size: 12, weight: .medium, voice: .sharp, relativeTo: .caption))
                    .foregroundStyle(Color(white: 0.62))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(distanceText)
                .font(CadenceFonts.font(size: 17, weight: .bold, voice: .rounded, relativeTo: .headline, tabular: true))
                .foregroundStyle(.white)
                .fixedSize(horizontal: true, vertical: false)
        }
    }

    // MARK: - Glove-Friendly Fuel & Hydration Timers

    private var fuelHydrationTimersRow: some View {
        HStack(spacing: 12) {
            // Eat Timer Button
            Button {
                session.logSnack()
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        CadenceKeylineIcon(.flame, size: 16)
                            .foregroundStyle(session.isEatDue ? CadenceColors.hex("#111111") : CadenceColors.volt)
                        Spacer()
                        Text("\(session.snacksLogged)×")
                            .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption, tabular: true))
                            .foregroundStyle(session.isEatDue ? CadenceColors.hex("#111111").opacity(0.8) : Color(white: 0.6))
                    }

                    Text(
                        !session.isFuelReminderEnabled
                            ? (isFr ? "Eau seule" : "Water only")
                            : (session.isEatDue ? (isFr ? "MANGER !" : "EAT NOW") : formatMS(max(0, session.eatCountdownSeconds)))
                    )
                        .font(CadenceFonts.font(size: 28, weight: .bold, voice: .rounded, relativeTo: .title2, tabular: true))
                        .foregroundStyle(session.isEatDue ? CadenceColors.hex("#111111") : .white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    Text(
                        !session.isFuelReminderEnabled
                            ? (isFr ? "Sortie courte (< 45 min)" : "Short ride (< 45 min)")
                            : (isFr ? "Toucher : mangé (+1)" : "Tap when eaten (+1)")
                    )
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(session.isEatDue ? CadenceColors.hex("#111111").opacity(0.85) : Color(white: 0.62))
                        .lineLimit(1)
                }
                .padding(14)
                .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
                .background(session.isEatDue ? CadenceColors.volt : CadenceColors.card)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(session.isEatDue ? CadenceColors.volt : CadenceColors.hairline, lineWidth: session.isEatDue ? 1.5 : 1)
                )
            }
            .buttonStyle(CadencePressScaleButtonStyle())

            // Sip Timer Button
            Button {
                session.logSip()
            } label: {
                let sky = CadenceColors.hex("#38BDF8")
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        CadenceKeylineIcon(.droplet, size: 16)
                            .foregroundStyle(session.isSipDue ? CadenceColors.hex("#082F49") : sky)
                        Spacer()
                        Text("\(session.sipsLogged)×")
                            .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption, tabular: true))
                            .foregroundStyle(session.isSipDue ? CadenceColors.hex("#082F49").opacity(0.8) : Color(white: 0.6))
                    }

                    Text(
                        !session.isHydrationReminderEnabled
                            ? (isFr ? "Manuel" : "Manual")
                            : (session.isSipDue ? (isFr ? "BOIRE !" : "SIP NOW") : formatMS(max(0, session.sipCountdownSeconds)))
                    )
                    .font(CadenceFonts.font(size: 28, weight: .bold, voice: .rounded, relativeTo: .title2, tabular: true))
                        .foregroundStyle(session.isSipDue ? CadenceColors.hex("#082F49") : .white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    Text(isFr ? "Toucher : bu (+1)" : "Tap when sipped (+1)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(session.isSipDue ? CadenceColors.hex("#082F49").opacity(0.85) : Color(white: 0.62))
                        .lineLimit(1)
                }
                .padding(14)
                .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
                .background(session.isSipDue ? sky : CadenceColors.card)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(session.isSipDue ? sky : CadenceColors.hairline, lineWidth: session.isSipDue ? 1.5 : 1)
                )
            }
            .buttonStyle(CadencePressScaleButtonStyle())
        }
    }

    // MARK: - Live Map Panel

    private var liveMapPanel: some View {
        let pinnedIds = Set((session.trip.pinnedAmenities ?? []).map(\.id))
        let highlight = (session.snappedCoordinate ?? session.currentCoordinate).map { coord in
            MapScrubHighlight(coordinate: coord, distanceKm: session.progressKm)
        }
        let pins = session.amenities.prefix(30).map { amenity in
            MapResupplyPin(
                amenity: amenity,
                isPinned: pinnedIds.contains(amenity.id)
            )
        }
        let mapState = MapRenderState(
            theme: .oledDark,
            routeCoordinates: session.trip.route.coordinates ?? [],
            scrubHighlight: highlight,
            resupplyPins: pins,
            cameraFitToken: 1
        )

        return ZStack(alignment: .bottom) {
            CadenceMapView(
                state: mapState,
                edgePadding: UIEdgeInsets(top: 32, left: 24, bottom: 90, right: 24),
                showsMapChrome: false
            )
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .padding(.horizontal, 16)

            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(String(format: "%.1f km/h", session.currentSpeedKmH))
                        .font(CadenceFonts.font(size: 18, weight: .bold, voice: .rounded, relativeTo: .headline, tabular: true))
                        .foregroundStyle(.white)
                    Text(String(format: isFr ? "%.1f km restants" : "%.1f km left", session.remainingKm))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color(white: 0.7))
                }
                Spacer()
                if let water = session.upcoming.nextWater {
                    HStack(spacing: 6) {
                        Image(systemName: "drop.fill")
                            .foregroundStyle(CadenceColors.hex("#38BDF8"))
                        Text(formatKmAhead(water.distanceAheadKm))
                            .font(CadenceFonts.font(size: 15, weight: .bold, voice: .rounded, relativeTo: .subheadline, tabular: true))
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.1))
                    .clipShape(Capsule())
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .padding(.horizontal, 28)
            .padding(.bottom, 14)
        }
        .frame(maxHeight: .infinity)
    }

    // MARK: - Bottom Glove-Friendly Controls

    private var bottomControlBar: some View {
        HStack(spacing: 12) {
            Button {
                session.togglePause()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: session.isPaused ? "play.fill" : "pause.fill")
                        .font(.system(size: 15, weight: .bold))
                    Text(session.isPaused ? (isFr ? "Reprendre" : "Resume") : (isFr ? "Pause" : "Pause"))
                        .font(CadenceFonts.font(size: 15, weight: .bold, voice: .rounded, relativeTo: .headline))
                }
                .foregroundStyle(session.isPaused ? CadenceColors.hex("#111111") : .white)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(session.isPaused ? CadenceColors.volt : Color(white: 0.16))
                .clipShape(Capsule())
                .overlay(
                    Capsule().strokeBorder(
                        session.isPaused ? CadenceColors.volt : CadenceColors.hairline,
                        lineWidth: 1
                    )
                )
            }
            .buttonStyle(CadencePressScaleButtonStyle())

            HoldToConfirmButton(
                isFr ? "Maintenir : Fin" : "Hold to Finish",
                systemImage: "flag.checkered",
                duration: 0.9
            ) {
                session.finishRide()
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Finished Ride Summary

    private var finishedSummaryView: some View {
        VStack(spacing: 20) {
            Spacer()

            Image(systemName: "flag.checkered.circle.fill")
                .font(.system(size: 56))
                .foregroundStyle(CadenceColors.volt)

            VStack(spacing: 4) {
                Text(isFr ? "Sortie terminée !" : "Ride complete!")
                    .font(CadenceFonts.font(size: 26, weight: .bold, voice: .rounded, relativeTo: .title))
                    .foregroundStyle(.white)
                Text(session.trip.name)
                    .font(.subheadline)
                    .foregroundStyle(Color(white: 0.65))
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                summaryTile(
                    label: isFr ? "Distance" : "Distance",
                    value: String(format: "%.1f km", session.progressKm)
                )
                summaryTile(
                    label: isFr ? "Durée" : "Elapsed",
                    value: formatHMS(session.elapsedSeconds)
                )
                summaryTile(
                    label: isFr ? "Vitesse moy." : "Avg speed",
                    value: String(format: "%.1f km/h", session.averageSpeedKmH)
                )
                VStack(alignment: .leading, spacing: 6) {
                    Text((isFr ? "Ravito pris" : "Fuel logged").uppercased())
                        .font(.caption2.weight(.bold))
                        .tracking(0.6)
                        .foregroundStyle(Color(white: 0.56))
                    HStack(spacing: 10) {
                        HStack(spacing: 4) {
                            Text("\(session.snacksLogged)")
                                .font(CadenceFonts.font(size: 20, weight: .bold, voice: .rounded, relativeTo: .title3, tabular: true))
                                .foregroundStyle(.white)
                            CadenceKeylineIcon(.banana, size: 16)
                                .foregroundStyle(CadenceColors.volt)
                        }
                        Text("·")
                            .font(CadenceFonts.font(size: 20, weight: .bold, voice: .rounded, relativeTo: .title3))
                            .foregroundStyle(Color(white: 0.45))
                        HStack(spacing: 4) {
                            Text("\(session.sipsLogged)")
                                .font(CadenceFonts.font(size: 20, weight: .bold, voice: .rounded, relativeTo: .title3, tabular: true))
                                .foregroundStyle(.white)
                            CadenceKeylineIcon(.droplet, size: 16)
                                .foregroundStyle(CadenceColors.hex("#38BDF8"))
                        }
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CadenceColors.card)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(CadenceColors.hairline, lineWidth: 1)
                )
            }
            .padding(.horizontal, 20)

            Spacer()

            Button {
                onEndSession()
                dismiss()
            } label: {
                Text(isFr ? "Retour au plan de sortie" : "Back to Ride Plan")
                    .font(CadenceFonts.font(size: 16, weight: .bold, voice: .rounded, relativeTo: .headline))
                    .foregroundStyle(CadenceColors.hex("#111111"))
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(CadenceColors.volt)
                    .clipShape(Capsule())
            }
            .buttonStyle(CadencePressScaleButtonStyle())
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
    }

    private func summaryTile(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label.uppercased())
                .font(.caption2.weight(.bold))
                .tracking(0.6)
                .foregroundStyle(Color(white: 0.56))
            Text(value)
                .font(CadenceFonts.font(size: 20, weight: .bold, voice: .rounded, relativeTo: .title3, tabular: true))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CadenceColors.card)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(CadenceColors.hairline, lineWidth: 1)
        )
    }

    // MARK: - Formatters

    private func formatHMS(_ totalSeconds: Int) -> String {
        let s = max(0, totalSeconds)
        let h = s / 3600
        let m = (s % 3600) / 60
        let sec = s % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, sec)
        }
        return String(format: "%02d:%02d", m, sec)
    }

    private func formatMS(_ totalSeconds: Int) -> String {
        let s = max(0, totalSeconds)
        return String(format: "%02d:%02d", s / 60, s % 60)
    }

    private func formatKmAhead(_ km: Double) -> String {
        if km < 1.0 {
            return "\(Int((km * 1000).rounded())) m"
        }
        return String(format: "%.1f km", km)
    }
}
