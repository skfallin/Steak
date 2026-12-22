import Foundation

@main
struct DiaryChecks {
    static func main() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Rome")!
        func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date {
            cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
        }

        let now = date(2026, 12, 13, 21, 0)
        precondition(DayNavigation.subtitle(for: date(2026, 12, 13), now: now, calendar: cal) == "Oggi, 13 dicembre")
        precondition(DayNavigation.subtitle(for: date(2026, 12, 12), now: now, calendar: cal) == "Ieri")
        precondition(DayNavigation.subtitle(for: date(2026, 12, 10), now: now, calendar: cal) == "Giovedì 10 dicembre")
        precondition(DayNavigation.subtitle(for: date(2025, 12, 13), now: now, calendar: cal) == "Sabato 13 dicembre 2025")
        let r = DayNavigation.range(of: date(2026, 3, 29, 15, 0), calendar: cal) // giorno del cambio d'ora
        precondition(r.lowerBound == date(2026, 3, 29) && r.upperBound == date(2026, 3, 30))
        precondition(DayNavigation.loggedDays([date(2026, 12, 10), date(2026, 12, 10, 21), date(2026, 3, 29, 15)], calendar: cal) == [date(2026, 12, 10), date(2026, 3, 29)])
        let afterMidnight = date(2026, 12, 14, 0, 30)
        precondition(DayNavigation.dayAfterBecomingActive(selected: date(2026, 12, 13), lastActive: date(2026, 12, 13, 23, 0), now: afterMidnight, calendar: cal) == date(2026, 12, 14))
        precondition(DayNavigation.dayAfterBecomingActive(selected: date(2026, 12, 10), lastActive: date(2026, 12, 13, 23, 0), now: afterMidnight, calendar: cal) == date(2026, 12, 10))

        let original = FoodEntry(name: "Yogurt greco", brand: "Chobani", barcode: "123", calories: 130, protein: 16, carbs: 6, fat: 3, grams: 100, servingLabel: "", mealType: .breakfast, day: date(2026, 12, 10))
        original.mealTypeRaw = "brunch" // valore sconosciuto: va conservato grezzo
        let copy = FoodEntrySnapshot(original).makeEntry()
        precondition(copy.id == original.id && copy.day == original.day && copy.createdAt == original.createdAt)
        precondition(copy.mealTypeRaw == "brunch" && copy.barcode == "123" && copy.calories == 130 && copy.fat == 3)
        precondition(original.accessibilityDescription == "Yogurt greco, Chobani, 100 grammi, 130 chilocalorie")
        precondition(FoodEntry(name: "Mela", calories: 52, protein: 0, carbs: 14, fat: 0, grams: 150, mealType: .snack).accessibilityDescription == "Mela, 150 grammi, 52 chilocalorie")

        precondition(Units.parseDecimal("0,5") == 0.5 && Units.parseDecimal(" 12 \n") == 12)
        for bad in ["", "abc", "inf", "NaN", "1e309"] { precondition(Units.parseDecimal(bad) == nil, bad) }
        for system in UnitsSystem.allCases { // the profile draft must read back as the saved value (no grouping: 1100 lb)
            for kg in [72.5, 499.0] { precondition(abs(Units.parseWeightToKg(Units.editableWeight(kg: kg, system: system), system: system)! - kg) < 0.05) }
            precondition(abs(Units.parseHeightToCm(Units.editableHeight(cm: 180, system: system), system: system)! - 180) < 0.2)
        }
        print("Diary checks passed: day subtitle, range, midnight rule, snapshot round-trip, accessibility text, decimal parsing.")
    }
}
