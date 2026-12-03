import SwiftUI
import CadenceCore
import CadenceDesignSystem

/// Color-tinted rule card rendered for each active archetype chip, matching `PresetRuleCard.tsx`.
public struct PresetRuleCardView: View {
    public let def: ArchetypeChipDef
    @Bindable var vm: ConfiguratorViewModel

    private var isFr: Bool { vm.lang == .fr }

    public init(def: ArchetypeChipDef, vm: ConfiguratorViewModel) {
        self.def = def
        self.vm = vm
    }

    public var body: some View {
        let theme = LayeredTokenTheme(def.colorTheme)
        let tokens = CadenceChipTokens.tokens(for: theme)

        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(isFr ? def.ruleTitleFr : def.ruleTitleEn)
                    .font(CadenceFonts.font(size: 13.5, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                    .foregroundStyle(tokens.primary)
                Spacer()
                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    vm.toggleChip(def.id)
                } label: {
                    CadenceKeylineIcon(.x, size: 13)
                        .foregroundStyle(tokens.primary.opacity(0.75))
                }
            }

            Text(isFr ? def.ruleDescriptionFr : def.ruleDescriptionEn)
                .font(CadenceFonts.font(size: 11.5, weight: .regular, voice: .sharp, relativeTo: .caption))
                .foregroundStyle(CadenceColors.inkSecondary)

            ForEach(def.settingsFields) { field in
                fieldControl(field: field, primaryColor: tokens.primary)
            }
        }
        .padding(14)
        .background(tokens.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(tokens.selectedRing.opacity(0.45), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func fieldControl(field: ChipPresetSetting, primaryColor: Color) -> some View {
        let label = isFr ? field.labelFr : field.labelEn
        let currentVal = vm.draft.ruleSettings?.ruleValue(forKey: field.id) ?? field.defaultValue

        switch field.type {
        case .number:
            let numVal = currentVal.numberValue ?? field.defaultValue.numberValue ?? 0
            let cfg = stepConfig(unit: field.unit ?? "", defVal: field.defaultValue.numberValue ?? 0, currentVal: numVal)
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(label)
                        .font(CadenceFonts.font(size: 11, weight: .medium, voice: .rounded, relativeTo: .caption2))
                        .foregroundStyle(CadenceColors.inkSecondary)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(cfg.decimals == 0 ? "\(Int(numVal.rounded()))" : String(format: "%.\(cfg.decimals)f", numVal))
                            .font(CadenceFonts.font(size: 24, weight: .bold, voice: .rounded, relativeTo: .title2))
                            .foregroundStyle(primaryColor)
                        if let unit = field.unit {
                            Text(unit)
                                .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                                .foregroundStyle(CadenceColors.inkMuted)
                        }
                    }
                }
                Spacer()
                HStack(spacing: 6) {
                    Button {
                        Task { @MainActor in CadenceHaptics.selection() }
                        let next = max(cfg.min, min(cfg.max, numVal - cfg.step))
                        vm.updateRuleSetting(key: field.id, value: .number(next))
                    } label: {
                        Image(systemName: "minus")
                            .font(.system(size: 12, weight: .bold))
                            .frame(width: 32, height: 32)
                            .background(CadenceColors.card.opacity(0.85))
                            .clipShape(Circle())
                    }
                    Button {
                        Task { @MainActor in CadenceHaptics.selection() }
                        let next = max(cfg.min, min(cfg.max, numVal + cfg.step))
                        vm.updateRuleSetting(key: field.id, value: .number(next))
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 12, weight: .bold))
                            .frame(width: 32, height: 32)
                            .background(CadenceColors.card.opacity(0.85))
                            .clipShape(Circle())
                    }
                }
            }

        case .time:
            let timeStr = currentVal.stringValue ?? field.defaultValue.stringValue ?? "18:00"
            HStack {
                Text(label)
                    .font(CadenceFonts.font(size: 12, weight: .medium, voice: .rounded, relativeTo: .caption))
                    .foregroundStyle(CadenceColors.inkSecondary)
                Spacer()
                DatePicker(
                    "",
                    selection: Binding(
                        get: {
                            let parts = timeStr.split(separator: ":").compactMap { Int($0) }
                            var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
                            comps.hour = parts.count >= 1 ? parts[0] : 18
                            comps.minute = parts.count >= 2 ? parts[1] : 0
                            return Calendar.current.date(from: comps) ?? Date()
                        },
                        set: { date in
                            let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
                            let hhmm = String(format: "%02d:%02d", comps.hour ?? 18, comps.minute ?? 0)
                            vm.updateRuleSetting(key: field.id, value: .string(hhmm))
                        }
                    ),
                    displayedComponents: .hourAndMinute
                )
                .labelsHidden()
            }

        case .text:
            let strVal = currentVal.stringValue ?? ""
            VStack(alignment: .leading, spacing: 4) {
                Text(label)
                    .font(CadenceFonts.font(size: 11, weight: .medium, voice: .rounded, relativeTo: .caption2))
                    .foregroundStyle(CadenceColors.inkSecondary)
                TextField(
                    label,
                    text: Binding(
                        get: { strVal },
                        set: { vm.updateRuleSetting(key: field.id, value: .string($0)) }
                    )
                )
                .cadenceFont(.body, voice: .sharp, tabular: false)
                .padding(9)
                .background(CadenceColors.card.opacity(0.85))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

        case .boolean:
            let boolVal = currentVal.boolValue ?? field.defaultValue.boolValue ?? false
            Toggle(isOn: Binding(
                get: { boolVal },
                set: { vm.updateRuleSetting(key: field.id, value: .bool($0)) }
            )) {
                Text(label)
                    .font(CadenceFonts.font(size: 12, weight: .medium, voice: .sharp, relativeTo: .caption))
                    .foregroundStyle(CadenceColors.ink)
            }
            .tint(primaryColor)

        case .select:
            let selectedVal = currentVal.stringValue ?? field.defaultValue.stringValue ?? ""
            VStack(alignment: .leading, spacing: 6) {
                Text(label)
                    .font(CadenceFonts.font(size: 11, weight: .medium, voice: .rounded, relativeTo: .caption2))
                    .foregroundStyle(CadenceColors.inkSecondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(field.options ?? [], id: \.value) { opt in
                            CadenceChip(
                                isFr ? opt.labelFr : opt.labelEn,
                                theme: LayeredTokenTheme(def.colorTheme),
                                isSelected: selectedVal == opt.value
                            ) {
                                vm.updateRuleSetting(key: field.id, value: .string(opt.value))
                            }
                        }
                    }
                }
            }
        }
    }

    private func stepConfig(unit: String, defVal: Double, currentVal: Double) -> (step: Double, min: Double, max: Double, decimals: Int) {
        switch unit {
        case "bar": return (0.1, 0.5, 8.5, 1)
        case "kg": return (defVal < 1.5 ? 0.1 : 0.5, 0, 35, 1)
        case "W": return (5, 60, 900, 0)
        case "m/h": return (25, 150, 2200, 0)
        case "%": return (5, 0, 100, 0)
        case "g/h": return (5, 0, 160, 0)
        case "km": return (5, 5, 300, 0)
        case "km/h": return (1, 5, 65, 1)
        case "min":
            let fiveStep = defVal >= 15 && Int(defVal) % 5 == 0 && Int(currentVal) % 5 == 0
            return (fiveStep ? 5 : 1, 0, 300, 0)
        default:
            let isInt = defVal.rounded() == defVal
            return (isInt ? 1 : 0.5, 0, 999, isInt ? 0 : 1)
        }
    }
}
