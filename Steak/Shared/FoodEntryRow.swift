import SwiftUI

/// Diary row card: name, brand, portion and kcal. VoiceOver reads it as one sentence.
/// `badge` sits before the kcal (status marks such as "to confirm" or the AI icon).
struct FoodEntryRow<Badge: View>: View {
    let entry: FoodEntry
    private let badge: Badge

    init(entry: FoodEntry, @ViewBuilder badge: () -> Badge) {
        self.entry = entry
        self.badge = badge()
    }

    var body: some View {
        HStack(spacing: Layout.medium) {
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.name)
                    .font(.steak(.body))
                    .lineLimit(1)
                if !entry.brand.isEmpty {
                    Text(entry.brand)
                        .font(.steak(.caption))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                }
                Text(entry.portionText)
                    .font(.steak(.caption).monospacedDigit())
                    .foregroundStyle(Theme.muted)
            }
            Spacer()
            badge
            Text(entry.calories.kcalText)
                .font(.steakNumber(.headline, weight: .semibold).monospacedDigit())
            Text("kcal")
                .font(.steak(.caption2))
                .foregroundStyle(Theme.muted)
        }
        .padding(.horizontal, Layout.large)
        .padding(.vertical, Layout.medium)
        .steakPanel(radius: 16)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(entry.accessibilityDescription)
        .accessibilityHint("Tocca per modificare")
    }
}

extension FoodEntryRow where Badge == EmptyView {
    init(entry: FoodEntry) {
        self.init(entry: entry) { EmptyView() }
    }
}
