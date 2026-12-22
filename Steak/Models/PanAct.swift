import Foundation

/// Small things the pan does by itself when Home comes back with nothing new to cook.
enum PanAct: CaseIterable {
    case rock, slide, spin, breathe, peek, sizzle, flare, look

    /// Offsets on top of the resting pan. All zero at the start and at the end of an act.
    struct Pose: Equatable {
        var panTilt: Float = 0
        var panSlide: Float = 0
        var steakSlide: Float = 0
        var steakSpin: Float = 0
        /// Radians: one edge of the steak lifts, the other stays on the pan.
        var steakLift: Float = 0
        var squash: Float = 0
        var yaw: Float = 0
    }

    /// Seconds.
    var duration: Float {
        switch self {
        case .slide, .sizzle: 1.6
        case .rock, .peek, .flare: 1.9
        case .spin, .breathe: 2.2
        case .look: 2.8
        }
    }

    /// The pose at `t`, from 0 to 1.
    func pose(at t: Float) -> Pose {
        guard t > 0, t < 1 else { return Pose() }
        let envelope = pow(sin(t * .pi), 2) // starts and stops without a jerk
        func wave(_ cycles: Float, lag: Float = 0) -> Float { sin(t * cycles * 2 * .pi - lag) * envelope }
        return switch self {
        case .rock: Pose(panTilt: 0.19 * wave(2), steakSlide: 0.08 * wave(2, lag: 0.9))
        case .slide: Pose(panSlide: 0.2 * wave(3), steakSlide: -0.1 * wave(3, lag: 0.7))
        // A full turn is the same as none: folded to ±180° so an interrupted spin goes back the short way.
        case .spin: Pose(steakSpin: remainder(2 * .pi * Self.smooth(t, 0, 1), 2 * .pi))
        case .breathe: Pose(squash: 0.2 * wave(2))
        case .peek: Pose(steakLift: 0.34 * Self.smooth(t, 0, 0.35) * (1 - Self.smooth(t, 0.72, 0.9)))
        case .sizzle: Pose(steakSlide: 0.014 * wave(14), squash: 0.02 * wave(11))
        case .flare: Pose(panTilt: 0.02 * wave(5))
        case .look: Pose(yaw: 0.42 * wave(1))
        }
    }

    private static func smooth(_ x: Float, _ from: Float, _ to: Float) -> Float {
        let t = min(max((x - from) / (to - from), 0), 1)
        return t * t * t * (t * (t * 6 - 15) + 10)
    }
}
