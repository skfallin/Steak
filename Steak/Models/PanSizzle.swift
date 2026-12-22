import Foundation

/// The pan sizzles by itself about once per meal, not at every visit to Home.
enum PanSizzle {
    static let interval: TimeInterval = 4 * 60 * 60

    /// A date in the future means the clock was moved back: waiting for it could take forever.
    static func isDue(last: Date?, now: Date) -> Bool {
        guard let last, last <= now else { return true }
        return now.timeIntervalSince(last) >= interval
    }
}
