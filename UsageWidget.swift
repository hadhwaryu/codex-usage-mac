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
            if usage.quotas.isEmpty {
                Text("Open Codex Usage to refresh").font(.caption)
                Spacer(minLength: 0)
            } else {
                GeometryReader { geometry in
                    let columns = min(usage.quotas.count, max(1, Int(geometry.size.width / 70)))
                    let rows = (usage.quotas.count + columns - 1) / columns
                    let ringSize = min(48, max(12, geometry.size.height / CGFloat(rows) - 43))
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: columns), spacing: 3) {
                        ForEach(Array(usage.quotas.enumerated()), id: \.offset) { _, quota in
                            VStack(spacing: 2) {
                                Text(quota.title).font(.caption2.weight(.semibold)).lineLimit(1)
                                QuotaRing(quota: quota, width: 3)
                                    .frame(width: ringSize, height: ringSize)
                                    .overlay {
                                        Text("\(quota.remaining)%").font(.caption2.bold())
                                            .monospacedDigit().minimumScaleFactor(0.45).lineLimit(1)
                                            .padding(3)
                                    }
                                if let warning = quota.warning {
                                    Text(warning).foregroundStyle(quota.tint).lineLimit(1)
                                }
                                Text(quota.resetText)
                                    .foregroundStyle(.secondary).lineLimit(2)
                            }
                            .font(.system(size: 9))
                            .minimumScaleFactor(0.65)
                            .multilineTextAlignment(.center)
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .frame(maxHeight: .infinity, alignment: .center)
                }
            }
            let count = usage.tokens(days: 1, ending: entry.date)?.formatted() ?? "Unavailable"
            let stale = usage.isStale(since: usage.tokenRefresh, at: entry.date)
            Text("Tokens today · \(count)\(stale ? " (stale)" : "")")
                .font(.caption2.monospacedDigit()).lineLimit(1).minimumScaleFactor(0.75)
        }
        .containerBackground(.fill.tertiary, for: .widget)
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
