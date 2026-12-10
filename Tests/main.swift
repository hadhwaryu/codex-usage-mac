import Foundation

let weekly = Quota(usedPercent: 82, windowDurationMins: 10080, resetsAt: 1)
let hourly = Quota(usedPercent: 75, windowDurationMins: 300, resetsAt: nil)
let now = Date()
let snapshot = UsageSnapshot(quotas: [hourly, weekly], buckets: [], quotaRefresh: now, tokenRefresh: now, lastSuccess: now)
precondition(snapshot.tightest?.title == "Weekly")
precondition(weekly.remaining == 18 && hourly.title == "5-hour")
precondition(hourly.warning == "Low allowance")
precondition(Quota(usedPercent: 90, windowDurationMins: nil, resetsAt: nil).warning == "Critical allowance")
precondition(snapshot.tokens(days: 1, ending: now) == nil)
let dates = (0..<7).map { Calendar.current.date(byAdding: .day, value: -$0, to: now)! }
var history = snapshot
history.buckets = dates.map { TokenBucket(startDate: UsageSnapshot.dayKey($0), tokens: 5) }
precondition(history.tokens(days: 7, ending: now) == 35)
precondition(history.tokens(days: 1, ending: now) == 5)
precondition(history.isStale(since: now, at: now.addingTimeInterval(601)))
precondition(weekly.menuWarning == "Low")
precondition(Quota(usedPercent: 90, windowDurationMins: nil, resetsAt: nil).menuWarning == "Critical")
for used in [0, 3, 74] {
    precondition(Quota(usedPercent: used, windowDurationMins: nil, resetsAt: nil).menuWarning == nil)
}

let daily = Quota(usedPercent: 25, windowDurationMins: 1440, resetsAt: nil)
let namedDaily = Quota(usedPercent: 30, windowDurationMins: 1440, resetsAt: nil, meter: "Other")
var widgetUsage = snapshot
precondition(WidgetPeriod.daily.quota(in: widgetUsage) == nil)
precondition(WidgetPeriod.weekly.quota(in: widgetUsage) == weekly)
widgetUsage.quotas.insert(contentsOf: [namedDaily, daily], at: 0)
precondition(WidgetPeriod.daily.quota(in: widgetUsage) == daily)
precondition(WidgetPeriod.daily.tokens(in: history, at: now) == 5)
precondition(WidgetPeriod.weekly.tokens(in: history, at: now) == 35)
precondition(WidgetPeriod.weekly.tokens(in: widgetUsage, at: now) == nil)
let yesterday = UsageSnapshot.dayKey(dates[1])
widgetUsage.buckets = [TokenBucket(startDate: yesterday, tokens: 42)]
precondition(WidgetPeriod.daily.tokens(in: widgetUsage, at: now) == nil)
precondition(WidgetPeriod.daily.latestEarlierDailyBucket(in: widgetUsage, at: now)?.tokens == 42)
precondition(WidgetPeriod.weekly.latestEarlierDailyBucket(in: widgetUsage, at: now) == nil)
print("Usage model checks passed")
