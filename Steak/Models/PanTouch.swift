import Foundation

/// What a finger finds on the Home pan. Points are in shader units from the pan's center, y up, as drawn by SteakPan.metal.
enum PanTouch {
    case handle, steak, metal

    /// The middle of the handle, along its length: distance from the pan's center and height.
    private static let handleEnds: [SIMD2<Float>] = [SIMD2(1.6, 0.25), SIMD2(2.2, 0.4)]
    /// Half of a 48 pt wide touch area.
    private static let handleReach: Float = 0.33

    init?(at point: SIMD2<Float>, yaw: Float, pitch: Float) {
        let ends = Self.handleLine(yaw: yaw, pitch: pitch)
        let along = ends.to - ends.from, offset = point - ends.from
        let t = min(max((offset * along).sum() / (along * along).sum(), 0), 1)
        let gap = offset - along * t
        if (gap * gap).sum() < Self.handleReach * Self.handleReach {
            self = .handle
            return
        }
        /// Where the finger meets a horizontal plane.
        func ground(_ height: Float) -> SIMD2<Float> {
            let depth = (cos(pitch) * height - point.y) / sin(pitch)
            return SIMD2(cos(yaw) * point.x + sin(yaw) * depth, cos(yaw) * depth - sin(yaw) * point.x)
        }
        let steak = ground(0.35) / SIMD2(1.05, 0.85), pan = ground(0.2) / 1.6
        if (steak * steak).sum() < 1 { self = .steak } else if (pan * pan).sum() < 1 { self = .metal } else { return nil }
    }

    static func handleLine(yaw: Float, pitch: Float) -> (from: SIMD2<Float>, to: SIMD2<Float>) {
        let ends = handleEnds.map { end in
            let x = 0.866 * end.x, z = -0.5 * end.x
            return SIMD2(cos(yaw) * x - sin(yaw) * z, cos(pitch) * end.y - sin(pitch) * (sin(yaw) * x + cos(yaw) * z))
        }
        return (ends[0], ends[1])
    }

    /// How far the held pan follows the finger, in points with y up: glued to it at first, then it resists.
    static func follow(_ finger: SIMD2<Float>) -> SIMD2<Float> {
        func soft(_ value: Float, _ limit: Float) -> Float { limit * tanh(value / limit) }
        return SIMD2(soft(finger.x, 34), soft(finger.y, finger.y > 0 ? 62 : 18))
    }

    // MARK: What the steak says, at most two short lines like `Doneness.lines`

    static let burnLines = ["Usa il\nmanico!", "Scotta,\neh?", "Giù le\nmani!", "Ahia!\nAnche tu?"]
    static let flipLines = ["Oplà!", "Olééé!", "Che volo!", "Ancora!\nAncora!"]
    static let bigFlipLines = ["Wooo…\nooohooo!", "Doppio\ncarpiato!", "Mi gira\nla testa!"]
}

/// Tells a flick of the pan from a slow lift. The steak leaves when the hand slows down, as in a real pan: no need to let go.
struct PanFlick {
    static let minimumSpeed: Float = 550
    static let bigSpeed: Float = 1700

    private(set) var speed: Float = 0
    private var peak: Float = 0
    private var isArmed = true
    private var last: (height: Float, time: Double)?

    /// Finger height in points, y up. Returns the peak speed, in points per second, at the moment the steak leaves.
    mutating func move(to height: Float, at time: Double) -> Float? {
        guard let last else {
            last = (height, time)
            return nil
        }
        let dt = Float(time - last.time)
        guard dt > 0.001 else { return nil }
        self.last = (height, time)
        speed += ((height - last.height) / dt - speed) * (1 - exp(-dt / 0.03))
        if speed < Self.minimumSpeed / 2 { isArmed = true }
        guard isArmed || peak > 0 else { return nil }
        peak = max(peak, speed)
        return speed < peak * 0.6 ? leave() : nil
    }

    /// The finger left the handle: a fast hand throws the steak at once.
    mutating func release() -> Float? { leave() }

    private mutating func leave() -> Float? {
        defer { peak = 0 }
        guard peak > Self.minimumSpeed, isArmed else { return nil }
        isArmed = false
        return peak
    }
}
