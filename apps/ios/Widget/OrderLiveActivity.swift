import ActivityKit
import WidgetKit
import SwiftUI

struct OrderLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: OrderAttributes.self) { context in
            LockScreenOrderActivity(context: context)
                .widgetURL(URL(string: context.attributes.orderURL))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading, priority: 1) {
                    Image("Mascot")
                        .renderingMode(.original)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 34, height: 34)
                        .accessibilityLabel("Daqqa")
                        .environment(\.layoutDirection, .leftToRight)
                }

                DynamicIslandExpandedRegion(.trailing, priority: 1) {
                    Text("#\(context.attributes.number)")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .environment(\.layoutDirection, .leftToRight)
                }

                DynamicIslandExpandedRegion(.center, priority: 2) {
                    ElapsedOrderClock(state: context.state)
                        .font(.system(size: 34, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .minimumScaleFactor(0.75)
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel(context.state.label)
                }

                DynamicIslandExpandedRegion(.bottom, priority: 1) {
                    ActivityStepTracker(state: context.state, island: true)
                        .padding(.top, 4)
                }
            } compactLeading: {
                Image("Mascot")
                    .renderingMode(.original)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 22, height: 22)
                    .accessibilityLabel("Daqqa")
                    .environment(\.layoutDirection, .leftToRight)
            } compactTrailing: {
                Text("#\(context.attributes.number)")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .environment(\.layoutDirection, .leftToRight)
            } minimal: {
                Image("Mascot")
                    .renderingMode(.original)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 18, height: 18)
                    .accessibilityLabel("Daqqa")
            }
            .keylineTint(DaqqaActivityPalette.orange)
            .widgetURL(URL(string: context.attributes.orderURL))
        }
    }
}

private struct LockScreenOrderActivity: View {
    let context: ActivityViewContext<OrderAttributes>

    var body: some View {
        VStack(spacing: 16) {
            HStack(alignment: .center, spacing: 12) {
                Image("Mascot")
                    .renderingMode(.original)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 46, height: 46)
                    .accessibilityLabel("Daqqa")

                Spacer(minLength: 12)

                VStack(alignment: .trailing, spacing: 2) {
                    Text(context.attributes.cafeName)
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(DaqqaActivityPalette.muted)
                        .lineLimit(1)
                    Text("#\(context.attributes.number)")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .monospacedDigit()
                }
            }
            .environment(\.layoutDirection, .leftToRight)

            ElapsedOrderClock(state: context.state)
                .font(.system(size: 42, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .frame(maxWidth: .infinity)
                .accessibilityLabel(context.state.label)

            ActivityStepTracker(state: context.state, island: false)

            if context.isStale {
                Text(context.state.label)
                    .font(.footnote.weight(.medium))
                    .foregroundColor(DaqqaActivityPalette.muted)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(18)
        .foregroundColor(DaqqaActivityPalette.ink)
        .activityBackgroundTint(DaqqaActivityPalette.cream)
        .activitySystemActionForegroundColor(DaqqaActivityPalette.ink)
    }
}

private struct ElapsedOrderClock: View {
    let state: OrderAttributes.ContentState

    var body: some View {
        if let endedAt = state.endedAtDate {
            Text(verbatim: Self.duration(from: state.startedAtDate, to: endedAt))
        } else {
            Text(state.startedAtDate, style: .timer)
        }
    }

    private static func duration(from start: Date, to end: Date) -> String {
        let seconds = max(0, Int(end.timeIntervalSince(start)))
        let hours = seconds / 3_600
        let minutes = (seconds % 3_600) / 60
        let remainder = seconds % 60
        return String(format: "%02d:%02d:%02d", hours, minutes, remainder)
    }
}

private struct ActivityStepTracker: View {
    let state: OrderAttributes.ContentState
    let island: Bool

    private var circleSize: CGFloat { island ? 30 : 36 }
    private var labelSize: CGFloat { island ? 9 : 12 }
    private var labels: [String] {
        [state.preparingLabel, state.readyLabel, state.deliveredLabel]
    }
    private let icons = ["cup.and.saucer.fill", "bag.fill", "checkmark"]

    var body: some View {
        HStack(alignment: .top, spacing: island ? 4 : 8) {
            step(0)
            connector(after: 0)
            step(1)
            connector(after: 1)
            step(2)
        }
        .frame(maxWidth: .infinity)
        .environment(\.layoutDirection, state.usesRightToLeftLayout ? .rightToLeft : .leftToRight)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(state.preparingLabel), \(state.readyLabel), \(state.deliveredLabel)")
        .accessibilityValue(state.label)
    }

    private func step(_ index: Int) -> some View {
        let isCurrent = index == state.currentStep
        let isComplete = index < state.currentStep
        let color = isCurrent ? DaqqaActivityPalette.orange : DaqqaActivityPalette.inactive

        return VStack(spacing: island ? 4 : 6) {
            ZStack {
                Circle()
                    .fill(color)
                    .frame(width: circleSize, height: circleSize)
                Image(systemName: isComplete ? "checkmark" : icons[index])
                    .font(.system(size: island ? 13 : 16, weight: .semibold))
                    .foregroundColor(isCurrent ? .white : DaqqaActivityPalette.icon)
            }

            Text(labels[index])
                .font(.system(size: labelSize, weight: isCurrent ? .semibold : .medium))
                .foregroundColor(DaqqaActivityPalette.ink)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .multilineTextAlignment(.center)
                .frame(maxWidth: island ? 76 : 110)
        }
        .frame(maxWidth: .infinity)
    }

    private func connector(after index: Int) -> some View {
        Capsule()
            .fill(index < state.currentStep ? DaqqaActivityPalette.orange.opacity(0.55) : DaqqaActivityPalette.inactive)
            .frame(maxWidth: island ? 28 : 46)
            .frame(height: 3)
            .padding(.top, circleSize / 2 - 1.5)
            .accessibilityHidden(true)
    }
}

private enum DaqqaActivityPalette {
    static let orange = Color(red: 0.93, green: 0.35, blue: 0.24)
    static let ink = Color(red: 0.25, green: 0.14, blue: 0.12)
    static let muted = Color(red: 0.55, green: 0.45, blue: 0.41)
    static let inactive = Color(red: 0.89, green: 0.84, blue: 0.80)
    static let icon = Color(red: 0.40, green: 0.31, blue: 0.27)
    static let cream = Color(red: 1.0, green: 0.975, blue: 0.94)
}

@main
struct DaqqaWidgets: WidgetBundle {
    var body: some Widget {
        OrderLiveActivity()
    }
}
