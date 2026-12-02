import SwiftUI
import CadenceCore
import CadenceDesignSystem

/// 7-day local riding weather sheet opened from Home's `• Weather conditions` pill.
public struct WeatherForecastSheet: View {
    @Environment(CadenceAppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @State private var isRefreshing = false

    public init() {}

    private var isFr: Bool { appState.lang == .fr }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let forecast = appState.weeklyForecast, !forecast.days.isEmpty {
                        // Plain-English Riding Summary Card
                        ConcentricCard(padding: 16) {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 8) {
                                    CadenceIconBadge(theme: .amber, systemImage: "sun.max.fill", size: .sm)
                                    Text(isFr ? "Aperçu vélo de la semaine" : "This week for riding")
                                        .cadenceFont(.sectionHeading)
                                        .foregroundStyle(CadenceColors.ink)
                                    Spacer()
                                    CadenceBadge(isFr ? "7 jours" : "7 days", theme: .teal, size: .sm)
                                }
                                Text(WeeklyWeatherSummaryEngine.summarize(forecast: forecast, lang: appState.lang))
                                    .cadenceFont(.body, voice: .sharp, tabular: false)
                                    .foregroundStyle(CadenceColors.inkSecondary)
                            }
                        }

                        // Daily Breakdown List
                        ConcentricCard(padding: 14) {
                            VStack(spacing: 8) {
                                ForEach(Array(forecast.days.prefix(7).enumerated()), id: \.element.date) { index, day in
                                    dayRow(day: day, index: index)
                                }
                            }
                        }
                    } else {
                        ConcentricCard(padding: 20) {
                            VStack(spacing: 12) {
                                CadenceIconBadge(theme: .sky, systemImage: "cloud.sun.fill", size: .xl)
                                Text(isFr ? "Prévisions locales indisponibles hors ligne" : "Local forecast unavailable offline")
                                    .cadenceFont(.sectionHeading)
                                    .foregroundStyle(CadenceColors.ink)
                                Button {
                                    Task {
                                        isRefreshing = true
                                        await appState.refreshHomeForecast()
                                        isRefreshing = false
                                    }
                                } label: {
                                    Text(isFr ? "Réessayer" : "Try again")
                                        .cadenceFont(.chip)
                                        .foregroundStyle(CadenceColors.ink)
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 10)
                                        .background(CadenceColors.pod)
                                        .clipShape(Capsule())
                                }
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
                .padding(16)
            }
            .background(CadenceColors.canvas)
            .navigationTitle(isFr ? "Conditions météo" : "Weather conditions")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: {
                        Text(isFr ? "Fermer" : "Close")
                            .foregroundStyle(CadenceColors.ink)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task {
                            isRefreshing = true
                            await appState.refreshHomeForecast()
                            isRefreshing = false
                        }
                    } label: {
                        if isRefreshing {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .foregroundStyle(CadenceColors.ink)
                        }
                    }
                }
            }
        }
    }

    private func dayRow(day: DailyForecastDay, index: Int) -> some View {
        let isWet = day.precipitationProbMax >= 55 || day.precipitationSumMm >= 1.5
        let isWindy = day.windSpeedMaxKmH >= 32
        return HStack(spacing: 12) {
            CadenceIconBadge(
                theme: isWet ? .sky : (isWindy ? .teal : .amber),
                systemImage: weatherIcon(for: day.weatherCode, isWet: isWet),
                size: .md
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(dayLabel(day.date, index: index))
                    .font(CadenceFonts.font(size: 14, weight: .semibold, voice: .rounded, relativeTo: .subheadline))
                    .foregroundStyle(CadenceColors.ink)
                Text(
                    "\(Int(day.windSpeedMaxKmH.rounded())) km/h \(isFr ? "vent" : "wind") · \(Int(day.precipitationProbMax.rounded()))% \(isFr ? "pluie" : "rain")"
                )
                .font(CadenceFonts.font(size: 11.5, weight: .regular, voice: .sharp, relativeTo: .caption2))
                .foregroundStyle(CadenceColors.inkSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 6) {
                Text("\(Int(day.tempMinC.rounded()))°")
                    .font(CadenceFonts.font(size: 13, weight: .medium, voice: .rounded, relativeTo: .caption))
                    .monospacedDigit()
                    .foregroundStyle(CadenceColors.inkMuted)
                Text("\(Int(day.tempMaxC.rounded()))°")
                    .font(CadenceFonts.font(size: 15, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                    .monospacedDigit()
                    .foregroundStyle(CadenceColors.ink)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(CadenceColors.pod)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func dayLabel(_ ymd: String, index: Int) -> String {
        if index == 0 { return isFr ? "Aujourd'hui" : "Today" }
        if index == 1 { return isFr ? "Demain" : "Tomorrow" }
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        fmt.locale = Locale(identifier: "en_US_POSIX")
        guard let d = fmt.date(from: ymd) else { return ymd }
        let out = DateFormatter()
        out.locale = Locale(identifier: isFr ? "fr_FR" : "en_US")
        out.setLocalizedDateFormatFromTemplate("EEEE d MMM")
        return out.string(from: d).capitalized
    }

    private func weatherIcon(for code: Int, isWet: Bool) -> String {
        if code >= 95 { return "cloud.bolt.rain.fill" }
        if isWet || (code >= 51 && code <= 82) { return "cloud.rain.fill" }
        if code >= 71 && code <= 77 { return "snowflake" }
        if code == 0 || code == 1 { return "sun.max.fill" }
        return "cloud.sun.fill"
    }
}
