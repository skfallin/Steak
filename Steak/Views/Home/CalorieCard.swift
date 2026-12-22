import SwiftUI

/// Home's hero: what is left of the goal, with a steak that cooks as the day's calories add up.
struct CalorieCard: View {
    let consumed: Double
    let goal: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.scenePhase) private var scenePhase
    @State private var scene = SteakPanScene()
    @State private var isOnScreen = false
    @State private var isScrolledIn = true
    @ScaledMetric(relativeTo: .largeTitle) private var largeNumberSize: CGFloat = 62

    private typealias Metrics = SteakPanScene.Metrics

    /// Last value the pan has served: what is drawn. VoiceOver reads the real one.
    private var served: Double {
        let value = scene.served // always read, so the change is observed
        return scene.hasValue ? value : consumed // or a new day would count up from zero
    }
    private var progress: Double { Doneness.progress(consumed: served, goal: goal) }

    private static func isOver(_ consumed: Double, _ goal: Double) -> Bool {
        consumed.isFinite && goal.isFinite && consumed > goal
    }

    private static func difference(_ consumed: Double, _ goal: Double) -> Double {
        guard consumed.isFinite, goal.isFinite else { return 0 }
        return abs((goal - consumed).rounded())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Layout.medium) {
            hero
            ProgressTrack(progress: progress)
            totals
        }
        .animation(reduceMotion ? nil : .smooth, value: served)
        .foregroundStyle(.white)
        .padding(Layout.xLarge)
        .padding(.top, 118)
        .steakPanel(fill: .steakAccent, radius: 28, raised: true)
        .overlay(alignment: .top) { pan }
        .overlay(alignment: .topLeading) { addedLabel }
        .overlay(alignment: .top) { bubble }
        .padding(.top, 34) // the pan stands out of the card
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Calorie")
        .accessibilityValue(accessibilityValue)
        .onAppear {
            update()
            isOnScreen = true
        }
        .onDisappear { isOnScreen = false }
        .onScrollVisibilityChange(threshold: 0.5) { isScrolledIn = $0 }
        .onChange(of: isOnScreen && isScrolledIn && scenePhase == .active) { _, visible in scene.isVisible = visible }
        .onChange(of: consumed) { update() }
        .onChange(of: goal) { update() }
        .onChange(of: reduceMotion) { update() }
    }

    private func update() {
        scene.set(consumed: consumed.isFinite ? consumed : 0, goal: goal, reduceMotion: reduceMotion)
    }

    private var accessibilityValue: String {
        let progress = Doneness.progress(consumed: consumed, goal: goal)
        let percent = Int(min((progress * 100).rounded(), 999_999))
        let state = Self.isOver(consumed, goal) ? "chilocalorie in più" : "chilocalorie rimaste"
        return "\(Self.difference(consumed, goal).kcalText) \(state), assunte \(consumed.kcalText), obiettivo \(goal.kcalText) chilocalorie, \(percent) per cento, bistecca \(Doneness(progress: progress).rawValue.lowercased())"
    }

    // MARK: - Pan

    private var pan: some View {
        SteakPanCanvas(scene: scene)
            .frame(height: Metrics.headroom + Metrics.depth)
            .padding(.horizontal, -Metrics.bleed)
            .offset(y: -Metrics.headroom)
            .allowsHitTesting(false)
            .overlay(alignment: .top) {
                Color.clear
                    .frame(width: Metrics.unit * 2.9, height: Metrics.unit * 2.2)
                    .contentShape(.ellipse)
                    .onTapGesture { scene.hop() }
                    .gesture(PanTurnGesture(scene: scene))
                    .offset(y: Metrics.centerTop - Metrics.unit * 1.1)
            }
    }

    @ViewBuilder private var addedLabel: some View {
        ZStack {
            if let adding = scene.adding {
                Text("+\(adding.kcalText)")
                    .font(.steakNumber(.title3, weight: .black).monospacedDigit())
                    .foregroundStyle(Color(red: 0.25, green: 0.055, blue: 0.075))
                    .padding(.horizontal, Layout.medium)
                    .padding(.vertical, Layout.xSmall)
                    .background(Color(red: 1, green: 0.96, blue: 0.89), in: .capsule)
                    .overlay { Capsule().strokeBorder(Color(red: 0.25, green: 0.055, blue: 0.075), lineWidth: 2) }
                    .rotationEffect(.degrees(-6))
                    .transition(.scale(scale: 0.7).combined(with: .opacity).combined(with: .offset(y: 14)))
            }
        }
        .animation(.spring(duration: 0.3, bounce: 0.3), value: scene.adding)
        .padding(Layout.large)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .allowsHitTesting(false)
    }

    /// The tip of the tail is what gets placed: on the steak, right of its center. The words grow up and to the right.
    private var bubble: some View {
        ZStack {
            if let line = scene.line {
                SteakBubble(text: line, isBurst: Doneness(progress: progress) == .burnt)
                    .id(line)
                    .transition(reduceMotion ? .opacity : .asymmetric(
                        insertion: .scale(scale: 0.7, anchor: SteakBubble.tip).combined(with: .opacity),
                        removal: .scale(scale: 0.92, anchor: SteakBubble.tip).combined(with: .opacity).animation(.easeOut(duration: 0.15))
                    ))
            }
        }
        .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.35, bounce: 0.35), value: scene.line)
        .alignmentGuide(HorizontalAlignment.center) { $0.width * SteakBubble.tip.x - 44 }
        .alignmentGuide(.top) { $0.height - 38 }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .allowsHitTesting(false)
        .task(id: scene.line) {
            guard scene.line != nil, (try? await Task.sleep(for: .seconds(6))) != nil else { return }
            scene.hush()
        }
    }

    // MARK: - Numbers

    @ViewBuilder private var hero: some View {
        let amount = Self.difference(served, goal)
        let unit = Self.isOver(served, goal) ? "kcal in più" : "kcal rimaste"
        let doneness = Doneness(progress: progress).rawValue
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: Layout.xSmall) {
                Text(amount.kcalText)
                    .font(.steakNumber(size: largeNumberSize, weight: .black).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.45)
                    .contentTransition(.numericText(value: amount))
                Text(unit).font(.steak(.title3, weight: .bold)).animation(nil, value: unit)
                Text(doneness).font(.steak(.title3)).animation(nil, value: doneness)
            }
        } else {
            HStack(alignment: .lastTextBaseline) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(amount.kcalText)
                        .font(.steakNumber(size: 62, weight: .black).monospacedDigit())
                        .lineLimit(1)
                        .minimumScaleFactor(0.45)
                        .contentTransition(.numericText(value: amount))
                        .fixedSize(horizontal: false, vertical: true) // or the row height shrinks it at random
                        .padding(.leading, -3) // optical: the big digits have side bearing
                    Text(unit).font(.steak(.subheadline, weight: .bold)).animation(nil, value: unit)
                }
                .layoutPriority(1)
                Spacer()
                Text(doneness)
                    .font(.steak(.subheadline, weight: .medium))
                    .animation(nil, value: doneness)
            }
        }
    }

    private var totals: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Layout.small))
            : AnyLayout(HStackLayout())
        return layout {
            total("Assunte", served)
            if !dynamicTypeSize.isAccessibilitySize { Spacer() }
            total("Obiettivo", goal)
        }
    }

    private func total(_ label: String, _ value: Double) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(label).font(.steak(.subheadline))
            Text(value.kcalText)
                .font(.steakNumber(.headline).monospacedDigit())
                .contentTransition(.numericText(value: value))
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
}

/// The white bar on the red card.
private struct ProgressTrack: View {
    let progress: Double

    var body: some View {
        Capsule()
            .fill(.white.opacity(0.25))
            .overlay {
                GeometryReader { geometry in
                    Capsule().fill(.white)
                        .frame(width: geometry.size.width)
                        .offset(x: geometry.size.width * (min(progress, 1) - 1))
                }
            }
            .clipShape(.capsule)
            .frame(height: 11)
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
