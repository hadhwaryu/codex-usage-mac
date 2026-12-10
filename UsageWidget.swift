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
        let daily = Quota(usedPercent: 36, windowDurationMins: 1440, resetsAt: now.addingTimeInterval(7200).timeIntervalSince1970)
        let weekly = Quota(usedPercent: 82, windowDurationMins: 10080, resetsAt: now.addingTimeInterval(86400).timeIntervalSince1970)
        let buckets = (0..<7).compactMap { offset in
            Calendar.current.date(byAdding: .day, value: -offset, to: now).map {
                TokenBucket(startDate: UsageSnapshot.dayKey($0), tokens: 124_000)
            }
        }
        let usage = UsageSnapshot(quotas: [daily, weekly], buckets: buckets,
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

    var body: some View {
        let usage = entry.usage
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Codex usage").font(.headline)
                Spacer(minLength: 0)
                if entry.preview {
                    Text("Sample").font(.caption2).foregroundStyle(.secondary)
                } else if usage.quotaIsStale(at: entry.date) {
                    Text("Stale").font(.caption2).foregroundStyle(.orange)
                }
            }
            HStack(alignment: .top, spacing: 6) {
                periodColumn(.daily)
                Divider()
                periodColumn(.weekly)
            }
            .frame(maxHeight: .infinity)
        }
        .containerBackground(.fill.tertiary, for: .widget)
    }

    private func periodColumn(_ period: WidgetPeriod) -> some View {
        let quota = period.quota(in: entry.usage)
        let count = period.tokens(in: entry.usage, at: entry.date)
        let earlier = count == nil ? period.latestEarlierDailyBucket(in: entry.usage, at: entry.date) : nil
        let tokensStale = entry.usage.isStale(since: entry.usage.tokenRefresh, at: entry.date)
        return VStack(alignment: .leading, spacing: 3) {
            Text(period.title).font(.caption.weight(.semibold))
            Text(quota.map { "\($0.remaining)%" } ?? "—")
                .font(.title3.bold().monospacedDigit())
                .foregroundStyle(quota?.tint ?? .secondary)
            Text(quota == nil ? "No quota reported" : "Remaining")
                .foregroundStyle(.secondary)
            Text(quota?.resetText ?? "Reset unavailable")
                .foregroundStyle(.secondary)
                .lineLimit(3)
            Spacer(minLength: 2)
            Text(earlier.map { "Tokens · \(String($0.startDate.suffix(5)))" } ?? period.tokenLabel)
                .foregroundStyle(.secondary)
            Text((count ?? earlier?.tokens).map { "\($0.formatted())\(tokensStale ? " (stale)" : "")" } ?? "Unavailable")
                .fontWeight(.semibold)
                .monospacedDigit()
                .lineLimit(1)
        }
        .font(.caption2)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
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
        .description("Daily and weekly allowance, local reset times, and token totals.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
