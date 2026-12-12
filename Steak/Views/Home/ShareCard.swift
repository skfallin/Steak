import SwiftUI
import UIKit

/// Vertical, fixed-width card rendered to PNG for sharing. Always light, whatever the device theme.
struct ShareCard: View {
    static let width: CGFloat = 390

    let summary: ShareSummary

    private var isWholeDay: Bool { summary.scope == .day }

    private var heroLabel: String {
        if case .meal(let meal) = summary.scope { return meal.label }
        return "Totale giornata"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Layout.xLarge) {
            header
            hero
            macros
            ForEach(summary.sections, id: \.meal) { section in
                mealSection(section)
            }
        }
        .padding(Layout.xxLarge)
        .frame(width: Self.width, alignment: .leading)
        .background(Theme.paper)
        .foregroundStyle(Theme.ink)
        .environment(\.colorScheme, .light)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("steak.")
                .font(.steak(.largeTitle, weight: .bold))
                .foregroundStyle(Color.steakTint)
            Spacer()
            Text(summary.date.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                .font(.steak(.subheadline))
                .foregroundStyle(Theme.muted)
        }
    }

    private var hero: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                Text(heroLabel)
                    .font(.steak(.subheadline))
                    .foregroundStyle(.white.opacity(0.85))
                HStack(alignment: .firstTextBaseline, spacing: Layout.small) {
                    // Larger than any text style: bump Dynamic Type for this number only, the font stays Font.steak.
                    Text(summary.calories.kcalText)
                        .font(.steak(.largeTitle, weight: .black).monospacedDigit())
                        .dynamicTypeSize(.accessibility3)
                    Text("kcal")
                        .font(.steak(.title3, weight: .semibold))
                }
            }
            Spacer()
            if isWholeDay {
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Obiettivo")
                        .font(.steak(.subheadline))
                        .foregroundStyle(.white.opacity(0.85))
                    Text("\(summary.goal) kcal")
                        .font(.steak(.title3, weight: .semibold).monospacedDigit())
                }
            }
        }
        .foregroundStyle(.white)
        .padding(Layout.xLarge)
        .frame(maxWidth: .infinity, alignment: .leading)
        .steakPanel(fill: .steakAccent, radius: 28, raised: true)
        .padding(.bottom, 5) // room for the offset shadow
    }

    private var macros: some View {
        HStack {
            macro("Proteine", summary.protein, Theme.proteinColor)
            macro("Carboidrati", summary.carbs, Theme.carbsColor)
            macro("Grassi", summary.fat, Theme.fatColor)
        }
        .padding(Layout.large)
        .steakPanel(radius: 20)
    }

    private func macro(_ label: String, _ grams: Double, _ color: Color) -> some View {
        VStack(spacing: 2) {
            Text("\(grams.gramsText) g")
                .font(.steak(.title3, weight: .bold).monospacedDigit())
                .foregroundStyle(color)
            Text(label)
                .font(.steak(.caption))
                .foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity)
    }

    private func mealSection(_ section: ShareSummary.Section) -> some View {
        VStack(alignment: .leading, spacing: Layout.small) {
            HStack {
                Label(section.meal.label, systemImage: section.meal.icon)
                    .font(.steak(.headline))
                    .foregroundStyle(Color.steakTint)
                Spacer()
                Text("\(section.calories.kcalText) kcal")
                    .font(.steak(.subheadline, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Theme.muted)
            }
            .padding(.leading, Layout.xSmall)

            VStack(spacing: 0) {
                ForEach(Array(section.entries.enumerated()), id: \.element.id) { index, entry in
                    if index > 0 { Theme.blush.frame(height: 1) }
                    entryRow(entry)
                }
            }
            .steakPanel(radius: 16)
        }
    }

    private func entryRow(_ entry: FoodEntry) -> some View {
        HStack(alignment: .top, spacing: Layout.medium) {
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name)
                    .font(.steak(.callout))
                Text(entry.portionText)
                    .font(.steak(.caption).monospacedDigit())
                    .foregroundStyle(Theme.muted)
            }
            Spacer(minLength: Layout.small)
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(entry.calories.kcalText) kcal")
                    .font(.steak(.callout, weight: .semibold).monospacedDigit())
                Text("P \(entry.protein.gramsText) · C \(entry.carbs.gramsText) · G \(entry.fat.gramsText)")
                    .font(.steak(.caption2).monospacedDigit())
                    .foregroundStyle(Theme.muted)
            }
        }
        .padding(.horizontal, Layout.large)
        .padding(.vertical, Layout.medium)
    }
}

/// Image handed to the system share sheet.
struct ShareImage: Identifiable {
    let id = UUID()
    let image: UIImage
}

struct ShareSheet: UIViewControllerRepresentable {
    let image: UIImage

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [image], applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
