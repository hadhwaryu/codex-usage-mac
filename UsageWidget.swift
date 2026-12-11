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
        let buckets = (0..<7).compactMap { offset in
            Calendar.current.date(byAdding: .day, value: -offset, to: now).map {
                TokenBucket(startDate: UsageSnapshot.dayKey($0), tokens: 124_000)
            }
        }
        let usage = UsageSnapshot(quotas: [weekly], buckets: buckets,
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
            transitions.append(usage.weeklyQuota?.reset.flatMap { $0 > refreshed ? $0 : nil })
        }
        let dates = Set(transitions.compactMap { $0 }.filter { $0 > now && $0 < nextRefresh })
        let entries = ([now] + dates.sorted()).map { UsageEntry(date: $0, usage: usage) }
        completion(Timeline(entries: entries, policy: .after(nextRefresh)))
    }
}

struct UsageWidgetView: View {
    let entry: UsageEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Codex usage").font(.headline)
                Spacer(minLength: 0)
                if entry.preview {
                    Text("Sample").font(.caption2).foregroundStyle(.secondary)
                }
            }
            weeklyDetails
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .containerBackground(.fill.tertiary, for: .widget)
    }

    private var weeklyDetails: some View {
        let usage = entry.usage
        let quota = usage.weeklyQuota
        let summary = usage.reportedTokens(days: 7, ending: entry.date)
        let quotaStale = quota.map { usage.quotaIsStale(at: entry.date, for: [$0]) } ?? false
        let tokensStale = usage.isStale(since: usage.tokenRefresh, at: entry.date)
        return VStack(alignment: .leading, spacing: 3) {
            Text("Weekly allowance").font(.caption.weight(.semibold))
            if let quota {
                HStack(spacing: 6) {
                    QuotaBadge(quota: quota, diameter: family == .systemSmall ? 38 : 48, showsPercent: true)
                        .accessibilityLabel("\(quota.remaining)% remaining")
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Remaining")
                        if let reset = quota.reset {
                            Text("Resets \(reset.formatted(.dateTime.month(.abbreviated).day()))")
                            Text(reset.formatted(date: .omitted, time: .shortened))
                        } else {
                            Text("Reset time unavailable")
                        }
                        if quotaStale {
                            Text("Quota data is stale")
                        }
                    }
                    .foregroundStyle(.secondary)
                    .minimumScaleFactor(0.8)
                }
            } else {
                Text("Allowance unavailable").foregroundStyle(.secondary)
            }
            Spacer(minLength: 2)
            if let summary {
                let compactTotal = summary.total.formatted(.number.notation(.compactName).precision(.fractionLength(0...1)))
                VStack(alignment: .leading, spacing: 2) {
                    Text("7-day tokens · \(compactTotal)")
                        .fontWeight(.semibold)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .accessibilityLabel("7-day tokens, \(summary.total.formatted())")
                    if summary.reportedDays < 7 || tokensStale {
                        let coverage = summary.reportedDays < 7 ? "\(summary.reportedDays) of 7 days reported" : nil
                        Text([coverage, tokensStale ? "Stale" : nil].compactMap { $0 }.joined(separator: " · "))
                            .foregroundStyle(.secondary)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("7-day tokens · Unavailable").foregroundStyle(.secondary)
            }
        }
        .font(.caption2)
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
        .description("Weekly allowance, local reset time, and the past seven days of tokens.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
