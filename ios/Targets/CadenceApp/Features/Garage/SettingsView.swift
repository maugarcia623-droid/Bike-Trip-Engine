import SwiftUI
import CadenceCore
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
}
