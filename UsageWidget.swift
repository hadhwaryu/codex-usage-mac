import SwiftUI
import WidgetKit

struct UsageEntry: TimelineEntry {
    let date: Date
    let usage: UsageSnapshot
    var preview = false
}

struct UsageTimeline: TimelineProvider {
    func placeholder(in context: Context) -> UsageEntry {
        let now = Date()
        let weekly = Quota(usedPercent: 82, windowDurationMins: 10080, resetsAt: now.addingTimeInterval(86400).timeIntervalSince1970)
        let usage = UsageSnapshot(quotas: [weekly],
                                  buckets: [TokenBucket(startDate: UsageSnapshot.dayKey(now), tokens: 124_000)],
                                  quotaRefresh: now, tokenRefresh: now, lastSuccess: now)
        return UsageEntry(date: now, usage: usage, preview: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (UsageEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : UsageEntry(date: .now, usage: .load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<UsageEntry>) -> Void) {
        let now = Date()
        let usage = UsageSnapshot.load()
        let nextRefresh = now.addingTimeInterval(900)
        var transitions = [usage.quotaRefresh?.addingTimeInterval(600),
                           usage.tokenRefresh?.addingTimeInterval(600),
                           Calendar.current.dateInterval(of: .day, for: now)?.end]
        if let refreshed = usage.quotaRefresh {
            transitions += usage.quotas.map { quota in quota.reset.flatMap { $0 > refreshed ? $0 : nil } }
        }
        let dates = Set(transitions.compactMap { $0 }.filter { $0 > now && $0 < nextRefresh })
        let entries = ([now] + dates.sorted()).map { UsageEntry(date: $0, usage: usage) }
        completion(Timeline(entries: entries, policy: .after(nextRefresh)))
    }
}

struct UsageWidgetView: View {
    let entry: UsageEntry
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let usage = entry.usage
        let weekly = usage.weeklyQuota
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Codex usage").font(.headline)
                Spacer(minLength: 0)
                if entry.preview {
                    Text("Sample").font(.caption2).foregroundStyle(.secondary)
                } else if let weekly, usage.quotaIsStale(at: entry.date, for: [weekly]) {
                    Text("Stale").font(.caption2).foregroundStyle(.orange)
                }
            }
            quotaSlot("Weekly", quota: weekly)
                .frame(maxHeight: .infinity, alignment: .center)
            let count = usage.tokens(days: 1, ending: entry.date)?.formatted() ?? "Unavailable"
            let stale = usage.isStale(since: usage.tokenRefresh, at: entry.date)
            Text("Tokens today · \(count)\(stale ? " (stale)" : "")")
                .font(.caption2.monospacedDigit()).lineLimit(1).minimumScaleFactor(0.75)
        }
        .containerBackground(.fill.tertiary, for: .widget)
    }

    private func quotaSlot(_ title: String, quota: Quota?) -> some View {
        VStack(spacing: 3) {
            Text(title).font(.caption2.weight(.semibold))
            if let quota {
                QuotaBadge(quota: quota, diameter: 36, showsPercent: true)
                if let warning = quota.menuWarning {
                    Text(warning).foregroundStyle(QuotaBadge.statusColor(for: quota, in: colorScheme))
                }
                Text(quota.resetText).foregroundStyle(.secondary).lineLimit(3)
            } else {
                Text("Unavailable")
                    .foregroundStyle(.secondary)
                    .frame(height: 36)
            }
        }
        .font(.system(size: 9))
        .minimumScaleFactor(0.8)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

}

@main
struct CodexUsageWidgets: WidgetBundle {
    var body: some Widget { CodexUsageWidget() }
}

struct CodexUsageWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "CodexUsageWidget", provider: UsageTimeline()) { entry in
            UsageWidgetView(entry: entry)
        }
        .configurationDisplayName("Codex Usage")
        .description("Remaining Codex allowance, local reset times, and today’s tokens.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
