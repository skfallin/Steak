import SwiftUI

/// Shows `ToastCenter.current` as a Liquid Glass capsule. The only source of toast haptics and announcements.
struct ToastOverlay: View {
    @Environment(ToastCenter.self) private var center
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if let toast = center.current {
                capsule(for: toast)
                    .id(toast.id)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.4, bounce: 0.15), value: center.current)
        .sensoryFeedback(trigger: center.current?.id) { _, id in
            guard id != nil, let style = center.current?.style else { return nil }
            return style == .success ? .success : .warning
        }
        .onChange(of: center.current?.id) {
            if let message = center.current?.message {
                AccessibilityNotification.Announcement(message).post()
            }
        }
    }

    private func capsule(for toast: Toast) -> some View {
        HStack(spacing: Layout.medium) {
            Text(toast.message)
                .font(.steak(.subheadline))
                .foregroundStyle(Theme.ink)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            if toast.hasUndo {
                Button("Annulla") { center.undo() }
                    .font(.steak(.subheadline, weight: .semibold))
                    .foregroundStyle(Color.steakTint)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
        }
        .padding(.leading, Layout.xLarge)
        .padding(.trailing, toast.hasUndo ? Layout.medium : Layout.xLarge)
        .frame(minHeight: 48)
        .glassEffect(.regular, in: .capsule)
        .padding(.horizontal, Layout.large)
        .accessibilityElement(children: .contain)
    }
}
