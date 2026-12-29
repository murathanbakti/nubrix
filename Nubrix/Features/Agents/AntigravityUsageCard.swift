import SwiftUI

struct AntigravityUsageCardContent: View {
    @Environment(\.nubrixPalette) private var palette
    let summary: ClaudeUsageSummary?
    let statusNote: String?
    let now: Date
    var width: CGFloat = 140
    var compact = false
    let onOpen: () -> Void
    @Environment(\.locale) private var locale

    static let tint = Color(red: 0.42, green: 0.62, blue: 1.0)
    private static let sectionSpacing: CGFloat = 5

    var body: some View {
        let radius: CGFloat = compact ? 10 : 12
        Button(action: onOpen) {
            Group {
                if compact {
                    compactBody
                } else {
                    contentBody
                }
            }
            .padding(.horizontal, compact ? 8 : 10)
            .padding(.vertical, compact ? 5 : 7)
            .frame(width: width, alignment: .topLeading)
            .frame(maxHeight: .infinity, alignment: .top)
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(palette.foreground.opacity(0.06)))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(palette.foreground.opacity(0.08), lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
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
    private var compactBody: some View {
        if let summary {
            let hasFive = summary.fiveHour.source == .official
            let hasSeven = summary.sevenDay.source == .official
            VStack(alignment: .leading, spacing: 4) {
                compactHeader(fetchedAt: summary.planFetchedAt, stale: summary.isPlanStale(now: now))
                HStack(alignment: .top, spacing: 8) {
                    if hasFive { compactColumn(title: ClaudeUsageText.session(locale), row: summary.fiveHour) }
                    if hasSeven { compactColumn(title: ClaudeUsageText.week(locale), row: summary.sevenDay) }
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 4) {
                compactHeader(fetchedAt: nil, stale: false)
                if let statusNote {
                    Text(statusNote)
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundStyle(palette.foreground.opacity(0.68))
                        .lineLimit(1)
                }
                Text(ClaudeUsageText.isTurkish(locale) ? "Ayarları aç →" : "Open Settings →")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(Self.tint)
            }
        }
    }

    private func compactHeader(fetchedAt: Date?, stale: Bool) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "sparkles")
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundStyle(Self.tint)
            Text("Gemini")
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(palette.foreground)
                .lineLimit(1)
            Spacer(minLength: 0)
            if let fetchedAt, now.timeIntervalSince(fetchedAt) > ClaudeUsageCardContent.timestampAfter {
                Text(ClaudeUsageText.clock24(fetchedAt))
                    .font(.system(size: 8.5).monospacedDigit())
                    .foregroundStyle(stale ? Color.orange.opacity(0.8) : palette.foreground.opacity(0.5))
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .frame(height: 12)
    }

    private func compactColumn(title: String, row: ClaudeUsageRow) -> some View {
        let percent = row.percent ?? 0
        return VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(title)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(palette.foreground.opacity(0.62))
                    .lineLimit(1)
                Spacer(minLength: 2)
                Text(ClaudeUsageText.percent(percent, locale: locale))
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(palette.foreground)
                    .lineLimit(1)
                    .fixedSize()
            }
            ClaudeUsageBar(fraction: min(1, percent / 100), tint: ClaudeUsageCardContent.tint(percent))
            if let short = compactReset(row) {
                Text(short)
                    .font(.system(size: 8.5).monospacedDigit())
                    .foregroundStyle(palette.foreground.opacity(0.52))
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func compactReset(_ row: ClaudeUsageRow) -> String? {
        if row.didReset { return ClaudeUsageText.isTurkish(locale) ? "Sıfırlandı" : "Reset" }
        return ClaudeUsageText.shortReset(row.resetsAt, didReset: false, now: now, locale: locale)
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
    var compact = false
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
                compact: compact,
                onOpen: onOpen
            )
        }
    }
}
