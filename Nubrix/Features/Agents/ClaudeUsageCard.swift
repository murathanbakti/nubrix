import SwiftUI

struct ClaudeUsageCardContent: View {
    @Environment(\.nubrixPalette) private var palette
    let summary: ClaudeUsageSummary
    let now: Date
    var width: CGFloat = 140
    var compact = false
    var showsCost = true
    var note: String?
    let onOpen: () -> Void
    @Environment(\.locale) private var locale

    static let timestampAfter: TimeInterval = 10 * 60
    private static let sectionSpacing: CGFloat = 5

    var body: some View {
        let radius: CGFloat = compact ? 10 : 12
        Button(action: onOpen) {
            Group {
                if compact {
                    compactContent
                } else {
                    variants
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
        .help(ClaudeUsageText.tooltip(summary, now: now, locale: locale))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ClaudeUsageText.tooltip(summary, now: now, locale: locale))
    }

    private var compactContent: some View {
        VStack(alignment: .leading, spacing: 4) {
            compactHeader
            HStack(alignment: .top, spacing: 8) {
                compactColumn(title: fiveHourTitle, row: summary.fiveHour)
                compactColumn(title: sevenDayTitle, row: summary.sevenDay)
            }
        }
    }

    private var compactHeader: some View {
        HStack(spacing: 4) {
            Image(systemName: "sparkle")
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundStyle(AgentSessionState.working.tint)
            Text("Claude")
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(palette.foreground)
                .lineLimit(1)
            Spacer(minLength: 0)
            if let fetched = summary.planFetchedAt, now.timeIntervalSince(fetched) > Self.timestampAfter {
                let stale = summary.isPlanStale(now: now)
                Text(ClaudeUsageText.clock24(fetched))
                    .font(.system(size: 8.5).monospacedDigit())
                    .foregroundStyle(stale ? Color.orange.opacity(0.8) : palette.foreground.opacity(0.5))
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .frame(height: 12)
    }

    @ViewBuilder
    private func compactColumn(title: String, row: ClaudeUsageRow) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(title)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(palette.foreground.opacity(0.62))
                    .lineLimit(1)
                Spacer(minLength: 2)
                if row.source == .official, let percent = row.percent {
                    Text(ClaudeUsageText.percent(percent, locale: locale))
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(palette.foreground)
                        .lineLimit(1)
                        .fixedSize()
                } else {
                    Text(AgentUsageFormat.tokens(row.totals.tokens))
                        .font(.system(size: 10, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(palette.foreground)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            if row.source == .official, let percent = row.percent {
                ClaudeUsageBar(fraction: min(1, percent / 100), tint: Self.tint(percent))
                if let short = compactReset(row) {
                    Text(short)
                        .font(.system(size: 8.5).monospacedDigit())
                        .foregroundStyle(palette.foreground.opacity(0.52))
                        .lineLimit(1)
                }
            } else {
                ClaudeUsageBar(fraction: row.relative ?? 0, tint: palette.foreground.opacity(0.5))
                Text(estimateCaption(row))
                    .font(.system(size: 8.5))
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
    private var variants: some View {
        if summary.hasOfficial {
            ViewThatFits(in: .vertical) {
                stack { header; fiveHourRow; sevenDayRow }
                stack { fiveHourRow; sevenDayRow }
            }
        } else {
            ViewThatFits(in: .vertical) {
                stack { header; estimateRow(summary.fiveHour, title: fiveHourTitle, visual: .bar)
                    estimateRow(summary.sevenDay, title: sevenDayTitle, visual: .sparkOrNote) }
                stack { header; estimateRow(summary.fiveHour, title: fiveHourTitle, visual: .bar)
                    estimateRow(summary.sevenDay, title: sevenDayTitle, visual: .none) }
                stack { estimateRow(summary.fiveHour, title: fiveHourTitle, visual: .bar)
                    estimateRow(summary.sevenDay, title: sevenDayTitle, visual: .none) }
            }
        }
    }

    private func stack<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Self.sectionSpacing) {
            content()
        }
    }

    private var fiveHourTitle: String { ClaudeUsageText.fiveHourTitle(summary.fiveHour, locale: locale) }
    private var sevenDayTitle: String { ClaudeUsageText.sevenDayTitle(summary.sevenDay, locale: locale) }

    private var header: some View {
        HStack(spacing: 5) {
            Image(systemName: "sparkle")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(AgentSessionState.working.tint)
            Text("Claude")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.foreground)
                .lineLimit(1)
            Spacer(minLength: 0)
            if let fetched = summary.planFetchedAt, now.timeIntervalSince(fetched) > Self.timestampAfter {
                let stale = summary.isPlanStale(now: now)
                HStack(spacing: 3) {
                    Image(systemName: "clock")
                        .font(.system(size: 8.5, weight: .medium))
                    Text(ClaudeUsageText.clock24(fetched))
                        .font(.system(size: 9.5).monospacedDigit())
                        .lineLimit(1)
                        .fixedSize()
                }
                .foregroundStyle(stale ? Color.orange.opacity(0.8) : palette.foreground.opacity(0.55))
            }
        }
        .frame(height: 14)
    }

    @ViewBuilder
    private var fiveHourRow: some View {
        if summary.fiveHour.source == .official {
            officialRow(title: fiveHourTitle, row: summary.fiveHour)
        } else {
            estimateRow(summary.fiveHour, title: fiveHourTitle, visual: .bar)
        }
    }

    @ViewBuilder
    private var sevenDayRow: some View {
        if summary.sevenDay.source == .official {
            officialRow(title: sevenDayTitle, row: summary.sevenDay)
        } else {
            estimateRow(summary.sevenDay, title: sevenDayTitle, visual: .bar)
        }
    }

    private func officialRow(title: String, row: ClaudeUsageRow) -> some View {
        meterRow(title: title, percent: row.percent ?? 0,
                 caption: ClaudeUsageText.resetCaption(row.resetsAt, didReset: row.didReset, now: now, locale: locale))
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
            ClaudeUsageBar(fraction: min(1, percent / 100), tint: Self.tint(percent))
            if let caption {
                Text(caption)
                    .font(.system(size: 9.5))
                    .foregroundStyle(palette.foreground.opacity(0.55))
                    .lineLimit(1)
            }
        }
    }

    private enum EstimateVisual { case bar, sparkOrNote, none }

    private func estimateRow(_ row: ClaudeUsageRow, title: String, visual: EstimateVisual) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(title)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(palette.foreground.opacity(0.62))
                    .lineLimit(1)
                Spacer(minLength: 2)
                Text(AgentUsageFormat.tokens(row.totals.tokens))
                    .font(.system(size: 12, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(palette.foreground)
                    .lineLimit(1)
            }
            switch visual {
            case .bar:
                if row.source == .official, let percent = row.percent {
                    ClaudeUsageBar(fraction: min(1, percent / 100), tint: Self.tint(percent))
                } else {
                    ClaudeUsageBar(fraction: row.relative ?? 0, tint: palette.foreground.opacity(0.5))
                }
            case .sparkOrNote:
                if let note {
                    Text(note)
                        .font(.system(size: 9.5))
                        .foregroundStyle(palette.foreground.opacity(0.55))
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    ClaudeUsageSpark(values: summary.daily)
                }
            case .none:
                EmptyView()
            }
            Text(estimateCaption(row))
                .font(.system(size: 9.5))
                .foregroundStyle(palette.foreground.opacity(0.55))
                .lineLimit(1)
        }
    }

    private func estimateCaption(_ row: ClaudeUsageRow) -> String {
        if showsCost, row.totals.costUSD > 0 { return ClaudeUsageText.cost(row.totals.costUSD) }
        return ClaudeUsageText.turns(row.totals.turns, locale: locale)
    }

    static func tint(_ percent: Double) -> Color {
        AgentMeter.color(for: percent)
    }
}

struct ClaudeUsageBar: View {
    @Environment(\.nubrixPalette) private var palette
    let fraction: Double
    let tint: Color

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(palette.foreground.opacity(0.14))
                Capsule()
                    .fill(tint)
                    .frame(width: fraction > 0 ? max(4, proxy.size.width * CGFloat(min(1, max(0, fraction)))) : 0)
            }
        }
        .frame(height: 4)
    }
}

struct ClaudeUsageSpark: View {
    @Environment(\.nubrixPalette) private var palette
    let values: [Int]

    var body: some View {
        let peak = max(1, values.max() ?? 1)
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(Array(values.enumerated()), id: \.offset) { index, value in
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(palette.foreground.opacity(index == values.count - 1 ? 0.6 : 0.3))
                    .frame(maxWidth: .infinity)
                    .frame(height: value == 0 ? 2 : max(3, 12 * CGFloat(value) / CGFloat(peak)))
            }
        }
        .frame(height: 12, alignment: .bottom)
    }
}

struct ClaudeUsageCard: View {
    @ObservedObject var agents = AgentSessionStore.shared
    @ObservedObject var plan = ClaudePlanUsageStore.shared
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
        if let summary = agents.usageSummary(now: now) {
            ClaudeUsageCardContent(summary: summary, now: now, width: width, compact: compact, note: plan.statusText, onOpen: onOpen)
        }
    }
}
