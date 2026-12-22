import SwiftUI

/// What the steak says, as an old superhero comic would letter it: angular balloon, lightning tail, hard shadow.
struct SteakBubble: View {
    let text: String
    /// Spiky, for shouting.
    let isBurst: Bool

    /// Tip of the tail in the bubble's own space.
    nonisolated static let tip = UnitPoint(x: 0.84, y: 1)

    fileprivate static let ink = Color(red: 0.25, green: 0.055, blue: 0.075)

    var body: some View {
        let shape = BubbleShape(isBurst: isBurst)
        Text(text.uppercased())
            .font(.custom("ChalkboardSE-Bold", size: 16, relativeTo: .subheadline))
            .multilineTextAlignment(.center)
            .lineSpacing(-3)
            .fixedSize()
            .foregroundStyle(Self.ink)
            .padding(.horizontal, isBurst ? 26 : 19)
            .padding(.vertical, isBurst ? 17 : 9)
            .frame(minWidth: 96)
            .padding(.bottom, BubbleShape.tail)
            .background {
                shape.fill(Self.ink).offset(x: 3, y: 3)
                shape.fill(isBurst ? Color(red: 1, green: 0.82, blue: 0.36) : Color(red: 1, green: 0.96, blue: 0.89))
                shape.stroke(Self.ink, style: StrokeStyle(lineWidth: 2.5, lineJoin: .miter))
            }
    }
}

/// The sound of a finger on hot metal, in the same comic hand.
struct SizzleMark: View {
    var body: some View {
        Text("TSSS!")
            .font(.custom("ChalkboardSE-Bold", fixedSize: 15))
            .foregroundStyle(SteakBubble.ink)
            .frame(width: 88, height: 60)
            .background {
                Spikes().fill(SteakBubble.ink).offset(x: 2, y: 2)
                Spikes().fill(Color(red: 1, green: 0.55, blue: 0.2))
                Spikes().stroke(SteakBubble.ink, style: StrokeStyle(lineWidth: 2.5, lineJoin: .miter))
            }
            .rotationEffect(.degrees(-8))
    }
}

private struct Spikes: Shape {
    func path(in rect: CGRect) -> Path {
        let count = 22
        var path = Path()
        path.addLines((0..<count).map { i in
            let angle = Double(i) / Double(count) * 2 * .pi
            let reach = i.isMultiple(of: 2) ? (i.isMultiple(of: 4) ? 1 : 0.88) : 0.68
            return CGPoint(x: rect.midX + rect.width / 2 * reach * cos(angle), y: rect.midY + rect.height / 2 * reach * sin(angle))
        })
        path.closeSubpath()
        return path
    }
}

private struct BubbleShape: Shape {
    static let tail: CGFloat = 44
    let isBurst: Bool

    func path(in rect: CGRect) -> Path {
        let body = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height - Self.tail)
        let tip = CGPoint(x: rect.minX + rect.width * (1 - SteakBubble.tip.x), y: rect.maxY)
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: body.minX + body.width * x, y: body.minY + body.height * y) }
        func bolt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: tip.x + x, y: tip.y - y) }
        // Down the right side of the lightning to the tip, and back up the left one.
        let neck: CGFloat = isBurst ? 51 : Self.tail
        let lightning = [bolt(30, neck), bolt(12, 27), bolt(21, 21), tip, bolt(-1, 16), bolt(-13, 23), bolt(8, neck)]
        var path = Path()
        if isBurst {
            path.addLines([
                at(0.02, 0.10), at(0.20, 0.17), at(0.27, -0.06), at(0.41, 0.12), at(0.55, -0.12), at(0.64, 0.12), at(0.84, -0.04),
                at(0.84, 0.21), at(1.02, 0.24), at(0.92, 0.47), at(1.03, 0.70), at(0.86, 0.75), at(0.87, 1.02), at(0.68, 0.87),
                at(0.55, 1.06), at(0.44, 0.88),
            ] + lightning + [at(0.22, 0.86), at(0.04, 0.95), at(0.10, 0.68), at(-0.03, 0.47), at(0.09, 0.34)])
        } else {
            path.move(to: at(0.09, 0.05))
            path.addQuadCurve(to: at(0.90, 0.03), control: at(0.5, -0.07))
            ([at(1, 0.38), at(0.95, 0.47), at(0.89, 0.97)] + lightning + [at(0.07, 0.96), at(0, 0.55)]).forEach { path.addLine(to: $0) }
        }
        path.closeSubpath()
        // Drawn leaning right, shown leaning left: the pan's handle is on the right and must stay in reach.
        return path.applying(CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: rect.minX + rect.maxX, ty: 0))
    }
}
