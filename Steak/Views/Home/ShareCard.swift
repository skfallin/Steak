import SwiftUI
import UIKit

// The day export, as an image (a summary panel, then one panel per meal) or as a printable PDF (a compact
// header, then one flat table). Both share the same rows, so numbers line up the same way in each.
// Always light and at a fixed text size, whatever the device settings: it is a document, not a screen.

/// Fixed column widths keep every number of a meal under its label, right-aligned.
private enum ShareColumns {
    static let kcal: CGFloat = 42
    static let macro: CGFloat = 32
    /// Wide enough that two right-aligned neighbours never read as one number.
    static let spacing: CGFloat = 10
    /// An ingredient's grams, right-aligned before its name.
    static let grams: CGFloat = 44
}

extension View {
    fileprivate func shareDocument(_ size: DynamicTypeSize) -> some View {
        foregroundStyle(Theme.ink)
            .environment(\.colorScheme, .light)
            .dynamicTypeSize(size)
    }
}

extension ShareSummary {
    /// Same Italian style as `DayNavigation.subtitle`, year added when it isn't the current one.
    var dateText: String { dateText(alwaysYear: false) }

    /// A printout outlives the year it was made in, so the PDF always shows the year.
    func dateText(alwaysYear: Bool) -> String {
        let style = Date.FormatStyle(locale: Locale(identifier: "it_IT")).weekday(.wide).day().month(.wide)
        let sameYear = Calendar.current.isDate(date, equalTo: .now, toGranularity: .year)
        let text = date.formatted(sameYear && !alwaysYear ? style : style.year())
        return text.prefix(1).uppercased() + text.dropFirst() // "Domenica 13 dicembre": months stay lowercase
    }

    var scopeLabel: String {
        switch scope {
        case .day: "Tutta la giornata"
        case .meal(let meal): meal.label
        }
    }

    /// The meal name, nil for the whole day: the header only names the scope when it is narrower than the day.
    var mealLabel: String? {
        if case .meal(let meal) = scope { return meal.label }
        return nil
    }
}

// MARK: - Rows shared by the image and the PDF

/// "kcal P C G" over the number columns.
private struct ShareColumnLabels: View {
    var body: some View {
        HStack(spacing: ShareColumns.spacing) {
            Spacer(minLength: 0)
            Text("kcal").frame(width: ShareColumns.kcal, alignment: .trailing)
            Text("P").foregroundStyle(Theme.proteinColor).frame(width: ShareColumns.macro, alignment: .trailing)
            Text("C").foregroundStyle(Theme.carbsColor).frame(width: ShareColumns.macro, alignment: .trailing)
            Text("G").foregroundStyle(Theme.fatColor).frame(width: ShareColumns.macro, alignment: .trailing)
        }
        .font(.steak(.caption, weight: .semibold))
        .foregroundStyle(Theme.muted)
        .accessibilityHidden(true)
    }
}

/// kcal, protein, carbs, fat as whole numbers, each under its column label.
private struct ShareNumbers: View {
    let kcal, protein, carbs, fat: Double
    let font: Font

    init(_ row: ShareRow, font: Font) {
        (kcal, protein, carbs, fat) = (row.kcal, row.protein, row.carbs, row.fat)
        self.font = font
    }

    init(_ section: ShareSummary.Section, font: Font) {
        (kcal, protein, carbs, fat) = (section.calories, section.protein, section.carbs, section.fat)
        self.font = font
    }

    var body: some View {
        HStack(spacing: ShareColumns.spacing) {
            Text(kcal.kcalText).frame(width: ShareColumns.kcal, alignment: .trailing)
            Text(protein.gramsText).frame(width: ShareColumns.macro, alignment: .trailing)
            Text(carbs.gramsText).frame(width: ShareColumns.macro, alignment: .trailing)
            Text(fat.gramsText).frame(width: ShareColumns.macro, alignment: .trailing)
        }
        .font(font.monospacedDigit())
        .lineLimit(1)
        .fixedSize()
    }
}

/// The meal name with its subtotals in the number columns; "Pranzo (segue)" alone where a meal carries over.
private struct ShareMealRow: View {
    let section: ShareSummary.Section
    var continued = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: ShareColumns.spacing) {
            Text(continued ? "\(section.meal.label) (segue)" : section.meal.label)
                .font(.steak(.headline, weight: .bold))
                .foregroundStyle(Color.steakTint)
                .frame(maxWidth: .infinity, alignment: .leading)
            if !continued {
                ShareNumbers(section, font: .steakNumber(.subheadline, weight: .bold))
            }
        }
    }
}

/// Name and portion on the left, values on the right; the name alone with "(segue)" where its ingredients carry over.
private struct ShareDishRow: View {
    let row: ShareRow
    var continued = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: ShareColumns.spacing) {
            VStack(alignment: .leading, spacing: 2) {
                Text(continued ? "\(row.name) (segue)" : row.name)
                    .font(.steak(.callout, weight: .medium))
                    .fixedSize(horizontal: false, vertical: true)
                if !continued {
                    Text(row.portion)
                        .font(.steak(.footnote))
                        .foregroundStyle(Theme.muted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !continued {
                ShareNumbers(row, font: .steakNumber(.callout, weight: .semibold))
            }
        }
    }
}

/// Grams in a fixed column, then the name, then the values, all muted under the dish.
private struct ShareIngredientRow: View {
    let row: ShareRow

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: ShareColumns.spacing) {
            HStack(alignment: .firstTextBaseline, spacing: Layout.small) {
                Text(row.portion)
                    .monospacedDigit()
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                    .fixedSize()
                    .frame(width: ShareColumns.grams, alignment: .trailing)
                Text(row.name)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            ShareNumbers(row, font: .steakNumber(.footnote, weight: .medium))
                .foregroundStyle(Theme.muted)
        }
        .font(.steak(.footnote))
    }
}

/// "1 piatto non incluso: la stima non è pronta."
private struct ShareOmittedNote: View {
    let summary: ShareSummary

    var body: some View {
        if let note = summary.omittedNote {
            Text(note)
                .font(.steak(.footnote))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Image

/// Date, total kcal against the goal, macro totals.
private struct ShareHeaderView: View {
    let summary: ShareSummary

    private var isWholeDay: Bool { summary.scope == .day }

    var body: some View {
        VStack(alignment: .leading, spacing: Layout.medium) {
            HStack(alignment: .firstTextBaseline) {
                Text("steak.")
                    .font(.steakNumber(.title3, weight: .black))
                    .foregroundStyle(Color.steakTint)
                Spacer()
                if let meal = summary.mealLabel {
                    Text(meal)
                        .font(.steak(.subheadline))
                        .foregroundStyle(Theme.muted)
                }
            }
            Text(summary.dateText)
                .font(.steak(.title2, weight: .bold))

            VStack(alignment: .leading, spacing: Layout.small) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(summary.calories.kcalText)
                        .font(.steakNumber(.largeTitle, weight: .black).monospacedDigit())
                    Text("kcal")
                        .font(.steak(.title3, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                    Spacer(minLength: Layout.small)
                    if isWholeDay {
                        Text("Obiettivo \(Double(summary.goal).kcalText) kcal")
                            .font(.steak(.subheadline))
                            .monospacedDigit()
                            .foregroundStyle(Theme.muted)
                    }
                }
                if isWholeDay { progress }
            }

            Theme.blush.frame(height: 1)

            HStack(alignment: .top, spacing: Layout.medium) {
                macro("Proteine", summary.protein, Theme.proteinColor)
                macro("Carboidrati", summary.carbs, Theme.carbsColor)
                macro("Grassi", summary.fat, Theme.fatColor)
            }
        }
        .padding(Layout.large)
        .frame(maxWidth: .infinity, alignment: .leading)
        .steakPanel(fill: Theme.surface, radius: Layout.mediumCornerRadius)
    }

    private var progress: some View {
        let share = summary.goal > 0 ? min(max(summary.calories / Double(summary.goal), 0), 1) : 0
        return Capsule()
            .fill(Theme.blush)
            .frame(height: 6)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule().fill(Color.steakTint).frame(width: proxy.size.width * share)
                }
            }
    }

    private func macro(_ label: String, _ grams: Double, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(grams.gramsText) g")
                .font(.steakNumber(.title3, weight: .bold).monospacedDigit())
                .foregroundStyle(color)
            Text(label)
                .font(.steak(.caption))
                .foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// One meal as a panel: column labels, the meal row with its subtotals, a row per dish, ingredients indented.
private struct ShareMealView: View {
    let section: ShareSummary.Section
    let dishes: [ShareDish]

    var body: some View {
        VStack(alignment: .leading, spacing: Layout.small) {
            ShareColumnLabels()
            ShareMealRow(section: section)
            Theme.blush.frame(height: 1)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(dishes.enumerated()), id: \.offset) { index, dish in
                    if index > 0 { Theme.blush.frame(height: 1) }
                    dishView(dish)
                }
            }
        }
        .padding(Layout.large)
        .frame(maxWidth: .infinity, alignment: .leading)
        .steakPanel(fill: Theme.surface, radius: Layout.mediumCornerRadius)
    }

    private func dishView(_ dish: ShareDish) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ShareDishRow(row: dish.row)
            if !dish.ingredients.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(dish.ingredients.enumerated()), id: \.offset) { _, item in
                        ShareIngredientRow(row: item)
                    }
                }
                .padding(.leading, Layout.small)
                .overlay(alignment: .leading) {
                    Capsule().fill(Theme.blush).frame(width: 2)
                }
            }
        }
        .padding(.vertical, Layout.small)
    }
}

/// The export as one tall image, sized to stay legible once a chat app scales it down.
struct ShareCard: View {
    static let width: CGFloat = 420

    let summary: ShareSummary
    let detail: ShareDetail

    /// Proposes the fixed width, so the height is measured with text wrapped the way it is drawn.
    @MainActor static func renderer(_ summary: ShareSummary, _ detail: ShareDetail) -> ImageRenderer<ShareCard> {
        let renderer = ImageRenderer(content: ShareCard(summary: summary, detail: detail))
        renderer.proposedSize = ProposedViewSize(width: width, height: nil)
        return renderer
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Layout.medium) {
            ShareHeaderView(summary: summary)
            ShareOmittedNote(summary: summary)
                .padding(.horizontal, Layout.xSmall)
            ForEach(summary.sections, id: \.meal) { section in
                ShareMealView(section: section, dishes: section.dishes(detail))
            }
            Text("steak. · il mio diario delle calorie")
                .font(.steak(.caption))
                .foregroundStyle(Theme.muted)
                .frame(maxWidth: .infinity)
                .padding(.top, Layout.xSmall)
        }
        .padding(Layout.xLarge)
        .frame(width: Self.width, alignment: .leading)
        .background(Theme.paper)
        .shareDocument(.large)
    }
}

/// The share card as PNG. Holds only what the card shows and renders it when the share sheet asks for the data.
struct ShareCardImage: Transferable {
    /// Main-actor box: keeps the type Sendable while the card's models are read only on the main actor, where they live.
    @MainActor private final class Source {
        let summary: ShareSummary
        let detail: ShareDetail

        init(summary: ShareSummary, detail: ShareDetail) {
            self.summary = summary
            self.detail = detail
        }

        func pngData() throws -> Data {
            // A very long card can exceed the GPU texture limit at 3x: retry smaller before giving up.
            for scale in [3.0, 2, 1] {
                let renderer = ShareCard.renderer(summary, detail)
                renderer.scale = scale
                if let data = renderer.uiImage?.pngData() { return data }
            }
            throw RenderFailed()
        }
    }

    struct RenderFailed: Error {}

    private let source: Source
    private let fileName: String

    @MainActor init(summary: ShareSummary, detail: ShareDetail) {
        source = Source(summary: summary, detail: detail)
        fileName = summary.fileName(extension: "png")
    }

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { image in
            try await image.source.pngData()
        }
        .suggestedFileName { $0.fileName }
    }
}

// MARK: - PDF

/// A4 portrait, drawn by `ImageRenderer` into a PDF context so the text stays vector.
/// Built for print: no panels or fills, one flat table, column labels at the top of every page.
@MainActor enum SharePDF {
    static let pageSize = CGSize(width: 595.2, height: 841.8)
    static let margin: CGFloat = 40
    static let footerHeight: CGFloat = 28
    static var contentWidth: CGFloat { pageSize.width - 2 * margin }
    static var contentHeight: CGFloat { pageSize.height - 2 * margin - footerHeight }

    /// One line of the table, measured on its own: lines stack with no spacing, so their heights add up.
    enum Line {
        case header
        case meal(ShareSummary.Section)
        case dish(ShareRow)
        case ingredient(ShareRow)

        var kind: PrintLine.Kind {
            switch self {
            case .header: .header
            case .meal: .meal
            case .dish: .dish
            case .ingredient: .ingredient
            }
        }
    }

    struct Placed {
        let line: Line
        let continued: Bool
    }

    @ViewBuilder static func view(_ line: Line, _ summary: ShareSummary, continued: Bool = false) -> some View {
        switch line {
        case .header:
            SharePrintHeader(summary: summary)
        case .meal(let section):
            ShareMealRow(section: section, continued: continued)
                .padding(.top, Layout.medium)
                .padding(.bottom, Layout.xSmall)
                .overlay(alignment: .bottom) { Theme.ink.opacity(0.25).frame(height: 0.5) }
        case .dish(let row):
            ShareDishRow(row: row, continued: continued)
                .padding(.vertical, Layout.xSmall)
        case .ingredient(let row):
            ShareIngredientRow(row: row)
                .padding(.vertical, 1)
                .padding(.bottom, 1)
        }
    }

    /// Column labels and their rule, at the top of each page's table.
    static var labels: some View {
        VStack(spacing: Layout.xSmall) {
            ShareColumnLabels()
            Theme.ink.opacity(0.25).frame(height: 0.5)
        }
    }

    private static func height(_ content: some View) -> Double {
        let renderer = ImageRenderer(content: content.frame(width: contentWidth).shareDocument(.xSmall))
        renderer.proposedSize = ProposedViewSize(width: contentWidth, height: nil)
        var height = 0.0
        renderer.render { size, _ in height = size.height }
        return height
    }

    /// Lines grouped by page; see `ShareSummary.printPages` for where pages break.
    static func pages(_ summary: ShareSummary, detail: ShareDetail) -> [[Placed]] {
        var lines: [Line] = [.header]
        for section in summary.sections {
            lines.append(.meal(section))
            for dish in section.dishes(detail) {
                lines.append(.dish(dish.row))
                lines += dish.ingredients.map(Line.ingredient)
            }
        }
        let measured = lines.map { line in
            let carries = line.kind == .meal || line.kind == .dish
            return PrintLine(
                kind: line.kind,
                height: height(view(line, summary)),
                continuedHeight: carries ? height(view(line, summary, continued: true)) : 0
            )
        }
        return ShareSummary.printPages(measured, pageHeight: contentHeight - height(labels))
            .map { $0.map { Placed(line: lines[$0.line], continued: $0.continued) } }
    }

    static func write(_ pages: [[Placed]], summary: ShareSummary) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: summary.fileName(extension: "pdf"))
        var box = CGRect(origin: .zero, size: pageSize)
        let info = [
            kCGPDFContextTitle as String: "Steak · \(summary.dateText(alwaysYear: true))",
            kCGPDFContextCreator as String: "Steak",
        ] as CFDictionary
        guard let context = CGContext(url as CFURL, mediaBox: &box, info) else { throw ShareCardImage.RenderFailed() }
        for index in pages.indices {
            let renderer = ImageRenderer(content: SharePDFPage(summary: summary, lines: pages[index], number: index + 1, count: pages.count))
            renderer.render { _, draw in
                context.beginPDFPage(nil)
                draw(context)
                context.endPDFPage()
            }
        }
        context.closePDF()
        return url
    }
}

/// "steak.", the date, one summary line, the note on dishes left out.
private struct SharePrintHeader: View {
    let summary: ShareSummary

    private var totals: Text {
        let kcal = Text("\(summary.calories.kcalText) kcal").bold()
        let goal = summary.scope == .day ? " · obiettivo \(Double(summary.goal).kcalText)" : ""
        let macros = " · P \(summary.protein.gramsText) g · C \(summary.carbs.gramsText) g · G \(summary.fat.gramsText) g"
        return Text("\(kcal)\(goal)\(macros)")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Layout.xSmall) {
            HStack(alignment: .firstTextBaseline) {
                Text("steak.")
                    .font(.steakNumber(.headline, weight: .black))
                    .foregroundStyle(Color.steakTint)
                Spacer()
                if let meal = summary.mealLabel {
                    Text(meal)
                        .font(.steak(.subheadline))
                        .foregroundStyle(Theme.muted)
                }
            }
            Text(summary.dateText(alwaysYear: true))
                .font(.steak(.title2, weight: .bold))
            totals
                .font(.steak(.subheadline))
                .monospacedDigit()
            ShareOmittedNote(summary: summary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, Layout.large)
    }
}

struct SharePDFPage: View {
    let summary: ShareSummary
    let lines: [SharePDF.Placed]
    let number: Int
    let count: Int

    var body: some View {
        let isHeader: (SharePDF.Placed) -> Bool = { if case .header = $0.line { true } else { false } }
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(lines.filter(isHeader).enumerated()), id: \.offset) { _, placed in SharePDF.view(placed.line, summary) }
                SharePDF.labels
                ForEach(Array(lines.filter { !isHeader($0) }.enumerated()), id: \.offset) { _, placed in
                    SharePDF.view(placed.line, summary, continued: placed.continued)
                }
            }
            .frame(width: SharePDF.contentWidth, height: SharePDF.contentHeight, alignment: .top)
            HStack {
                Text("steak. · \(summary.dateText(alwaysYear: true))")
                Spacer()
                Text("Pagina \(number) di \(count)")
                    .monospacedDigit()
            }
            .font(.steak(.caption2))
            .foregroundStyle(Theme.muted)
            .frame(height: SharePDF.footerHeight, alignment: .bottom)
        }
        .padding(SharePDF.margin)
        .frame(width: SharePDF.pageSize.width, height: SharePDF.pageSize.height)
        .background(.white)
        .shareDocument(.xSmall)
    }
}
