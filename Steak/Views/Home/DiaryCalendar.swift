import SwiftData
import SwiftUI

/// The system calendar, with a dot under the days that have something in the diary.
struct DiaryCalendar: View {
    let selectedDay: Date
    let onPick: (Date) -> Void

    @Query(DiaryCalendar.daysOnly) private var entries: [FoodEntry]

    private static var daysOnly: FetchDescriptor<FoodEntry> {
        var descriptor = FetchDescriptor<FoodEntry>()
        descriptor.propertiesToFetch = [\.day]
        return descriptor
    }

    var body: some View {
        MarkedCalendar(
            selectedDay: selectedDay,
            loggedDays: DayNavigation.loggedDays(entries.map(\.day)),
            onPick: onPick
        )
        .padding(.bottom, -8) // the bare calendar has 8 pt more margin than `DatePicker`
    }
}

/// `DatePicker` cannot mark days. `UICalendarView` is the same calendar, but its own decorations make every
/// row taller, so they stay off (the look is identical to the picker) and the dots are drawn on the month page.
private struct MarkedCalendar: UIViewRepresentable {
    let selectedDay: Date
    let loggedDays: Set<Date>
    let onPick: (Date) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UICalendarView {
        let view = UICalendarView()
        view.calendar = .current
        view.locale = Locale(identifier: "it_IT")
        view.tintColor = UIColor(Color.steakTint)
        view.wantsDateDecorations = false
        view.availableDateRange = DateInterval(start: .distantPast, end: .now)
        view.delegate = context.coordinator
        let selection = UICalendarSelectionSingleDate(delegate: context.coordinator)
        selection.selectedDate = Self.components(of: selectedDay)
        view.selectionBehavior = selection
        return view
    }

    func updateUIView(_ view: UICalendarView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.scheduleMarks(in: view)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UICalendarView, context: Context) -> CGSize? {
        uiView.systemLayoutSizeFitting(
            CGSize(width: 288, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        )
    }

    static func components(of day: Date) -> DateComponents {
        Calendar.current.dateComponents([.calendar, .era, .year, .month, .day], from: day)
    }

    final class Coordinator: NSObject, UICalendarViewDelegate, UICalendarSelectionSingleDateDelegate {
        var parent: MarkedCalendar
        private var dots: [UIView] = []
        private var scrolling: NSKeyValueObservation?
        private var isScheduled = false

        init(_ parent: MarkedCalendar) { self.parent = parent }

        // MARK: Marks

        /// Next runloop turn: by then the page, its cells and `visibleDateComponents` agree.
        func scheduleMarks(in calendarView: UICalendarView) {
            guard !isScheduled else { return }
            isScheduled = true
            DispatchQueue.main.async { [weak self, weak calendarView] in
                self?.isScheduled = false
                if let calendarView { self?.mark(calendarView) }
            }
        }

        // shortcut: finds the days through the calendar's collection view, which is not documented; if an iOS
        // update changes it the dots disappear and the calendar still works. Move to a public hook when one exists.
        private func mark(_ calendarView: UICalendarView) {
            guard let pages = Self.first(UICollectionView.self, in: calendarView), pages.bounds.width > 0 else { return }
            if scrolling == nil {
                scrolling = pages.observe(\.contentOffset) { [weak self, weak calendarView] _, _ in
                    MainActor.assumeIsolated {
                        if let calendarView { self?.scheduleMarks(in: calendarView) }
                    }
                }
            }
            // Between two months the dots already drawn scroll away with their page.
            let page = pages.contentOffset.x / pages.bounds.width
            guard abs(page - page.rounded()) < 0.01 else { return }
            pages.layoutIfNeeded()

            dots.forEach { $0.removeFromSuperview() }
            dots = []
            var month = calendarView.visibleDateComponents
            for cell in pages.visibleCells where pages.bounds.contains(cell.center) {
                guard let label = Self.first(UILabel.self, in: cell), let day = Int(label.text ?? "") else { continue }
                month.day = day
                guard let date = Calendar.current.date(from: month) else { continue }
                let isLogged = parent.loggedDays.contains(Calendar.current.startOfDay(for: date))
                // The block: the calendar's cells ignore a plain `accessibilityValue`.
                cell.accessibilityValueBlock = isLogged ? { "Calorie registrate" } : nil
                guard isLogged else { continue }
                let dot = UIView(frame: CGRect(x: 0, y: 0, width: 5, height: 5))
                dot.center = CGPoint(x: cell.center.x, y: cell.center.y + 14)
                dot.layer.cornerRadius = 2.5
                dot.layer.zPosition = 1
                dot.isUserInteractionEnabled = false
                // Only today gets the full red circle when selected; other days get a pale one.
                let isOnRed = Calendar.current.isDateInToday(date) && Calendar.current.isDate(date, inSameDayAs: parent.selectedDay)
                dot.backgroundColor = isOnRed ? .white : UIColor(Color.steakTint)
                pages.addSubview(dot)
                dots.append(dot)
            }
        }

        private static func first<V: UIView>(_ type: V.Type, in view: UIView) -> V? {
            for child in view.subviews {
                if let match = child as? V ?? first(type, in: child) { return match }
            }
            return nil
        }

        // MARK: Delegates

        func calendarView(_ calendarView: UICalendarView, decorationFor dateComponents: DateComponents) -> UICalendarView.Decoration? { nil }

        func calendarView(_ calendarView: UICalendarView, didChangeVisibleDateComponentsFrom previous: DateComponents) {
            scheduleMarks(in: calendarView)
        }

        func dateSelection(_ selection: UICalendarSelectionSingleDate, didSelectDate dateComponents: DateComponents?) {
            guard let dateComponents, let date = Calendar.current.date(from: dateComponents) else {
                // Tapping the selected day clears it: the diary always shows one day.
                selection.selectedDate = MarkedCalendar.components(of: parent.selectedDay)
                return
            }
            parent.onPick(date)
        }
    }
}
