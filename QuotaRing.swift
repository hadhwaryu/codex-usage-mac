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
