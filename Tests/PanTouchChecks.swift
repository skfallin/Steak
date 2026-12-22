import Foundation

@main
struct PanTouchChecks {
    static func main() {
        // Points measured on the drawn pan, 72 pt per unit.
        func touch(_ x: Float, _ y: Float, yaw: Float = 0) -> PanTouch? { PanTouch(at: SIMD2(x, y) / 72, yaw: yaw, pitch: 0.86) }
        precondition(touch(0, 10) == .steak && touch(-50, 5) == .steak)
        precondition(touch(125, 68) == .handle && touch(140, 80) == .handle)
        precondition(touch(-97, 8) == .metal && touch(0, -72) == .metal && touch(98, -5) == .metal)
        precondition(touch(-150, 0) == nil && touch(0, 130) == nil && touch(150, -40) == nil)
        for yaw: Float in [-1, -0.4, 0.4, 1] {
            let line = PanTouch.handleLine(yaw: yaw, pitch: 0.86)
            precondition(PanTouch(at: (line.from + line.to) / 2, yaw: yaw, pitch: 0.86) == .handle, "the handle turns with the pan")
        }

        precondition(abs(PanTouch.follow(SIMD2(5, 8)).y - 8) < 0.2, "glued to the finger")
        let far = PanTouch.follow(SIMD2(-900, -900))
        precondition(far.x >= -34 && far.y >= -18, "never leaves the canvas")

        /// Heights at 60 Hz, then a release.
        func throwing(_ heights: [Float], releasing: Bool = true) -> [Float] {
            var flick = PanFlick()
            var speeds = heights.enumerated().compactMap { flick.move(to: $1, at: Double($0) / 60) }
            if releasing, let speed = flick.release() { speeds.append(speed) }
            return speeds
        }
        let up = (0...8).map { Float($0) * 18 } // 1080 pt/s
        precondition(throwing(up).count == 1, "flick and let go")
        precondition(throwing(up + Array(repeating: 144, count: 20), releasing: false).count == 1, "flick and keep holding")
        precondition(throwing(up + Array(repeating: 144, count: 20)).count == 1, "never twice")
        precondition(throwing(up + up.reversed() + up + up.reversed()).count == 2, "again without letting go")
        precondition(throwing((0...60).map { Float($0) * 4 }).isEmpty, "a slow lift keeps the steak in")
        precondition(throwing(up.map { -$0 }).isEmpty, "so does pulling down")
        precondition(throwing((0...8).map { Float($0) * 40 }).allSatisfy { $0 > PanFlick.bigSpeed })

        for lines in [PanTouch.burnLines, PanTouch.flipLines, PanTouch.bigFlipLines] {
            precondition(Set(lines).count > 1)
            precondition(lines.allSatisfy { $0.split(separator: "\n").count <= 2 && $0.split(separator: "\n").allSatisfy { $0.count <= 12 } }, "the bubble is small")
        }
        print("PanTouchChecks OK")
    }
}
