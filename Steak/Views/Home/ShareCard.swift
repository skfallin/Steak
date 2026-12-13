import SwiftUI
import UIKit

/// Vertical, fixed-width card rendered to PNG for sharing. Always light, whatever the device theme.
struct ShareCard: View {
    static let width: CGFloat = 390

    let summary: ShareSummary

    private var isWholeDay: Bool { summary.scope == .day }

    private var heroLabel: String {
        isWholeDay ? "Totale giornata" : "Totale pasto" // the meal name is already the section title
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Layout.xLarge) {
            header
            hero
            macros
            ForEach(summary.sections, id: \.meal) { section in
                mealSection(section)
            }
            footer
        }
        .padding(Layout.xxLarge)
        .frame(width: Self.width, alignment: .leading)
        .background(Theme.paper)
        .foregroundStyle(Theme.ink)
        .environment(\.colorScheme, .light)
        .dynamicTypeSize(.large) // fixed-width image: don't inherit the device's accessibility text size
    }

    /// Same Italian style as `DayNavigation.subtitle`, year added when it isn't the current one.
    private var dateText: String {
        let style = Date.FormatStyle(locale: Locale(identifier: "it_IT")).weekday(.wide).day().month(.wide)
        let sameYear = Calendar.current.isDate(summary.date, equalTo: .now, toGranularity: .year)
        return summary.date.formatted(sameYear ? style : style.year())
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("steak.")
                .font(.steakNumber(.largeTitle))
                .foregroundStyle(Color.steakTint)
            Spacer()
            Text(dateText)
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
                    // Larger than any text style: bump Dynamic Type for this number only, the font stays Font.steakNumber.
                    Text(summary.calories.kcalText)
                        .font(.steakNumber(.largeTitle, weight: .black).monospacedDigit())
                        .dynamicTypeSize(.accessibility3)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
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
                        .font(.steakNumber(.title3).monospacedDigit())
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .layoutPriority(-1)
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
                .font(.steakNumber(.title3).monospacedDigit())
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
                    .font(.steakNumber(.subheadline, weight: .semibold).monospacedDigit())
                    .fixedSize()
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
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: Layout.small) {
                Text(entry.name)
                    .font(.steak(.callout))
                Spacer(minLength: Layout.small)
                Text("\(entry.calories.kcalText) kcal")
                    .font(.steakNumber(.callout, weight: .semibold).monospacedDigit())
                    .fixedSize()
            }
            Text(entry.portionText)
                .font(.steak(.caption).monospacedDigit())
                .foregroundStyle(Theme.muted)
            macroLine(entry)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Layout.large)
        .padding(.vertical, Layout.medium)
    }

    /// Same colors as the totals row, one letter per macro.
    private func macroLine(_ entry: FoodEntry) -> some View {
        func part(_ tag: String, _ grams: Double, _ color: Color) -> Text {
            Text(tag).foregroundStyle(color).fontWeight(.bold) + Text(" \(grams.gramsText) g")
        }
        let separator = Text("  ·  ")
        return (part("P", entry.protein, Theme.proteinColor) + separator
            + part("C", entry.carbs, Theme.carbsColor) + separator
            + part("G", entry.fat, Theme.fatColor))
            .font(.steak(.caption).monospacedDigit())
            .foregroundStyle(Theme.muted)
    }

    private var footer: some View {
        HStack(spacing: Layout.small) {
            SteakIllustration().frame(width: 40)
            VStack(alignment: .leading, spacing: 0) {
                Text("steak.")
                    .font(.steakNumber(.headline))
                    .foregroundStyle(Color.steakTint)
                Text("il mio diario delle calorie")
                    .font(.steak(.caption))
                    .foregroundStyle(Theme.muted)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, Layout.small)
    }
}

/// The share card as PNG. Holds only what the card shows and renders it when the share sheet asks for the data.
struct ShareCardImage: Transferable {
    /// Main-actor box: keeps the type Sendable while the card's models are read only on the main actor, where they live.
    @MainActor private final class Source {
        let summary: ShareSummary
        let scales: [CGFloat]

        init(summary: ShareSummary, scales: [CGFloat]) {
            self.summary = summary
            self.scales = scales
        }

        func pngData() throws -> Data {
            // A very long card can exceed the GPU texture limit at 3x: retry smaller before giving up.
            for scale in scales {
                let renderer = ImageRenderer(content: ShareCard(summary: summary))
                renderer.scale = scale
                if let data = renderer.uiImage?.pngData() { return data }
            }
            throw RenderFailed()
        }
    }

    struct RenderFailed: Error {}

    private let source: Source

    /// `scales` are tried in order; the first that renders wins.
    @MainActor init(summary: ShareSummary, scales: [CGFloat] = [3, 2, 1]) {
        source = Source(summary: summary, scales: scales)
    }

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { image in
            try await image.source.pngData()
        }
    }
}
