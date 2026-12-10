import Combine
import SwiftUI
import WidgetKit

private struct LiveUsage: Decodable {
    let quotas: [Quota]?
    let buckets: [TokenBucket]?

    static func fetch() -> Self? {
        guard let script = Bundle.main.url(forResource: "check-usage", withExtension: "py") else { return nil }
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        process.arguments = [script.path]
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            let data = output.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { return nil }
            return try JSONDecoder().decode(Self.self, from: data)
        } catch {
            return nil
        }
    }
}

@MainActor
final class UsageStore: ObservableObject {
    @Published private(set) var usage = UsageSnapshot.load()
    @Published private(set) var refreshing = false
    @Published private(set) var quotasFailed = false
    @Published private(set) var tokensFailed = false
    @Published private(set) var now = Date()

    init() {
        Task {
            while !Task.isCancelled {
                await refresh()
                try? await Task.sleep(for: .seconds(120))
            }
        }
    }

    func refresh() async {
        guard !refreshing else { return }
        refreshing = true
        defer { refreshing = false }
        let result = await Task.detached(priority: .utility) { LiveUsage.fetch() }.value
        NSLog("Codex Usage refresh completed: quotas=%d tokens=%d", result?.quotas != nil ? 1 : 0, result?.buckets != nil ? 1 : 0)
        now = Date()
        quotasFailed = result?.quotas == nil
        tokensFailed = result?.buckets == nil
        var latest = usage
        if let quotas = result?.quotas {
            latest.quotas = quotas
            latest.quotaRefresh = now
        }
        if let buckets = result?.buckets {
            latest.buckets = buckets
            latest.tokenRefresh = now
        }
        if !quotasFailed || !tokensFailed {
            latest.lastSuccess = now
            if let url = UsageSnapshot.cacheURL {
                do {
                    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                            withIntermediateDirectories: true)
                    try JSONEncoder().encode(latest).write(to: url, options: .atomic)
                    WidgetCenter.shared.reloadTimelines(ofKind: "CodexUsageWidget")
                } catch {
                    NSLog("Codex Usage could not save the widget snapshot.")
                }
            }
            usage = latest
        }
    }
}

@main
enum CodexUsage {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        let controller = MenuBarController()
        app.delegate = controller
        withExtendedLifetime(controller) { app.run() }
    }
}

@MainActor
final class MenuBarController: NSObject, NSApplicationDelegate {
    private let store = UsageStore()
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let popover = NSPopover()
    private var observation: AnyCancellable?

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let button = item.button else { return }
        button.target = self
        button.action = #selector(toggleDetail)
        button.imagePosition = .imageLeading
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(rootView: UsageDetail(store: store))
        updateButton()
        observation = store.objectWillChange.sink { [weak self] in
            Task { @MainActor in self?.updateButton() }
        }
    }

    private func updateButton() {
        guard let button = item.button else { return }
        if let quota = store.usage.weeklyQuota {
            let stale = store.quotasFailed || store.usage.quotaIsStale(at: store.now, for: [quota])
            let status = [quota.menuWarning, stale ? "Stale" : nil].compactMap { $0 }.joined(separator: " · ")
            let dark = button.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let scheme: ColorScheme = dark ? .dark : .light
            let renderer = ImageRenderer(content: QuotaBadge(quota: quota)
                .environment(\.colorScheme, scheme))
            renderer.scale = button.window?.backingScaleFactor ?? 2
            button.image = renderer.nsImage
            button.title = status
            if let warning = quota.menuWarning {
                let title = NSMutableAttributedString(string: status)
                title.addAttribute(.foregroundColor,
                                   value: NSColor(QuotaBadge.statusColor(for: quota, in: scheme)),
                                   range: NSRange(location: 0, length: warning.utf16.count))
                button.attributedTitle = title
            }
            let description = ["Codex usage, \(quota.remaining)% \(quota.title)", status]
                .filter { !$0.isEmpty }.joined(separator: " · ")
            button.toolTip = description
            if button.accessibilityLabel() != description {
                button.setAccessibilityLabel(description)
                NSLog("Codex Usage menu bar badge: %d, adjacent text: %@", quota.remaining, status)
            }
        } else {
            let description = store.refreshing ? "Loading weekly Codex quota" : "Weekly Codex quota unavailable"
            button.image = nil
            button.title = "Weekly —"
            button.setAccessibilityLabel(description)
            if button.toolTip != description {
                NSLog("Codex Usage menu bar: %@", description)
                button.toolTip = description
            }
        }
    }

    @objc private func toggleDetail() {
        guard let button = item.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
    }
}

private struct UsageDetail: View {
    @ObservedObject var store: UsageStore

    var body: some View {
        let now = store.now
        let usage = store.usage
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Codex usage").font(.headline)
                Spacer()
                Button("Refresh", systemImage: "arrow.clockwise") { Task { await store.refresh() } }
                    .labelStyle(.iconOnly)
                    .disabled(store.refreshing)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if usage.quotas.isEmpty {
                        Text(store.refreshing ? "Loading quotas…" : "Quota unavailable")
                            .foregroundStyle(.secondary)
                    } else if store.quotasFailed || usage.quotaIsStale(at: now) {
                        Text("Quota values are stale").font(.caption).foregroundStyle(.orange)
                    }
                    ForEach(Array(usage.quotas.enumerated()), id: \.offset) { _, quota in
                        VStack(alignment: .leading, spacing: 4) {
                            LabeledContent(quota.title, value: "\(quota.remaining)% left")
                            ProgressView(value: Double(quota.remaining), total: 100)
                                .tint(quota.tint)
                                .accessibilityLabel("\(quota.title) allowance remaining")
                            Text(quota.resetText).foregroundStyle(.secondary)
                                .font(.caption)
                            if let warning = quota.warning {
                                Text(warning).font(.caption).foregroundStyle(quota.tint)
                            }
                        }
                    }
                    Divider()
                    LabeledContent("Tokens today", value: usage.tokens(days: 1, ending: now)?.formatted() ?? "Unavailable")
                    if let total = usage.tokens(days: 7, ending: now) {
                        LabeledContent("Last 7 days", value: total.formatted())
                    }
                    if usage.tokenRefresh != nil,
                       store.tokensFailed || usage.isStale(since: usage.tokenRefresh, at: now) {
                        Text("Token values are stale").font(.caption).foregroundStyle(.orange)
                    }
                }
                .padding(.trailing, 3)
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: 380)
            Text(usage.lastSuccess.map {
                "Last successful refresh: \($0.formatted(date: .abbreviated, time: .shortened))"
            } ?? "Waiting for first successful refresh")
            .font(.caption).foregroundStyle(.secondary)
            Divider()
            Button("Quit Codex Usage") { NSApplication.shared.terminate(nil) }
        }
        .padding(18)
        .frame(width: 370)
    }
}
