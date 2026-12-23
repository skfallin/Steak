import Foundation

@main
struct PanStreakChecks {
    static func main() {
        var streak = PanStreak()
        var titles: [Int: String] = [:]
        for toss in 1...40 {
            streak.wait(PanStreak.window * 0.9)
            streak.land()
            precondition(streak.count == toss, "in time: it goes on")
            precondition(streak.shown == (toss < 3 ? nil : toss), "one or two tosses are not a streak")
            titles[toss] = streak.title
        }
        precondition(titles.keys.sorted() == [3, 5, 8, 12, 16, 20, 30, 40])
        precondition(Set(titles.values).count == titles.count)
        precondition(titles.values.allSatisfy { $0.split(separator: "\n").count <= 2 && $0.split(separator: "\n").allSatisfy { $0.count <= 8 } }, "a wider burst leaves the screen")

        streak.wait(PanStreak.window)
        precondition(streak.count == 0 && streak.shown == nil && streak.title == nil && !streak.isHot, "too late: it starts over")
        streak.land()
        precondition(streak.count == 1)
        print("PanStreakChecks OK")
    }
}
