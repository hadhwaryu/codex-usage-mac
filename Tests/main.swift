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
print("Usage model checks passed")
