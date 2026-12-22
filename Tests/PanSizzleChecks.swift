import Foundation

@main
struct PanSizzleChecks {
    static func main() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        precondition(PanSizzle.isDue(last: nil, now: now), "first launch")
        precondition(!PanSizzle.isDue(last: now, now: now), "just heard")
        precondition(!PanSizzle.isDue(last: now - PanSizzle.interval + 1, now: now), "too soon")
        precondition(PanSizzle.isDue(last: now - PanSizzle.interval, now: now), "next meal")
        precondition(PanSizzle.isDue(last: now + 60, now: now), "clock moved back")
        print("PanSizzleChecks OK")
    }
}
