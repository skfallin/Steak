import SwiftUI

/// A toggleable pill: filled with a checkmark when on. Its text wraps at large sizes instead of truncating.
struct SelectableChip: View {
    let title: String
    var spoken: String?
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label {
                Text(title)
            } icon: {
                if isOn { Image(systemName: "checkmark") }
            }
            .labelStyle(ChipLabelStyle())
            .font(.steak(.subheadline, weight: .medium))
            .foregroundStyle(isOn ? Color.white : Theme.ink)
            .padding(.horizontal, Layout.medium)
            .padding(.vertical, Layout.small)
            .frame(minHeight: 44)
            // Pill at one line; a fixed radius keeps a wrapped chip from turning into an oval.
            .background(isOn ? Color.steakAccent : Theme.paper, in: .rect(cornerRadius: 22))
            .overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(isOn ? Color.clear : Theme.outline, lineWidth: 1) }
            .contentShape(.rect(cornerRadius: 22))
        }
        .buttonStyle(PressableRowStyle())
        .accessibilityLabel(spoken ?? title)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

private struct ChipLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: Layout.xSmall) {
            configuration.icon
                .font(.caption.weight(.bold))
                .accessibilityHidden(true)
            configuration.title
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Left-aligned rows that wrap; a child wider than the row gets the full width and wraps its text.
struct FlowLayout: SwiftUI.Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(width: proposal.width ?? .infinity, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let frames = arrange(width: bounds.width, subviews: subviews).frames
        for (subview, frame) in zip(subviews, frames) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size)
            )
        }
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> (size: CGSize, frames: [CGRect]) {
        var frames: [CGRect] = []
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxX: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: width, height: nil))
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            maxX = max(maxX, x - spacing)
        }
        return (CGSize(width: maxX, height: y + rowHeight), frames)
    }
}
