import SwiftUI

struct CalorieRing: View {
    let consumed: Double
    let goal: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var progress: Double {
        guard consumed.isFinite, goal.isFinite, goal > 0 else { return 0 }
        return min(max(consumed / goal, 0), 1)
    }

    private var isOver: Bool { consumed.isFinite && goal.isFinite && consumed > goal }

    private var displayedAmount: Double {
        guard consumed.isFinite, goal.isFinite else { return 0 }
        return abs((goal - consumed).rounded())
    }

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 12) {
                    Text(displayedAmount.kcalText)
                        .font(.steakNumber(.largeTitle, weight: .black).monospacedDigit())
                        .contentTransition(.numericText(value: displayedAmount))
                        .animation(reduceMotion ? nil : .smooth, value: displayedAmount)
                    Text(isOver ? "kcal in più" : "kcal rimaste")
                        .font(.steak(.title3, weight: .bold))
                    ProgressView(value: progress).tint(.white)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ring
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Calorie")
        .accessibilityValue(accessibilityValue)
    }

    private var accessibilityValue: String {
        let ratio = (consumed / goal * 100).rounded()
        let percent = goal > 0 && ratio.isFinite ? Int(min(max(ratio, 0), 999_999)) : 0
        let state = isOver ? "chilocalorie in più" : "chilocalorie rimaste"
        return "\(displayedAmount.kcalText) \(state), obiettivo \(goal.kcalText) chilocalorie, \(percent) per cento"
    }

    private var ring: some View {
        ZStack {
            Circle().stroke(.white.opacity(0.25), lineWidth: 14)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(.white, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(reduceMotion ? nil : .smooth(duration: 0.5), value: progress)

            VStack(spacing: 0) {
                Text(displayedAmount.kcalText)
                    .font(.steakNumber(size: 62, weight: .black).monospacedDigit())
                    .tracking(1)
                    .lineLimit(1)
                    .minimumScaleFactor(0.45)
                    .contentTransition(.numericText(value: displayedAmount))
                    .animation(reduceMotion ? nil : .smooth, value: displayedAmount)
                Text(isOver ? "kcal in più" : "kcal rimaste")
                    .font(.steak(.subheadline, weight: .bold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 30)
        }
        .padding(7)
    }
}

struct MacroBar: View {
    let label: String
    let value: Double
    let target: Double
    let color: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var progress: Double {
        guard value.isFinite, target.isFinite, target > 0 else { return 0 }
        return min(max(value / target, 0), 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 4) { labels }
                } else {
                    HStack { labels }
                }
            }
            .foregroundStyle(Theme.ink)

            GeometryReader { geometry in
                RoundedRectangle(cornerRadius: 4)
                    .fill(Theme.paper)
                    .overlay(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(color)
                            .frame(width: geometry.size.width * progress)
                    }
            }
            .frame(height: 10)
            .animation(reduceMotion ? nil : .smooth(duration: 0.5), value: progress)
        }
        .accessibilityElement(children: .combine)
    }

    private var labels: some View {
        Group {
            Text(label).font(.steak(.body))
            if !dynamicTypeSize.isAccessibilitySize { Spacer() }
            Text("\(value.gramsText) / \(target.gramsText) g")
                .font(.steak(.subheadline).monospacedDigit())
                .contentTransition(.numericText(value: value))
                .animation(reduceMotion ? nil : .smooth, value: value)
        }
    }
}
