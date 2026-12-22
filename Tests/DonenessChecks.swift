import Foundation

@main
struct DonenessChecks {
    static func main() {
        let expected: [(Double, Doneness)] = [
            (0, .raw), (0.08, .raw), (0.081, .rare), (0.4, .rare), (0.41, .medium),
            (0.7, .medium), (0.71, .wellDone), (1, .wellDone), (1.0001, .burnt), (9, .burnt),
        ]
        for (progress, doneness) in expected {
            precondition(Doneness(progress: progress) == doneness, "\(progress)")
        }

        let levels = stride(from: 0.0, through: 3, by: 0.01).map(Doneness.cooking)
        precondition(zip(levels, levels.dropFirst()).allSatisfy { $0 <= $1 }, "eating more never uncooks the steak")
        precondition(levels.first == 0 && levels.last == 1.4)
        precondition(Doneness.cooking(progress: 1) == 1 && Doneness.cooking(progress: 1.001) > 1.03, "char only over the goal")

        precondition(Doneness.progress(consumed: 500, goal: 2000) == 0.25)
        for (consumed, goal) in [(Double.nan, 2000.0), (.infinity, 2000), (500, 0), (500, .nan), (-10, 2000)] {
            precondition(Doneness.progress(consumed: consumed, goal: goal) == 0)
        }

        for doneness in [Doneness.raw, .rare, .medium, .wellDone, .burnt] {
            precondition(Set(doneness.lines).count > 1, "a line must never have to repeat itself")
            precondition(doneness.lines.allSatisfy { $0.split(separator: "\n").count <= 2 && $0.split(separator: "\n").allSatisfy { $0.count <= 12 } }, "the bubble is small")
        }
        print("DonenessChecks OK")
    }
}
