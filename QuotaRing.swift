import SwiftUI

extension Quota {
    var tint: Color {
        if remaining <= 10 { return .red }
        if remaining <= 25 { return .orange }
        return .green
    }

    var resetText: String {
        reset.map { "Resets \($0.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().hour().minute()))" }
            ?? "Reset time unavailable"
    }
}

struct QuotaRing: View {
    let quota: Quota
    let width: CGFloat

    var body: some View {
        Circle().stroke(.secondary.opacity(0.24), lineWidth: width)
            .overlay {
                Circle()
                    .trim(from: 0, to: CGFloat(quota.remaining) / 100)
                    .stroke(quota.tint, style: StrokeStyle(lineWidth: width, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .padding(width / 2)
            .accessibilityHidden(true)
    }
}

struct MenuQuotaBadge: View {
    let quota: Quota

    @Environment(\.colorScheme) private var colorScheme

    static func warningColor(for quota: Quota, in colorScheme: ColorScheme) -> Color? {
        guard quota.menuWarning != nil else { return nil }
        if quota.remaining <= 10 {
            return colorScheme == .dark
                ? Color(red: 0.91, green: 0.36, blue: 0.34)
                : Color(red: 0.66, green: 0.13, blue: 0.13)
        }
        return colorScheme == .dark
            ? Color(red: 0.87, green: 0.47, blue: 0.18)
            : Color(red: 0.62, green: 0.29, blue: 0.06)
    }

    var body: some View {
        Circle()
            .strokeBorder(Self.warningColor(for: quota, in: colorScheme) ?? .primary.opacity(0.8),
                          lineWidth: 1.25)
            .overlay {
                Text(quota.remaining.formatted(.number.grouping(.never)))
                    .font(.system(size: quota.remaining == 100 ? 7 : 9, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
            }
            .frame(width: 20, height: 20)
    }
}
