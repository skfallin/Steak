import Foundation

/// Hand tosses in a row. From the third one the card counts them, and some of them earn a title.
struct PanStreak {
    /// Seconds after a landing to throw again.
    static let window: Float = 2.5
    private static let firstShown = 3
    private static let titles = [
        3: "Tripla!", 5: "Rampage!", 8: "Going\ninsane!", 12: "On\nfire!", 16: "Godlike!", 20: "Leggenda\nvivente!",
    ]

    private(set) var count = 0
    private var left: Float = 0

    /// What the card shows.
    var shown: Int? { count >= Self.firstShown ? count : nil }
    /// From Rampage on, the flames stay up.
    var isHot: Bool { count >= 5 }
    /// Earned by the latest toss. After the last title, one more every ten.
    var title: String? { Self.titles[count] ?? (count > 20 && count.isMultiple(of: 10) ? "\(count)!\nE basta!" : nil) }

    mutating func land() {
        count += 1
        left = Self.window
    }

    /// Only while the steak is in the pan: a flight never costs time.
    mutating func wait(_ dt: Float) {
        guard count > 0 else { return }
        left -= dt
        if left <= 0 { self = PanStreak() }
    }
}
