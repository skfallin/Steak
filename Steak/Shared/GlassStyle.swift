import SwiftUI
import UIKit

enum Layout {
    static let xSmall: CGFloat = 4
    static let small: CGFloat = 8
    static let medium: CGFloat = 12
    static let large: CGFloat = 16
    static let xLarge: CGFloat = 20
    static let xxLarge: CGFloat = 24
    static let section: CGFloat = 32
    static let smallCornerRadius: CGFloat = 16
    static let mediumCornerRadius: CGFloat = 20
    static let largeCornerRadius: CGFloat = 28
    static let heroCornerRadius: CGFloat = 32
    /// Extra bottom safe area so a focused row scrolls clear of the floating keyboard "Fine" button.
    static let keyboardToolbarClearance: CGFloat = 56
}

struct AtmosphericBackground: View {
    var body: some View {
        Theme.paper.ignoresSafeArea()
    }
}

struct Theme {
    static let paper = adaptive(
        light: UIColor(red: 1, green: 0.96, blue: 0.89, alpha: 1),
        dark: UIColor(red: 0.10, green: 0.055, blue: 0.065, alpha: 1)
    )
    static let surface = adaptive(
        light: .white,
        dark: UIColor(red: 0.17, green: 0.105, blue: 0.12, alpha: 1)
    )
    static let ink = adaptive(
        light: UIColor(red: 0.25, green: 0.055, blue: 0.075, alpha: 1),
        dark: UIColor(red: 1, green: 0.96, blue: 0.89, alpha: 1)
    )
    static let muted = adaptive(
        light: UIColor(red: 0.46, green: 0.29, blue: 0.28, alpha: 1),
        dark: UIColor(red: 0.81, green: 0.67, blue: 0.65, alpha: 1)
    )
    static let blush = adaptive(
        light: UIColor(red: 1, green: 0.83, blue: 0.80, alpha: 1),
        dark: UIColor(red: 0.28, green: 0.12, blue: 0.15, alpha: 1)
    )
    static let outline = adaptive(
        light: UIColor(red: 0.25, green: 0.055, blue: 0.075, alpha: 1),
        dark: UIColor(red: 0.58, green: 0.37, blue: 0.38, alpha: 1)
    )
    static let shadow = adaptive(
        light: UIColor(red: 0.25, green: 0.055, blue: 0.075, alpha: 1),
        dark: UIColor(red: 0.035, green: 0.015, blue: 0.02, alpha: 1)
    )
    static let proteinColor = Color.steakTint
    static let carbsColor = ink
    static let fatColor = adaptive(
        light: UIColor(red: 0.66, green: 0.31, blue: 0.25, alpha: 1),
        dark: UIColor(red: 0.94, green: 0.62, blue: 0.49, alpha: 1)
    )

    static func adaptive(light: UIColor, dark: UIColor) -> Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }
}

extension Color {
    static let steakAccent = Color(red: 0.80, green: 0.105, blue: 0.17)
    static let steakTint = Theme.adaptive(
        light: UIColor(red: 0.80, green: 0.105, blue: 0.17, alpha: 1),
        dark: UIColor(red: 1, green: 0.43, blue: 0.46, alpha: 1)
    )
}

extension View {
    /// Flat panels read by fill alone; the outline is kept for raised, sticker-like elements.
    func steakPanel(
        fill: Color = Theme.surface, radius: CGFloat = 24, outlined: Bool = false, raised: Bool = false
    ) -> some View {
        background(fill, in: RoundedRectangle(cornerRadius: radius))
            .overlay {
                if outlined || raised {
                    RoundedRectangle(cornerRadius: radius)
                        .strokeBorder(Theme.outline, lineWidth: 2)
                }
            }
            .background {
                if raised {
                    RoundedRectangle(cornerRadius: radius)
                        .fill(Theme.shadow)
                        .offset(x: 0, y: 5)
                }
            }
    }

    /// Text bar buttons stay at the default size, like UIKit bar items, so an inline title keeps room at
    /// accessibility sizes; a long press shows the large content viewer instead.
    func navBarButtonTextSize() -> some View {
        dynamicTypeSize(...DynamicTypeSize.large)
            .accessibilityShowsLargeContentViewer()
    }

    func steakForm() -> some View {
        scrollContentBackground(.hidden)
            .background(Theme.paper)
            .tint(.steakTint)
    }
}

struct SteakButtonStyle: ButtonStyle {
    var prominent = true
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.steak(.headline))
            .padding(.horizontal, 18)
            .frame(minHeight: 48)
            .foregroundStyle(prominent ? Color.white : Theme.ink)
            .steakPanel(fill: prominent ? .steakAccent : Theme.surface, radius: 16, outlined: true, raised: !configuration.isPressed)
            .offset(y: configuration.isPressed ? 3 : 0)
            .opacity(isEnabled ? 1 : 0.45)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
            // On touch-down, with the panel sinking. PressableRowStyle has none: it would buzz on every list scroll.
            .sensoryFeedback(trigger: configuration.isPressed) { _, pressed in pressed ? .impact(weight: .light) : nil }
    }
}

/// Press feedback for a tappable row or card, including List rows drawn as cards on a clear row background,
/// where the opaque card hides the system highlight.
struct PressableRowStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.6 : 1)
            .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: configuration.isPressed)
    }
}

struct SteakIllustration: View {
    var body: some View {
        Image(decorative: "SteakIllustration")
            .renderingMode(.original)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .accessibilityHidden(true)
    }
}

/// Outside a Form, puts the label above the value at accessibility sizes so neither is squeezed into a narrow column.
/// Respects `.labelsHidden()`. Inside a Form leave the system style, which already stacks.
struct StackedAtAccessibilitySizesStyle: LabeledContentStyle {
    func makeBody(configuration: Configuration) -> some View {
        Stacked(configuration: configuration)
    }

    private struct Stacked: View {
        let configuration: LabeledContentStyleConfiguration
        @Environment(\.dynamicTypeSize) private var dynamicTypeSize
        @Environment(\.labelsVisibility) private var labelsVisibility

        var body: some View {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Layout.xSmall) {
                    if labelsVisibility != .hidden { configuration.label }
                    configuration.content
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                LabeledContent(configuration)
            }
        }
    }
}

extension LabeledContentStyle where Self == StackedAtAccessibilitySizesStyle {
    static var stackedAtAccessibilitySizes: Self { .init() }
}

/// Puts the switch under its label at accessibility sizes, so a long word is not broken mid-word
/// in the column the switch leaves.
struct StackedToggleAtAccessibilitySizesStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Stacked(configuration: configuration)
    }

    private struct Stacked: View {
        let configuration: ToggleStyleConfiguration
        @Environment(\.dynamicTypeSize) private var dynamicTypeSize

        var body: some View {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Layout.small) {
                    configuration.label
                        .accessibilityHidden(true) // the switch below carries the same label
                    Toggle(isOn: configuration.$isOn) { configuration.label }
                        .labelsHidden()
                        .toggleStyle(.switch)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Toggle(configuration)
                    .toggleStyle(.switch)
            }
        }
    }
}

extension ToggleStyle where Self == StackedToggleAtAccessibilitySizesStyle {
    static var stackedAtAccessibilitySizes: Self { .init() }
}
