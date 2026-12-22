import Foundation

@main
struct PanActChecks {
    static func main() {
        precondition(PanAct.allCases.count == 8)
        for act in PanAct.allCases {
            precondition(act.pose(at: 0) == PanAct.Pose() && act.pose(at: 1) == PanAct.Pose(), "\(act) leaves the pan at rest")
            let poses = (0...400).map { act.pose(at: Float($0) / 400) }
            precondition(poses.contains { $0 != PanAct.Pose() }, "\(act) does something")
            for (a, b) in zip(poses, poses.dropFirst()) {
                let steps = [a.panTilt - b.panTilt, a.panSlide - b.panSlide, a.steakSlide - b.steakSlide, a.steakLift - b.steakLift,
                             a.squash - b.squash, a.yaw - b.yaw, remainder(a.steakSpin - b.steakSpin, 2 * .pi)]
                precondition(steps.allSatisfy { abs($0) < 0.04 }, "\(act) never jumps")
            }
            // The steak nearly fills the pan: further than this it goes through the side.
            precondition(poses.allSatisfy { abs($0.steakSlide) <= 0.1 }, "\(act) stays in the pan")
        }
        print("PanActChecks OK")
    }
}
