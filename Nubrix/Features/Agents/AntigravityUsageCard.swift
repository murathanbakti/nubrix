import SwiftUI

struct AntigravityUsageCardContent: View {
    @Environment(\.nubrixPalette) private var palette
    let summary: ClaudeUsageSummary?
    let statusNote: String?
    let now: Date
    var width: CGFloat = 140
    let onOpen: () -> Void
    @Environment(\.locale) private var locale

    static let tint = Color(red: 0.42, green: 0.62, blue: 1.0)
    private static let sectionSpacing: CGFloat = 5
    private static let weeklyMatchTolerance: TimeInterval = 120

    var body: some View {
        Button(action: onOpen) {
            contentBody
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .frame(width: width, alignment: .topLeading)
                .frame(maxHeight: .infinity, alignment: .top)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.foreground.opacity(0.06)))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(palette.foreground.opacity(0.08), lineWidth: 1))
                .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .help(helpText)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(helpText)
    }

    private var helpText: String {
        if let summary {
            return AntigravityUsageText.tooltip(summary, now: now, locale: locale)
        }
        return statusNote ?? "Gemini Antigravity"
    }

    @ViewBuilder
    private var contentBody: some View {
        if let summary {
            let hasFive = summary.fiveHour.source == .official
            let hasSeven = summary.sevenDay.source == .official
            ViewThatFits(in: .vertical) {
                stack {
                    header(fetchedAt: summary.planFetchedAt, stale: summary.isPlanStale(now: now))
                    if hasFive { officialRow(title: ClaudeUsageText.session(locale), row: summary.fiveHour) }
                    if hasSeven { officialRow(title: ClaudeUsageText.week(locale), row: summary.sevenDay) }
                    scopedRow(summary, compact: false)
                }
                stack {
                    header(fetchedAt: summary.planFetchedAt, stale: summary.isPlanStale(now: now))
                    if hasFive { officialRow(title: ClaudeUsageText.session(locale), row: summary.fiveHour) }
                    if hasSeven { officialRow(title: ClaudeUsageText.week(locale), row: summary.sevenDay) }
                    scopedRow(summary, compact: true)
                }
                stack {
                    if hasFive { officialRow(title: ClaudeUsageText.session(locale), row: summary.fiveHour) }
                    if hasSeven { officialRow(title: ClaudeUsageText.week(locale), row: summary.sevenDay) }
                    scopedRow(summary, compact: false)
                }
                stack {
                    header(fetchedAt: summary.planFetchedAt, stale: summary.isPlanStale(now: now))
                    if hasFive { officialRow(title: ClaudeUsageText.session(locale), row: summary.fiveHour) }
                    if hasSeven { officialRow(title: ClaudeUsageText.week(locale), row: summary.sevenDay) }
                }
                stack {
                    if hasFive { officialRow(title: ClaudeUsageText.session(locale), row: summary.fiveHour) }
                    if hasSeven { officialRow(title: ClaudeUsageText.week(locale), row: summary.sevenDay) }
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                header(fetchedAt: nil, stale: false)
                if let statusNote {
                    Text(statusNote)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(palette.foreground.opacity(0.68))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Text(ClaudeUsageText.isTurkish(locale) ? "Ayarları aç →" : "Open Settings →")
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(Self.tint)
            }
        }
    }

    private func stack<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Self.sectionSpacing) {
            content()
        }
    }

    private func header(fetchedAt: Date?, stale: Bool) -> some View {
        HStack(spacing: 5) {
            Image(systemName: "sparkles")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Self.tint)
            Text("Gemini")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.foreground)
                .lineLimit(1)
            Spacer(minLength: 0)
            if let fetchedAt, now.timeIntervalSince(fetchedAt) > ClaudeUsageCardContent.timestampAfter {
                HStack(spacing: 3) {
                    Image(systemName: "clock")
                        .font(.system(size: 8.5, weight: .medium))
                    Text(ClaudeUsageText.clock24(fetchedAt))
                        .font(.system(size: 9.5).monospacedDigit())
                        .lineLimit(1)
                        .fixedSize()
                }
                .foregroundStyle(stale ? Color.orange.opacity(0.8) : palette.foreground.opacity(0.55))
            }
        }
        .frame(height: 14)
    }

    private func officialRow(title: String, row: ClaudeUsageRow) -> some View {
        meterRow(
            title: title,
            percent: row.percent ?? 0,
            caption: ClaudeUsageText.resetCaption(row.resetsAt, didReset: row.didReset, now: now, locale: locale)
        )
    }

    @ViewBuilder
    private func scopedRow(_ summary: ClaudeUsageSummary, compact: Bool) -> some View {
        if let scoped = summary.primaryScoped {
            if compact {
                HStack(spacing: 5) {
                    Text(scoped.name)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(palette.foreground.opacity(0.62))
                        .lineLimit(1)
                        .fixedSize()
                    ClaudeUsageBar(fraction: min(1, scoped.percent / 100), tint: ClaudeUsageCardContent.tint(scoped.percent))
                    Text(ClaudeUsageText.percent(scoped.percent, locale: locale))
                        .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(palette.foreground)
                        .lineLimit(1)
                        .fixedSize()
                }
                .frame(height: 13)
            } else {
                meterRow(title: scoped.name, percent: scoped.percent, caption: scopedCaption(scoped, summary: summary))
            }
        }
    }

    private func scopedCaption(_ scoped: ClaudeUsageScoped, summary: ClaudeUsageSummary) -> String? {
        let weekly = summary.sevenDay
        if scoped.didReset == weekly.didReset {
            if scoped.didReset { return nil }
            if let a = scoped.resetsAt, let b = weekly.resetsAt, abs(a.timeIntervalSince(b)) <= Self.weeklyMatchTolerance { return nil }
        }
        return ClaudeUsageText.resetCaption(scoped.resetsAt, didReset: scoped.didReset, now: now, locale: locale)
    }

    private func meterRow(title: String, percent: Double, caption: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(title)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(palette.foreground.opacity(0.62))
                    .lineLimit(1)
                Spacer(minLength: 2)
                Text(ClaudeUsageText.percent(percent, locale: locale))
                    .font(.system(size: 13, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(palette.foreground)
                    .lineLimit(1)
            }
            ClaudeUsageBar(fraction: min(1, percent / 100), tint: ClaudeUsageCardContent.tint(percent))
            if let caption {
                Text(caption)
                    .font(.system(size: 9.5))
                    .foregroundStyle(palette.foreground.opacity(0.55))
                    .lineLimit(1)
            }
        }
    }
}

struct AntigravityUsageCard: View {
    @ObservedObject var plan = AntigravityPlanUsageStore.shared
    let isActive: Bool
    var width: CGFloat = 140
    let onOpen: () -> Void

    var body: some View {
        if isActive {
            TimelineView(.periodic(from: .now, by: 60)) { context in
                content(now: context.date)
            }
        } else {
            content(now: Date())
        }
    }

    @ViewBuilder
    private func content(now: Date) -> some View {
        let summary = plan.summary(now: now)
        if summary != nil || plan.failure == .signedOut {
            AntigravityUsageCardContent(
                summary: summary,
                statusNote: plan.statusText,
                now: now,
                width: width,
                onOpen: onOpen
            )
        }
    }
}
