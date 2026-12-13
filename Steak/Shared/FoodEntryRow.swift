import SwiftUI

/// Diary row card: name, brand, portion and kcal. VoiceOver reads it as one sentence.
/// `badge` sits before the kcal (status marks such as "to confirm" or the AI icon).
struct FoodEntryRow<Badge: View>: View {
    let entry: FoodEntry
    private let badge: Badge

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(entry: FoodEntry, @ViewBuilder badge: () -> Badge) {
        self.entry = entry
        self.badge = badge()
    }

    var body: some View {
        Group {
            // Accessibility sizes: kcal under the name, so the name keeps the full width.
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Layout.small) {
                    details
                    calories
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: Layout.medium) {
                    details
                    Spacer()
                    calories
                }
            }
        }
        .padding(.horizontal, Layout.large)
        .padding(.vertical, Layout.medium)
        .steakPanel(radius: 16)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(entry.accessibilityDescription)
        .accessibilityHint("Tocca per modificare")
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(entry.name)
                .font(.steak(.body))
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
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
    }

    private var calories: some View {
        HStack(spacing: Layout.medium) {
            badge
            Text(entry.calories.kcalText)
                .font(.steakNumber(.headline, weight: .semibold).monospacedDigit())
            Text("kcal")
                .font(.steak(.caption2))
                .foregroundStyle(Theme.muted)
        }
    }
}

extension FoodEntryRow where Badge == EmptyView {
    init(entry: FoodEntry) {
        self.init(entry: entry) { EmptyView() }
    }
}
