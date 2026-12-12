import SwiftUI
import CadenceCore
import CadenceDesignSystem

public struct RidePlanView: View {
    @Environment(CadenceAppState.self) private var appState
    @State private var viewModel: RidePlanViewModel?

    private let trip: TripProfile

    public init(trip: TripProfile) {
        self.trip = trip
    }

    public var body: some View {
        Group {
            if let vm = viewModel {
                RidePlanContentView(viewModel: vm)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(CadenceColors.canvas)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .onAppear {
            if viewModel == nil {
                let vm = RidePlanViewModel(trip: trip, appState: appState)
                if let tabRaw = appState.initialRidePlanTabRaw,
                   let tab = RidePlanTab(rawValue: tabRaw) {
                    vm.selectedTab = tab
                    appState.initialRidePlanTabRaw = nil
                }
                viewModel = vm
                Task {
                    async let amenitiesTask: Void = vm.refreshCorridorAmenities()
                    async let sectorTask: Void = vm.refreshRouteSectorForecast()
                    _ = await (amenitiesTask, sectorTask)
                }
            }
        }
        .onChange(of: trip) { previous, updated in
            if let vm = viewModel {
                vm.trip = updated
                let needsWeatherRefresh =
                    previous.route.distanceKm != updated.route.distanceKm
                    || previous.route.targetSpeedKmH != updated.route.targetSpeedKmH
                    || previous.route.pacingMode != updated.route.pacingMode
                    || previous.route.targetEffortWatts != updated.route.targetEffortWatts
                    || previous.departureDate != updated.departureDate
                    || previous.departureTime != updated.departureTime
                    || previous.arriveAtMode != updated.arriveAtMode
                    || previous.office.targetGateArrivalTime != updated.office.targetGateArrivalTime
                if needsWeatherRefresh {
                    Task {
                        await vm.refreshRouteSectorForecast()
                    }
                }
            }
        }
    }
}

@MainActor
private final class RidePlanDockTracker {
    var topNavBottomY: CGFloat = 0
    var inlineTabsMinY: CGFloat?
}

private struct RidePlanContentView: View {
    @Environment(CadenceAppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: RidePlanViewModel
    @State private var showDeleteConfirmation = false
    @State private var dockTracker = RidePlanDockTracker()
    @State private var isAtTop = true
    @State private var isTabsPinned = false
    private var isFr: Bool { viewModel.lang == .fr }

    private func reconcileTabsPinned() {
        guard dockTracker.topNavBottomY > 0,
              let inlineMinY = dockTracker.inlineTabsMinY else {
            return
        }
        // 4pt hysteresis prevents flicker when resting right on the dock edge
        let shouldPin = isTabsPinned
            ? (inlineMinY <= dockTracker.topNavBottomY + 4)
            : (inlineMinY <= dockTracker.topNavBottomY)
        if isTabsPinned != shouldPin {
            withAnimation(.snappy(duration: 0.24, extraBounce: 0)) {
                isTabsPinned = shouldPin
            }
        }
    }

    private var layer2TabBar: some View {
        CadenceSegmentedControl(
            selection: $viewModel.selectedTab,
            options: RidePlanTab.allCases,
            titleProvider: { tab in
                switch tab {
                case .schedule: return isFr ? "Horaire" : "Schedule"
                case .fuel: return isFr ? "Ravitaillement" : "Fuel"
                case .weather: return isFr ? "Météo & Effort" : "Weather"
                }
            }
        )
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                // Non-lazy VStack keeps HeroMapCardView's Metal map mounted smoothly
                // and guarantees deterministic layout geometry at 120fps.
                VStack(spacing: 16) {
                    // Layer 1: Full-Bleed Hero Map + Bento KPIs + Ride Brief + Optional Partner Sync
                    VStack(spacing: 16) {
                        HeroMapCardView(viewModel: viewModel)
                        RideBriefCardView(viewModel: viewModel) { targetTab in
                            withAnimation(CadenceMotion.snappySpring) {
                                viewModel.selectedTab = targetTab
                                proxy.scrollTo("layer2-anchor", anchor: .top)
                            }
                        }
                        if viewModel.showPartnerSync {
                            PartnerSyncCardView(viewModel: viewModel)
                        }
                    }
                    .padding(.horizontal, 16)

                    // Inline Layer 2 Tab Switcher (hands off smoothly into safeAreaBar at top)
                    layer2TabBar
                        .id("layer2-anchor")
                        .padding(.horizontal, 16)
                        .padding(.top, 2)
                        .padding(.bottom, 10)
                        .opacity(isTabsPinned ? 0 : 1)
                        .allowsHitTesting(!isTabsPinned)
                        .onGeometryChange(for: CGFloat.self) { geo in
                            geo.frame(in: .global).minY.rounded()
                        } action: { minY in
                            dockTracker.inlineTabsMinY = minY
                            reconcileTabsPinned()
                        }

                    // Layer 2 Content
                    Group {
                        switch viewModel.selectedTab {
                        case .schedule:
                            ScheduleChecklistTabView(viewModel: viewModel)
                        case .fuel:
                            FuelResupplyTabView(viewModel: viewModel)
                        case .weather:
                            WeatherEffortTabView(viewModel: viewModel)
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.top, 4)
                .padding(.bottom, 32)
            }
            .onScrollGeometryChange(for: Bool.self) { geo in
                (geo.contentOffset.y + geo.contentInsets.top) <= 1
            } action: { _, atTop in
                if isAtTop != atTop {
                    withAnimation(.easeOut(duration: 0.18)) {
                        isAtTop = atTop
                    }
                }
                if atTop && isTabsPinned {
                    withAnimation(.snappy(duration: 0.24, extraBounce: 0)) {
                        isTabsPinned = false
                    }
                }
            }
            .cadenceTopScrollBar(isAtTop: isAtTop) {
                VStack(spacing: 0) {
                    VStack(spacing: 8) {
                        // Floating Standard Liquid Glass Top Bar: [← Home]  Ride plan  [sliders] [M]
                        mobileRidePlanTopBar
                            .padding(.horizontal, 16)

                        if let stages = viewModel.trip.stages, stages.count > 1 {
                            multiDayStageStrip(stages: stages)
                        }
                    }
                    .padding(.top, 4)
                    .padding(.bottom, 10)
                    .onGeometryChange(for: CGFloat.self) { geo in
                        geo.frame(in: .global).maxY.rounded()
                    } action: { maxY in
                        if maxY > 0 && abs(dockTracker.topNavBottomY - maxY) > 0.5 {
                            dockTracker.topNavBottomY = maxY
                            reconcileTabsPinned()
                        }
                    }

                    if isTabsPinned {
                        layer2TabBar
                            .padding(.horizontal, 16)
                            .padding(.top, 2)
                            .padding(.bottom, 10)
                            .transition(
                                .opacity
                                    .combined(with: .scale(scale: 0.985, anchor: .top))
                            )
                    }
                }
            }
        }
        .background(CadenceColors.canvas)
        .confirmationDialog(
            isFr ? "Supprimer cette sortie ?" : "Delete this ride?",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button(isFr ? "Supprimer « \(viewModel.trip.name) »" : "Delete \"\(viewModel.trip.name)\"", role: .destructive) {
                let idToDelete = viewModel.trip.id
                Task {
                    CadenceHaptics.warning()
                    await appState.deleteTrip(idToDelete)
                    dismiss()
                }
            }
            Button(isFr ? "Annuler" : "Cancel", role: .cancel) {}
        } message: {
            Text(
                isFr
                    ? "Cette sortie sera supprimée de cet iPhone et de ton compte cloud."
                    : "This ride will be removed from this iPhone and synced to your cloud account."
            )
        }
    }

    private var mobileRidePlanTopBar: some View {
        let initials: String = {
            let trimmed = (appState.userProfile.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if let first = trimmed.first { return String(first).uppercased() }
            return "M"
        }()

        return CadenceGlassContainer(spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    dismiss()
                } label: {
                    HStack(spacing: 5) {
                        CadenceKeylineIcon(.arrowLeft, size: 14)
                        Text(isFr ? "Accueil" : "Home")
                            .font(CadenceFonts.font(size: 13, weight: .semibold, voice: .rounded, relativeTo: .caption))
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 14)
                    .frame(height: 38)
                    .contentShape(Capsule())
                }
                .buttonStyle(CadencePressScaleButtonStyle())
                .cadenceLiquidGlass(in: Capsule())

                Spacer()

                Text(isFr ? "Plan de sortie" : "Ride plan")
                    .font(CadenceFonts.font(size: 15, weight: .semibold, voice: .rounded, relativeTo: .subheadline))
                    .foregroundStyle(CadenceColors.ink)

                Spacer()

                // Trip Setup button
                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    appState.activeTripId = viewModel.trip.id
                    appState.activeSheet = .tripSetup
                } label: {
                    CadenceKeylineIcon(.slidersHorizontal, size: 15)
                        .foregroundStyle(.primary)
                        .frame(width: 38, height: 38)
                        .contentShape(Circle())
                }
                .buttonStyle(CadencePressScaleButtonStyle())
                .cadenceLiquidGlass(in: Circle())
                .accessibilityLabel(isFr ? "Configurer la sortie" : "Trip setup")

                // Profile / Bike / Switcher Menu
                Menu {
                    Button {
                        appState.navigationPath.append(.ridePassport(initialTripId: viewModel.trip.id))
                    } label: {
                        let isStamped = RidePassportEngine.readMetadata(from: viewModel.trip).isStamped
                        Label(
                            isStamped
                                ? (isFr ? "Voir le tampon du carnet" : "View passport stamp")
                                : (isFr ? "Tamponner dans le carnet" : "Stamp in Ride Passport"),
                            systemImage: "seal.fill"
                        )
                    }
                    Button {
                        appState.activeTripId = viewModel.trip.id
                        appState.activeSheet = .shareStudio
                    } label: {
                        Label(isFr ? "Studio de partage (9:16)" : "Share Studio (9:16)", systemImage: "photo.on.rectangle.angled")
                    }
                    Button {
                        appState.activeSheet = .garage
                    } label: {
                        Label(isFr ? "Mon vélo & réglages" : "Your bike & specs", systemImage: "bicycle")
                    }
                    Button {
                        appState.activeSheet = .tripSwitcher
                    } label: {
                        Label(isFr ? "Changer de sortie" : "Switch ride", systemImage: "arrow.left.arrow.right")
                    }
                    Button {
                        Task {
                            CadenceHaptics.success()
                            let copy = await appState.duplicateTrip(viewModel.trip)
                            appState.navigationPath = [.ridePlan(tripId: copy.id)]
                        }
                    } label: {
                        Label(isFr ? "Dupliquer cette sortie" : "Duplicate ride", systemImage: "doc.on.doc")
                    }
                    Divider()
                    Button {
                        appState.navigationPath.append(.settings)
                    } label: {
                        Label(isFr ? "Réglages" : "Settings", systemImage: "gearshape")
                    }
                    Divider()
                    Button(role: .destructive) {
                        showDeleteConfirmation = true
                    } label: {
                        Label(isFr ? "Supprimer cette sortie" : "Delete ride", systemImage: "trash")
                    }
                } label: {
                    Text(initials)
                        .font(CadenceFonts.font(size: 13, weight: .bold, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(.primary)
                        .frame(width: 38, height: 38)
                        .overlay(alignment: .bottomTrailing) {
                            if appState.syncStatus == .synced {
                                Circle()
                                    .fill(CadenceColors.beaconGreen)
                                    .frame(width: 7, height: 7)
                                    .padding(5)
                            } else if appState.syncStatus == .syncing {
                                Circle()
                                    .fill(Color.orange)
                                    .frame(width: 7, height: 7)
                                    .padding(5)
                            } else if !appState.hasCompletedOnboarding {
                                Circle()
                                    .fill(CadenceColors.beaconRed)
                                    .frame(width: 7, height: 7)
                                    .padding(5)
                            }
                        }
                        .contentShape(Circle())
                        .cadenceLiquidGlass(in: Circle())
                }
                .accessibilityLabel(isFr ? "Profil et vélo" : "Profile and bike")
            }
        }
    }

    private func multiDayStageStrip(stages: [TripStage]) -> some View {
        let activeIdx = max(0, min(viewModel.trip.activeStageIndex ?? 0, stages.count - 1))
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(Array(stages.enumerated()), id: \.element.id) { idx, stage in
                    let isActive = idx == activeIdx
                    Button {
                        Task { @MainActor in CadenceHaptics.selection() }
                        viewModel.switchToStage(idx)
                    } label: {
                        HStack(spacing: 4) {
                            Text(isFr ? "Jour \(stage.dayNumber)" : "Day \(stage.dayNumber)")
                                .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption))
                            Text("\(Int(stage.route.distanceKm.rounded())) km")
                                .font(CadenceFonts.font(size: 11, weight: .medium, voice: .rounded, relativeTo: .caption2))
                                .opacity(0.75)
                        }
                        .foregroundStyle(isActive ? Color(red: 17 / 255, green: 17 / 255, blue: 17 / 255) : CadenceColors.ink)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(isActive ? CadenceColors.volt : CadenceColors.card)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                }

                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    appState.activeTripId = viewModel.trip.id
                    appState.pendingLongRouteTrip = nil
                    appState.slicerInitialDays = nil
                    appState.activeSheet = .stageSlicer
                } label: {
                    HStack(spacing: 4) {
                        CadenceKeylineIcon(.slidersHorizontal, size: 12)
                        Text(isFr ? "Étapes" : "Edit cuts")
                            .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                    }
                    .foregroundStyle(CadenceColors.inkSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(CadenceColors.pod)
                    .clipShape(Capsule())
                }
                .buttonStyle(CadencePressScaleButtonStyle())
            }
            .padding(.horizontal, 16)
        }
    }
}
