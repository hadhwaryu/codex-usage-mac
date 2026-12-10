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

struct QuotaBadge: View {
    let quota: Quota
    var diameter: CGFloat = 20
    var showsPercent = false

    @Environment(\.colorScheme) private var colorScheme

    static func statusColor(for quota: Quota, in scheme: ColorScheme) -> Color {
        switch (quota.remaining, scheme) {
        case (...10, .dark): Color(red: 0.91, green: 0.36, blue: 0.34)
        case (...10, _): Color(red: 0.66, green: 0.13, blue: 0.13)
        case (...25, .dark): Color(red: 0.87, green: 0.47, blue: 0.18)
        case (...25, _): Color(red: 0.62, green: 0.29, blue: 0.06)
        case (_, .dark): Color(red: 0.30, green: 0.77, blue: 0.47)
        default: Color(red: 0.10, green: 0.44, blue: 0.26)
        }
    }

    var body: some View {
        let color = Self.statusColor(for: quota, in: colorScheme)
        let number = quota.remaining.formatted(.number.grouping(.never))
        let fontScale = showsPercent ? 0.32 : 0.45
        Circle()
            .strokeBorder(color, lineWidth: diameter / 16)
            .overlay {
                Text(number + (showsPercent ? "%" : ""))
                    .font(.system(size: diameter * (quota.remaining == 100 ? fontScale * 0.8 : fontScale), weight: .semibold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .padding(diameter / 9)
                    .foregroundStyle(color)
            }
            .frame(width: diameter, height: diameter)
    }
}
