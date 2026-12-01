import SwiftUI
import CadenceCore
import CadenceDesignSystem

public struct SettingsView: View {
    @Environment(CadenceAppState.self) private var appState

    @State private var email: String = ""
    @State private var password: String = ""
    @State private var authMessage: String?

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
                        CadenceChip("English", theme: .yellowVest, isSelected: appState.lang == .en) {
                            appState.lang = .en
                        }
                        CadenceChip("Français (tu)", theme: .yellowVest, isSelected: appState.lang == .fr) {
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
                            Button(isFr ? "Se déconnecter" : "Sign out") {
                                Task {
                                    await appState.authService.signOut()
                                    appState.authState = .signedOut
                                    appState.syncStatus = .local
                                }
                            }
                            .cadenceFont(.chip)
                            .foregroundStyle(CadenceColors.beaconRed)
                        } else {
                            ConcentricPod(padding: 12) {
                                TextField("Email", text: $email)
                                    .textInputAutocapitalization(.never)
                                    .keyboardType(.emailAddress)
                                    .cadenceFont(.body, voice: .sharp, tabular: false)
                            }
                            ConcentricPod(padding: 12) {
                                SecureField(isFr ? "Mot de passe" : "Password", text: $password)
                                    .cadenceFont(.body, voice: .sharp, tabular: false)
                            }
                            if let authMessage {
                                Text(authMessage)
                                    .cadenceFont(.caption)
                                    .foregroundStyle(CadenceColors.inkSecondary)
                            }
                            YellowVestButton(
                                isFr ? "Se connecter" : "Sign in",
                                systemImage: "person.badge.key.fill",
                                isDisabled: email.isEmpty || password.isEmpty,
                                fullWidth: true
                            ) {
                                Task {
                                    do {
                                        let session = try await appState.authService.signIn(email: email, password: password)
                                        appState.authState = .signedIn(session)
                                        appState.syncStatus = .synced
                                        authMessage = nil
                                    } catch {
                                        authMessage = error.localizedDescription
                                    }
                                }
                            }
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
}
