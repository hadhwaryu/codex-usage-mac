import SwiftUI

extension Quota {
    var tint: Color {
        if remaining < 10 { return .red }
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

    private var color: Color {
        switch quota.menuWarning {
        case "Critical":
            colorScheme == .dark
                ? Color(red: 0.91, green: 0.36, blue: 0.34)
                : Color(red: 0.66, green: 0.13, blue: 0.13)
        case "Low":
            colorScheme == .dark
                ? Color(red: 0.95, green: 0.62, blue: 0.29)
                : Color(red: 0.68, green: 0.33, blue: 0.06)
        default:
            colorScheme == .dark
                ? Color(red: 0.39, green: 0.85, blue: 0.49)
                : Color(red: 0.12, green: 0.48, blue: 0.21)
        }
    }

    var body: some View {
        let strokeWidth = diameter / 16
        let number = quota.remaining.formatted(.number.grouping(.never))
        let fontScale = showsPercent ? 0.32 : quota.remaining == 100 ? 0.35 : 0.45
        Circle()
            .strokeBorder(color.opacity(quota.remaining == 0 ? 1 : 0.3), lineWidth: strokeWidth)
            .overlay {
                Circle()
                    .trim(from: 0, to: CGFloat(quota.remaining) / 100)
                    .stroke(color, style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(strokeWidth / 2)
            }
            .overlay {
                Text(number + (showsPercent ? "%" : ""))
                    .font(.system(size: diameter * fontScale, weight: .semibold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .padding(diameter / 12)
                    .foregroundStyle(color)
            }
            .frame(width: diameter, height: diameter)
    }
}
