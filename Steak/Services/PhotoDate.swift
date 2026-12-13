import Foundation

/// Shooting date from EXIF: DateTimeOriginal has no time zone, OffsetTimeOriginal (iOS 11+) adds one.
enum PhotoDate {
    static func parse(exifDateTimeOriginal: String, offset: String?) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        formatter.timeZone = offset.flatMap(timeZone(offset:)) ?? .current
        return formatter.date(from: exifDateTimeOriginal)
    }

    /// "+01:00" / "-05:30"; anything else is nil, so the caller falls back to the current zone.
    private static func timeZone(offset: String) -> TimeZone? {
        let parts = offset.split(separator: ":")
        guard offset.count == 6, parts.count == 2, let sign = offset.first, sign == "+" || sign == "-",
              let hours = Int(parts[0].dropFirst()), let minutes = Int(parts[1]),
              hours <= 18, minutes < 60 else { return nil }
        return TimeZone(secondsFromGMT: (sign == "-" ? -1 : 1) * (hours * 3600 + minutes * 60))
    }
}
