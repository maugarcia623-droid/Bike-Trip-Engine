import SwiftUI
import CadenceCore
import CadenceDesignSystem

public struct OnboardingFlowView: View {
    @Environment(CadenceAppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var step: Int = 0
    @State private var riderName: String = ""
    @State private var riderWeightKg: Double = 72
    @State private var bikeCategory: BikeCategory = .gravel
    @State private var bikeWeightKg: Double = 9.8
    @State private var tireWidthMm: Double = 38
    @State private var isTubeless: Bool = true
    @State private var riderLevel: RiderLevel = .regular
    @State private var ftpWatts: Double = 220
    @State private var nutritionPref: NutritionPreference = .realFood
    @State private var dietaryFilters: Set<DietaryFilter> = []

    public init() {}

    private var isFr: Bool { appState.lang == .fr }

    private var pressurePreview: TyrePressureResult {
        TyrePressureEngine.calculate(TyrePressureInput(
            systemMassKg: riderWeightKg + bikeWeightKg + 2.0,
            tireWidthMm: tireWidthMm,
            isTubeless: isTubeless,
            pavedPct: bikeCategory == .road ? 95 : 55,
            gravelPct: bikeCategory == .road ? 5 : 40,
            singletrackPct: bikeCategory == .mtb ? 40 : 5,
            bikeCategory: bikeCategory
        ))
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                stepProgressHeader

                TabView(selection: $step) {
                    step1Welcome.tag(0)
                    step2Profile.tag(1)
                    step3Bike.tag(2)
                    step4Tires.tag(3)
                    step5Pace.tag(4)
                    step6Food.tag(5)
                    step7Ready.tag(6)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .cadenceAnimation(CadenceMotion.snappySpring, value: step)

                navigationFooter
            }
            .padding(16)
            .background(CadenceColors.canvas)
            .navigationTitle(isFr ? "Configuration" : "Setup")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(isFr ? "Passer" : "Skip") { dismiss() }
                }
            }
            .onAppear {
                let bike = BikeSpecsCatalog.getActiveBike(appState.riderSpecs)
                riderName = appState.userProfile.name ?? ""
                riderWeightKg = appState.riderSpecs.riderWeightKg
                bikeCategory = bike.bikeCategory ?? .gravel
                bikeWeightKg = bike.weightKg
                tireWidthMm = bike.tireWidthMm ?? 38
                isTubeless = bike.isTubeless
                riderLevel = appState.riderSpecs.riderLevel
                ftpWatts = appState.riderSpecs.ftpWatts
                nutritionPref = appState.riderSpecs.nutritionPreference
                dietaryFilters = Set(appState.riderSpecs.dietaryFilters ?? [])
            }
        }
    }

    private var stepProgressHeader: some View {
        HStack(spacing: 6) {
            ForEach(0..<7, id: \.self) { idx in
                Capsule()
                    .fill(idx <= step ? CadenceColors.volt : CadenceColors.chip)
                    .frame(height: 6)
            }
        }
        .cadenceAnimation(CadenceMotion.snappySpring, value: step)
    }

    private var step1Welcome: some View {
        CadenceCard(
            title: isFr ? "Bienvenue sur Cadence" : "Welcome to Cadence",
            subtitle: isFr ? "Choisis ta langue pour commencer." : "Pick your language to get started.",
            headerIcon: { Image(systemName: "hand.wave.fill") }
        ) {
            VStack(spacing: 12) {
                CadenceInsightText(
                    headline: isFr
                        ? "Ton compagnon vélo hors ligne, clair et sans blabla."
                        : "Your plain-spoken, offline-ready cycling companion.",
                    detail: isFr
                        ? "Météo du vent, ravitaillements, pression des pneus et nutrition calculés pour toi."
                        : "Headwind impact, water & bakery stops, tyre pressure, and real-food fuel tailored to you."
                )

                HStack(spacing: 10) {
                    CadenceChip("English", theme: .yellowVest, isSelected: appState.lang == .en) {
                        appState.lang = .en
                    }
                    CadenceChip("Français (tu)", theme: .yellowVest, isSelected: appState.lang == .fr) {
                        appState.lang = .fr
                    }
                }
            }
        }
    }

    private var step2Profile: some View {
        CadenceCard(
            title: isFr ? "Ton profil" : "Your profile",
            subtitle: isFr ? "Utilisé pour calculer ta puissance et ton hydratation." : "Used to personalize power, hydration, and tyre pressure.",
            headerIcon: { Image(systemName: "person.fill") }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                ConcentricPod(padding: 12) {
                    TextField(isFr ? "Prénom" : "First name", text: $riderName)
                        .cadenceFont(.body, voice: .sharp, tabular: false)
                }
                HStack {
                    Text(isFr ? "Poids" : "Weight")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceColors.inkMuted)
                    Spacer()
                    Text("\(Int(riderWeightKg.rounded())) kg")
                        .cadenceFont(.sectionHeading)
                }
                PelotonSlider(value: $riderWeightKg, in: 45...120, step: 1, label: "Rider weight")
            }
        }
    }

    private var step3Bike: some View {
        CadenceCard(
            title: isFr ? "Ton vélo" : "Your bike",
            subtitle: isFr ? "Choisis le type de vélo que tu utilises le plus." : "Choose the bike you ride most often.",
            headerIcon: { Image(systemName: "bicycle") }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 8)], spacing: 8) {
                    ForEach(BikeCategory.allCases, id: \.self) { cat in
                        CadenceChip(cat.rawValue.capitalized, theme: .sky, isSelected: bikeCategory == cat) {
                            bikeCategory = cat
                        }
                    }
                }
                HStack {
                    Text(isFr ? "Poids du vélo" : "Bike weight")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceColors.inkMuted)
                    Spacer()
                    Text(String(format: "%.1f kg", bikeWeightKg))
                        .cadenceFont(.sectionHeading)
                }
                PelotonSlider(value: $bikeWeightKg, in: 6.5...18.0, step: 0.2, label: "Bike weight")
            }
        }
    }

    private var step4Tires: some View {
        CadenceCard(
            title: isFr ? "Pneus & pression" : "Tires & pressure",
            subtitle: isFr ? "Ajuste la largeur pour obtenir ta pression idéale." : "Tune tire width for instant front and rear pressure.",
            headerIcon: { Image(systemName: "circle.circle.fill") }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(isFr ? "Largeur" : "Tire width")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceColors.inkMuted)
                    Spacer()
                    Text("\(Int(tireWidthMm.rounded())) mm")
                        .cadenceFont(.sectionHeading)
                }
                PelotonSlider(value: $tireWidthMm, in: 25...55, step: 1, label: "Tire width")

                HStack(spacing: 8) {
                    CadenceChip("Tubeless", theme: .emerald, isSelected: isTubeless) { isTubeless = true }
                    CadenceChip(isFr ? "Chambres" : "Tubes", theme: .amber, isSelected: !isTubeless) { isTubeless = false }
                }

                HStack(spacing: 10) {
                    MetricPillView(
                        label: isFr ? "Avant" : "Front",
                        value: String(format: "%.1f", pressurePreview.frontBar),
                        unit: "bar",
                        subValue: "\(pressurePreview.frontPsi) PSI",
                        variant: .volt
                    )
                    MetricPillView(
                        label: isFr ? "Arrière" : "Rear",
                        value: String(format: "%.1f", pressurePreview.rearBar),
                        unit: "bar",
                        subValue: "\(pressurePreview.rearPsi) PSI",
                        variant: .zinc
                    )
                }
            }
        }
    }

    private var step5Pace: some View {
        CadenceCard(
            title: isFr ? "Niveau & effort" : "Riding style",
            subtitle: isFr ? "Adapte les conseils d'allure et les glucides." : "Tailors pacing advice and fuel targets.",
            headerIcon: { Image(systemName: "bolt.fill") }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    ForEach(RiderLevel.allCases, id: \.self) { level in
                        CadenceChip(level.rawValue.capitalized, theme: .purple, isSelected: riderLevel == level) {
                            riderLevel = level
                        }
                    }
                }
                HStack {
                    Text("FTP")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceColors.inkMuted)
                    Spacer()
                    Text("\(Int(ftpWatts.rounded())) W")
                        .cadenceFont(.sectionHeading)
                }
                PelotonSlider(value: $ftpWatts, in: 120...420, step: 5, label: "FTP watts")
            }
        }
    }

    private var step6Food: some View {
        CadenceCard(
            title: isFr ? "Nutrition & filtres" : "Food & dietary guardrails",
            subtitle: isFr ? "Cadence planifie des vrais aliments selon tes choix." : "Cadence plans real-food stops around your preferences.",
            headerIcon: { Image(systemName: "fork.knife") }
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    ForEach(NutritionPreference.allCases, id: \.self) { pref in
                        CadenceChip(pref.rawValue.replacingOccurrences(of: "-", with: " ").capitalized, theme: .orange, isSelected: nutritionPref == pref) {
                            nutritionPref = pref
                        }
                    }
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 8)], spacing: 8) {
                    ForEach(DietaryFilter.allCases, id: \.self) { filter in
                        let selected = dietaryFilters.contains(filter)
                        CadenceChip(filter.rawValue.replacingOccurrences(of: "-", with: " ").capitalized, theme: .teal, isSelected: selected) {
                            if selected { dietaryFilters.remove(filter) } else { dietaryFilters.insert(filter) }
                        }
                    }
                }
            }
        }
    }

    private var step7Ready: some View {
        CadenceCard(
            title: isFr ? "Tout est prêt" : "Ready to roll",
            subtitle: isFr ? "Ton vélo et tes préférences sont enregistrés sur ton iPhone." : "Your bike and preferences are saved locally on your iPhone.",
            headerIcon: { Image(systemName: "checkmark.seal.fill") }
        ) {
            VStack(spacing: 12) {
                MetricPillView(
                    label: isFr ? "Pression conseillée" : "Suggested pressure",
                    value: String(format: "%.1f / %.1f", pressurePreview.frontBar, pressurePreview.rearBar),
                    unit: "bar",
                    variant: .volt
                )
                YellowVestButton(
                    isFr ? "C'est parti !" : "Let's ride",
                    systemImage: "bicycle",
                    fullWidth: true
                ) {
                    saveAndFinish()
                }
            }
        }
    }

    private var navigationFooter: some View {
        HStack(spacing: 12) {
            if step > 0 {
                Button(isFr ? "Retour" : "Back") {
                    step -= 1
                }
                .cadenceFont(.sectionHeading)
                .frame(minHeight: CadenceGeometry.minTouchTarget)
                .padding(.horizontal, 16)
                .background(CadenceColors.chip)
                .clipShape(Capsule())
            }
            Spacer()
            if step < 6 {
                YellowVestButton(isFr ? "Suivant" : "Next", systemImage: "arrow.right") {
                    step += 1
                }
            }
        }
    }

    private func saveAndFinish() {
        var specs = appState.riderSpecs
        specs.riderWeightKg = riderWeightKg
        specs.riderLevel = riderLevel
        specs.ftpWatts = ftpWatts
        specs.nutritionPreference = nutritionPref
        specs.dietaryFilters = Array(dietaryFilters)

        if let idx = specs.bikes.firstIndex(where: { $0.id == specs.activeBikeId }) {
            specs.bikes[idx].bikeCategory = bikeCategory
            specs.bikes[idx].weightKg = bikeWeightKg
            specs.bikes[idx].tireWidthMm = tireWidthMm
            specs.bikes[idx].isTubeless = isTubeless
        }

        var profile = appState.userProfile
        profile.name = riderName.isEmpty ? nil : riderName
        profile.weightKg = riderWeightKg
        profile.bikeType = bikeCategory.rawValue
        profile.bikeWeightKg = bikeWeightKg
        profile.isTubeless = isTubeless
        profile.completedAt = ISO8601DateFormatter().string(from: Date())

        Task {
            await appState.saveRiderSpecs(specs, profile: profile)
            appState.hasCompletedOnboarding = true
            dismiss()
        }
    }
}
