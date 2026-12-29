import Defaults
import SwiftUI

struct AntigravitySettings: View {
    @Default(.antigravityUsageEnabled) var enabled
    @ObservedObject var store = AntigravityPlanUsageStore.shared
    @Environment(\.locale) private var locale

    static let loginCommand = "agy login"

    static func statusText(enabled: Bool, isRefreshing: Bool, summary: ClaudeUsageSummary?,
                           failure: ClaudePlanFailure?, locale: Locale = .current) -> String {
        let tr = ClaudeUsageText.isTurkish(locale)
        if !enabled { return tr ? "Kapalı" : "Off" }
        if isRefreshing && summary == nil { return tr ? "Kontrol ediliyor…" : "Checking…" }
        if let summary {
            var parts: [String] = []
            if summary.fiveHour.source == .official, let percent = summary.fiveHour.percent {
                parts.append("\(ClaudeUsageText.session(locale)) \(ClaudeUsageText.percent(percent, locale: locale))")
            }
            if summary.sevenDay.source == .official, let percent = summary.sevenDay.percent {
                parts.append("\(ClaudeUsageText.week(locale)) \(ClaudeUsageText.percent(percent, locale: locale))")
            }
            if let scoped = summary.primaryScoped, scoped.percent > 0 {
                parts.append("\(scoped.name) \(ClaudeUsageText.percent(scoped.percent, locale: locale))")
            }
            if !parts.isEmpty {
                let prefix = tr ? "Bağlı" : "Connected"
                return prefix + " · " + parts.joined(separator: " · ")
            }
        }
        if let text = AntigravityUsageText.statusText(for: failure, locale: locale) {
            return text
        }
        return tr ? "Henüz veri yok" : "No data yet"
    }

    var body: some View {
        Form {
            Section {
                Defaults.Toggle(key: .antigravityUsageEnabled) {
                    Text("Enable Gemini Antigravity usage")
                }
                Defaults.Toggle(key: .homeShowAntigravityUsage) {
                    Text("Show Gemini usage on the Home tab")
                }
                .disabled(!enabled)
                HStack {
                    Text("Status")
                    Spacer()
                    Text(Self.statusText(enabled: enabled, isRefreshing: store.isRefreshing,
                                         summary: store.summary(now: Date()), failure: store.failure, locale: locale))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.trailing)
                    Button("Refresh") { store.refreshNow() }
                        .disabled(!enabled || store.isRefreshing)
                }
            } footer: {
                SettingsFooter("Runs agy usage --json in the background every 5 to 30 minutes. It costs no tokens and keeps only percentages and reset times.")
            }

            Section {
                CopyCommandRow(command: Self.loginCommand)
            } header: {
                Text("Sign in")
            } footer: {
                SettingsFooter("Run this once in a terminal to sign in with the Antigravity CLI (agy), then click Refresh above.")
            }
        }
        .settingsPage(.antigravity)
        .onChange(of: enabled) { _, _ in store.settingChanged() }
    }
}
