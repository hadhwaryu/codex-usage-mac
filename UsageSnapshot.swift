import Foundation

struct Quota: Codable, Equatable {
    let usedPercent: Int
    let windowDurationMins: Int?
    let resetsAt: Double?
    var meter: String? = nil

    var remaining: Int { 100 - min(100, max(0, usedPercent)) }
    var title: String {
        let duration: String
        switch windowDurationMins {
        case 10080: duration = "Weekly"
        case 1440: duration = "Daily"
        case let minutes? where minutes > 0 && minutes.isMultiple(of: 1440):
            duration = "\(minutes / 1440)-day"
        case let minutes? where minutes > 0 && minutes.isMultiple(of: 60):
            duration = "\(minutes / 60)-hour"
        case let minutes? where minutes > 0: duration = "\(minutes)-minute"
        default: duration = "Quota"
        }
        return meter.map { "\($0) · \(duration)" } ?? duration
    }
    var reset: Date? { resetsAt.map(Date.init(timeIntervalSince1970:)) }
    var menuWarning: String? {
        if remaining <= 10 { return "Critical" }
        if remaining <= 25 { return "Low" }
        return nil
    }
    var warning: String? { menuWarning.map { "\($0) allowance" } }
}

struct TokenBucket: Codable {
    let startDate: String
    let tokens: Int64
}

struct UsageSnapshot: Codable {
    var quotas: [Quota] = []
    var buckets: [TokenBucket] = []
    var quotaRefresh: Date?
    var tokenRefresh: Date?
    var lastSuccess: Date?

    static var cacheURL: URL? {
        guard let record = getpwuid(getuid())?.pointee, let home = record.pw_dir else { return nil }
        return URL(fileURLWithPath: String(cString: home), isDirectory: true)
            .appendingPathComponent("Library/Application Support/Codex Usage Monitor/usage.json")
    }

    static func load() -> Self {
        guard let url = cacheURL, let data = try? Data(contentsOf: url) else { return Self() }
        return (try? JSONDecoder().decode(Self.self, from: data)) ?? Self()
    }

    var tightest: Quota? { quotas.min { $0.remaining < $1.remaining } }

    func isStale(since refresh: Date?, at now: Date) -> Bool {
        refresh.map { now.timeIntervalSince($0) >= 600 } ?? false
    }

    func quotaIsStale(at now: Date) -> Bool {
        isStale(since: quotaRefresh, at: now) || quotas.contains {
            guard let reset = $0.reset, let quotaRefresh else { return false }
            return reset > quotaRefresh && reset <= now
        }
    }

    static func dayKey(_ date: Date) -> String {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.calendar = Calendar(identifier: .gregorian)
        format.dateFormat = "yyyy-MM-dd"
        return format.string(from: date)
    }

    func tokens(days: Int, ending now: Date) -> Int64? {
        let byDay = Dictionary(buckets.map { ($0.startDate, $0.tokens) }, uniquingKeysWith: { _, latest in latest })
        let calendar = Calendar(identifier: .gregorian)
        var total: Int64 = 0
        for offset in 0..<days {
            guard let date = calendar.date(byAdding: .day, value: -offset, to: now),
                  let count = byDay[Self.dayKey(date)], count >= 0 else { return nil }
            let (sum, overflow) = total.addingReportingOverflow(count)
            guard !overflow else { return nil }
            total = sum
        }
        return total
    }
}

enum WidgetPeriod: Int {
    case daily = 1
    case weekly = 7

    var title: String { self == .daily ? "Daily" : "Weekly" }
    var tokenLabel: String { self == .daily ? "Tokens today" : "Tokens · 7 days" }

    func quota(in usage: UsageSnapshot) -> Quota? {
        usage.quotas.first { $0.meter == nil && $0.windowDurationMins == rawValue * 1440 }
    }

    func latestEarlierDailyBucket(in usage: UsageSnapshot, at date: Date) -> TokenBucket? {
        guard self == .daily else { return nil }
        let today = UsageSnapshot.dayKey(date)
        return usage.buckets.filter { $0.startDate < today && $0.tokens >= 0 }
            .max { $0.startDate < $1.startDate }
    }

    func tokens(in usage: UsageSnapshot, at date: Date) -> Int64? {
        usage.tokens(days: rawValue, ending: date)
    }
}
