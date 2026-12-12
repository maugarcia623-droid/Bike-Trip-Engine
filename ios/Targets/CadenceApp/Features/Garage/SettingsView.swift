import SwiftUI
import CadenceCore
import CadenceServices
import CadenceDesignSystem

private enum SettingsAuthMode: String, CaseIterable, Identifiable {
    case signIn
    case signUp
    case magicLink
    case resetPassword
    var id: String { rawValue }
}

public struct SettingsView: View {
    @Environment(CadenceAppState.self) private var appState

    @State private var authMode: SettingsAuthMode = .signIn
    @State private var email: String = ""
    @State private var password: String = ""
    @State private var authMessage: String?
    @State private var isWorking: Bool = false

    public init() {}

    private var isFr: Bool { appState.lang == .fr }

    public var body: some View {
        @Bindable var state = appState

        ScrollView {
            VStack(spacing: 16) {
                CadenceCard(
                    title: isFr ? "Apparence" : "Appearance",
                    headerIcon: { Image(systemName: "circle.lefthalf.filled") }
                ) {
                    CadenceSegmentedControl(
                        selection: $state.appearanceMode,
                        options: CadenceAppearanceMode.allCases,
                        titleProvider: { isFr ? $0.labelFr : $0.labelEn }
                    )
                }

                CadenceCard(
                    title: isFr ? "Langue" : "Language",
                    headerIcon: { Image(systemName: "globe") }
                ) {
                    HStack(spacing: 8) {
                        CadenceChip(
                            "English",
                            theme: appState.lang == .en ? .yellowVest : .greyscale,
                            isSelected: appState.lang == .en
                        ) {
                            appState.lang = .en
                        }
                        CadenceChip(
                            "Français (tu)",
                            theme: appState.lang == .fr ? .yellowVest : .greyscale,
                            isSelected: appState.lang == .fr
                        ) {
                            appState.lang = .fr
                        }
                    }
                }

                CadenceCard(
                    title: isFr ? "Activités en direct & Dynamic Island" : "Live Activities & Dynamic Island",
                    subtitle: isFr
                        ? "Lance automatiquement ta timeline (réveil, petit-déjeuner, « Prêt à rouler ? », ravito, arrêt eau et récupération) avec vibrations Apple Watch."
                        : "Automatically arms your full ride timeline (wake-up, breakfast, \"Ready to ride?\", fuel cues, stops & recovery) with gentle Apple Watch taps.",
                    headerIcon: { Image(systemName: "waveform.path.ecg") }
                ) {
                    VStack(alignment: .leading, spacing: 12) {
                        Toggle(
                            isOn: Binding(
                                get: { appState.liveTimeline.autoLaunchEnabled },
                                set: { enabled in
                                    appState.liveTimeline.autoLaunchEnabled = enabled
                                    Task {
                                        await appState.liveTimeline.scheduleMorningNudgeIfNeeded(
                                            trips: appState.trips,
                                            riderSpecs: appState.riderSpecs,
                                            lang: appState.lang
                                        )
                                    }
                                }
                            )
                        ) {
                            Text(isFr ? "Lancer automatiquement les activités en direct" : "Automatically launch Live Activities")
                                .font(CadenceFonts.font(size: 14, weight: .semibold, voice: .rounded, relativeTo: .subheadline))
                                .foregroundStyle(CadenceColors.ink)
                        }
                        .tint(CadenceColors.volt)

                        HStack(spacing: 8) {
                            BeaconDot(
                                tone: appState.liveTimeline.areActivitiesEnabled ? .green : .red,
                                size: 7
                            )
                            Text(
                                appState.liveTimeline.areActivitiesEnabled
                                    ? (isFr ? "Activités en direct activées sur cet iPhone" : "Live Activities enabled on this iPhone")
                                    : (isFr ? "Active les Activités en direct dans Réglages iOS" : "Enable Live Activities in iOS Settings")
                            )
                            .font(.caption.weight(.medium))
                            .foregroundStyle(CadenceColors.inkSecondary)
                        }

                        LaneDivider()

                        VStack(alignment: .leading, spacing: 8) {
                            Text(isFr ? "Rappels d'hydratation en sortie" : "Ride hydration reminders")
                                .font(CadenceFonts.font(size: 13.5, weight: .semibold, voice: .rounded, relativeTo: .subheadline))
                                .foregroundStyle(CadenceColors.ink)

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(HydrationReminderCadence.allCases) { option in
                                        let isSelected = appState.liveTimeline.hydrationCadence == option
                                        CadenceChip(
                                            hydrationCadenceLabel(option),
                                            theme: isSelected ? .sky : .greyscale,
                                            isSelected: isSelected
                                        ) {
                                            appState.liveTimeline.hydrationCadence = option
                                        }
                                    }
                                }
                            }

                            Text(
                                isFr
                                    ? "Auto ajuste selon la météo : toutes les 25 min par temps froid (≤ 12 °C), 20 min tempéré, 15 min par chaleur."
                                    : "Auto adapts to weather: every 25 min in cold winter rides (≤ 12°C), 20 min in mild weather, 15 min in heat."
                            )
                            .font(.caption)
                            .foregroundStyle(CadenceColors.inkMuted)
                            .fixedSize(horizontal: false, vertical: true)
                        }

                        if appState.liveTimeline.autoLaunchEnabled
                            && appState.liveTimeline.notificationAuthStatus == .notDetermined {
                            YellowVestButton(
                                isFr ? "Autoriser les rappels du matin" : "Allow morning ride-day alerts",
                                systemImage: "bell.badge.fill",
                                fullWidth: true
                            ) {
                                Task {
                                    _ = await appState.liveTimeline.requestNotificationPermission()
                                    await appState.liveTimeline.scheduleMorningNudgeIfNeeded(
                                        trips: appState.trips,
                                        riderSpecs: appState.riderSpecs,
                                        lang: appState.lang
                                    )
                                }
                            }
                        }
                    }
                    .task {
                        await appState.liveTimeline.refreshAuthorizationStatus()
                    }
                }

                CadenceCard(
                    title: isFr ? "Compteurs GPS" : "Bike computers",
                    subtitle: isFr
                        ? "Lie Garmin ou Wahoo une seule fois pour envoyer tes parcours sans fil depuis l'écran Export."
                        : "Link Garmin or Wahoo once to wirelessly push planned routes right from the Export sheet.",
                    headerIcon: { Image(systemName: "antenna.radiowaves.left.and.right") }
                ) {
                    HeadUnitConnectionsListView()
                }

                CadenceCard(
                    title: isFr ? "Sauvegarde cloud & compte" : "Cloud backup & account",
                    subtitle: isFr
                        ? "Fonctionne 100 % hors ligne sans compte. Connecte-toi pour synchroniser avec le web."
                        : "Works 100% locally with no account required. Sign in to sync with ridecadence.cc.",
                    headerIcon: { Image(systemName: "icloud.fill") }
                ) {
                    VStack(alignment: .leading, spacing: 12) {
                        if case .signedIn(let session) = appState.authState {
                            CadenceInsightText(
                                headline: session.user.email ?? (isFr ? "Compte connecté" : "Signed in"),
                                detail: isFr ? "Synchronisation active" : "Cloud sync active"
                            )
                            if let summary = appState.lastSyncSummary {
                                Text(summary)
                                    .cadenceFont(.caption)
                                    .foregroundStyle(CadenceColors.inkSecondary)
                            }
                            if let syncErr = appState.lastSyncError {
                                Text(syncErr)
                                    .cadenceFont(.caption)
                                    .foregroundStyle(CadenceColors.beaconRed)
                            }

                            HStack(spacing: 12) {
                                Button {
                                    Task { await appState.syncWithCloud(fullSync: true) }
                                } label: {
                                    HStack(spacing: 6) {
                                        if appState.syncStatus == .syncing {
                                            ProgressView()
                                                .controlSize(.small)
                                                .tint(CadenceColors.hex("#111111"))
                                        }
                                        Text(isFr ? "Synchroniser maintenant" : "Sync now")
                                            .cadenceFont(.chip)
                                            .foregroundStyle(CadenceColors.hex("#111111"))
                                    }
                                    .padding(.horizontal, 16)
                                    .frame(height: 38)
                                    .background(CadenceColors.volt)
                                    .clipShape(Capsule())
                                }
                                .buttonStyle(CadencePressScaleButtonStyle())
                                .disabled(appState.syncStatus == .syncing)

                                Button {
                                    Task { await appState.signOutFromCloud() }
                                } label: {
                                    Text(isFr ? "Se déconnecter" : "Sign out")
                                        .cadenceFont(.chip)
                                        .foregroundStyle(CadenceColors.beaconRed)
                                        .padding(.horizontal, 16)
                                        .frame(height: 38)
                                        .background(CadenceColors.pod)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(CadencePressScaleButtonStyle())
                            }
                        } else {
                            Picker("Auth Mode", selection: $authMode) {
                                Text(isFr ? "Connexion" : "Sign In").tag(SettingsAuthMode.signIn)
                                Text(isFr ? "Créer" : "Create").tag(SettingsAuthMode.signUp)
                                Text(isFr ? "Lien" : "Magic Link").tag(SettingsAuthMode.magicLink)
                                Text(isFr ? "Oublié" : "Reset").tag(SettingsAuthMode.resetPassword)
                            }
                            .pickerStyle(.segmented)

                            ConcentricPod(padding: 12) {
                                TextField("Email", text: $email)
                                    .textInputAutocapitalization(.never)
                                    .keyboardType(.emailAddress)
                                    .cadenceFont(.body, voice: .sharp, tabular: false)
                            }
                            if authMode == .signIn || authMode == .signUp {
                                ConcentricPod(padding: 12) {
                                    SecureField(isFr ? "Mot de passe" : "Password", text: $password)
                                        .cadenceFont(.body, voice: .sharp, tabular: false)
                                }
                            }
                            if let authMessage {
                                Text(authMessage)
                                    .cadenceFont(.caption)
                                    .foregroundStyle(CadenceColors.inkSecondary)
                            }

                            let ctaLabel: String = {
                                switch authMode {
                                case .signIn: return isFr ? "Se connecter" : "Sign in"
                                case .signUp: return isFr ? "Créer un compte" : "Create account"
                                case .magicLink: return isFr ? "Envoyer un lien magique" : "Send magic link"
                                case .resetPassword: return isFr ? "Réinitialiser le mot de passe" : "Send reset email"
                                }
                            }()
                            let needsPassword = (authMode == .signIn || authMode == .signUp)

                            YellowVestButton(
                                ctaLabel,
                                systemImage: "person.badge.key.fill",
                                isDisabled: isWorking || email.isEmpty || (needsPassword && password.isEmpty),
                                fullWidth: true
                            ) {
                                Task { await submitEmailAuth() }
                            }

                            Button {
                                Task { await signInWithApple() }
                            } label: {
                                Label(isFr ? "Continuer avec Apple" : "Continue with Apple", systemImage: "apple.logo")
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                    .foregroundStyle(CadenceColors.inkInverse)
                                    .padding(.horizontal, 16)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 44)
                                    .background(CadenceColors.ink)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(CadencePressScaleButtonStyle())
                            .disabled(isWorking)
                        }
                    }
                }

                CadenceCard(title: isFr ? "Actions" : "Actions") {
                    YellowVestButton(
                        isFr ? "Revoir l'assistant de départ" : "Replay setup wizard",
                        systemImage: "wand.and.stars",
                        fullWidth: true
                    ) {
                        appState.activeSheet = .onboarding
                    }
                }
            }
            .padding(16)
        }
        .background(CadenceColors.canvas)
        .navigationTitle(isFr ? "Réglages" : "Settings")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func submitEmailAuth() async {
        isWorking = true
        authMessage = nil
        defer { isWorking = false }

        do {
            switch authMode {
            case .signIn:
                let session = try await appState.authService.signIn(email: email, password: password)
                appState.authState = .signedIn(session)
                await appState.syncWithCloud(fullSync: false)
            case .signUp:
                let res = try await appState.authService.signUp(email: email, password: password)
                if let session = res.session {
                    appState.authState = .signedIn(session)
                    await appState.syncWithCloud(fullSync: false)
                } else if res.isEmailConfirmationPending {
                    authMessage = isFr
                        ? "Vérifie ta boîte mail pour confirmer ton compte."
                        : "Check your inbox to confirm your new account."
                }
            case .magicLink:
                try await appState.authService.signInWithMagicLink(email: email)
                authMessage = isFr
                    ? "Lien de connexion envoyé par e-mail."
                    : "Magic login link sent to your email."
            case .resetPassword:
                try await appState.authService.resetPassword(email: email)
                authMessage = isFr
                    ? "E-mail de réinitialisation envoyé."
                    : "Password reset email sent."
            }
        } catch {
            authMessage = error.localizedDescription
        }
    }

    private func signInWithApple() async {
        isWorking = true
        authMessage = nil
        defer { isWorking = false }

        do {
            let session = try await appState.authService.signInWithAppleInteractive()
            appState.authState = .signedIn(session)
            await appState.syncWithCloud(fullSync: false)
        } catch {
            authMessage = error.localizedDescription
        }
    }

    private func hydrationCadenceLabel(_ option: HydrationReminderCadence) -> String {
        switch option {
        case .auto: return "Auto"
        case .min15: return "15m"
        case .min20: return "20m"
        case .min25: return "25m"
        case .min30: return "30m"
        case .off: return isFr ? "Désactivé" : "Off"
        }
    }
}

/// Reusable Garmin / Wahoo connection rows shared between Settings and Garage -> Apps.
/// Automatically hides unapproved providers (e.g. Hammerhead) via `HeadUnitSyncService.enabledProviders`.
struct HeadUnitConnectionsListView: View {
    @Environment(CadenceAppState.self) private var appState
    @Environment(\.openURL) private var openURL

    @State private var busyProvider: HeadUnitProvider?
    @State private var inlineError: String?

    private var isFr: Bool { appState.lang == .fr }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(HeadUnitSyncService.enabledProviders) { provider in
                providerRow(provider)
            }

            if let errorMessage = activeErrorMessage {
                Text(errorMessage)
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceColors.beaconRed)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .task {
            await appState.refreshHeadUnitStatuses()
        }
    }

    private var activeErrorMessage: String? {
        if let inlineError, !inlineError.isEmpty {
            return inlineError
        }
        guard let lastErr = appState.headUnitStatuses.lastError, !lastErr.isEmpty else {
            return nil
        }
        if let errProvider = appState.headUnitStatuses.lastErrorProvider,
           !HeadUnitSyncService.enabledProviders.contains(errProvider) {
            return nil
        }
        let providerLabel = appState.headUnitStatuses.lastErrorProvider?.displayName ?? (isFr ? "Compteur" : "Bike computer")
        return isFr
            ? "Connexion \(providerLabel) interrompue (\(lastErr))."
            : "\(providerLabel) connection interrupted (\(lastErr))."
    }

    @ViewBuilder
    private func providerRow(_ provider: HeadUnitProvider) -> some View {
        let isConnected = appState.headUnitStatuses[provider]
        let isBusy = busyProvider == provider
        let subtitle: String = {
            switch provider {
            case .garmin:
                return isConnected
                    ? (isFr ? "Synchronise vers Garmin Connect & Edge" : "Syncs to Garmin Connect & Edge")
                    : (isFr ? "Envoi sans fil avec alertes Up Ahead" : "Wireless push with Up Ahead cues")
            case .wahoo:
                return isConnected
                    ? (isFr ? "Synchronise vers Wahoo Cloud & ELEMNT" : "Syncs to Wahoo Cloud & ELEMNT")
                    : (isFr ? "Envoi .FIT sans fil vers ELEMNT" : "Wireless .FIT push to ELEMNT")
            case .hammerhead:
                return isConnected
                    ? (isFr ? "Synchronise vers Hammerhead Karoo" : "Syncs to Hammerhead Karoo")
                    : (isFr ? "Envoi sans fil vers Karoo" : "Wireless push to Karoo")
            }
        }()

        ConcentricPod(padding: 12) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 7) {
                        BeaconDot(tone: isConnected ? .green : .muted, size: 7)
                        Text(provider.displayName)
                            .font(CadenceFonts.font(size: 14.5, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                            .foregroundStyle(CadenceColors.ink)
                        if isConnected {
                            Text(isFr ? "Connecté" : "Connected")
                                .font(CadenceFonts.font(size: 10.5, weight: .bold, voice: .rounded, relativeTo: .caption2))
                                .foregroundStyle(CadenceColors.beaconGreen)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(CadenceColors.beaconGreen.opacity(0.14))
                                .clipShape(Capsule())
                        }
                    }
                    Text(subtitle)
                        .font(CadenceFonts.font(size: 12, weight: .regular, voice: .sharp, relativeTo: .caption))
                        .foregroundStyle(CadenceColors.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 8)

                if isConnected {
                    Button {
                        Task { await disconnect(provider) }
                    } label: {
                        HStack(spacing: 5) {
                            if isBusy {
                                ProgressView()
                                    .controlSize(.mini)
                            }
                            Text(isFr ? "Déconnecter" : "Disconnect")
                                .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                                .foregroundStyle(CadenceColors.beaconRed)
                        }
                        .padding(.horizontal, 12)
                        .frame(height: 34)
                        .background(CadenceColors.card)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                    .disabled(busyProvider != nil)
                } else {
                    Button {
                        Task { await connect(provider) }
                    } label: {
                        HStack(spacing: 5) {
                            if isBusy {
                                ProgressView()
                                    .controlSize(.mini)
                                    .tint(CadenceColors.hex("#111111"))
                            }
                            Text(isBusy ? (isFr ? "Ouverture..." : "Opening...") : (isFr ? "Connecter" : "Connect"))
                                .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption))
                                .foregroundStyle(CadenceColors.hex("#111111"))
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 34)
                        .background(CadenceColors.volt)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                    .disabled(busyProvider != nil)
                }
            }
        }
    }

    private func connect(_ provider: HeadUnitProvider) async {
        busyProvider = provider
        inlineError = nil
        CadenceHaptics.impact(.light)
        defer { busyProvider = nil }

        do {
            let url = try await appState.requestHeadUnitAuthorizeURL(for: provider)
            openURL(url)
        } catch {
            inlineError = isFr
                ? "Impossible d'ouvrir la connexion \(provider.displayName)."
                : "Could not start \(provider.displayName) connection."
        }
    }

    private func disconnect(_ provider: HeadUnitProvider) async {
        busyProvider = provider
        inlineError = nil
        CadenceHaptics.selection()
        defer { busyProvider = nil }

        await appState.disconnectHeadUnit(provider)
    }
}
