import SwiftUI
import UIKit

// The day export, drawn the same way for the image and the PDF: the day summary first, then one table per meal.
// Always light and at a fixed text size, whatever the device settings: it is a document, not a screen.

/// Fixed column widths keep every number of a meal under its label, right-aligned.
private enum ShareColumns {
    static let kcal: CGFloat = 50
    static let macro: CGFloat = 38
    static let spacing: CGFloat = 6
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
    var dateText: String {
        let style = Date.FormatStyle(locale: Locale(identifier: "it_IT")).weekday(.wide).day().month(.wide)
        let sameYear = Calendar.current.isDate(date, equalTo: .now, toGranularity: .year)
        let text = date.formatted(sameYear ? style : style.year())
        return text.prefix(1).uppercased() + text.dropFirst() // "Domenica 13 dicembre": months stay lowercase
    }

    var scopeLabel: String {
        switch scope {
        case .day: "Tutta la giornata"
        case .meal(let meal): meal.label
        }
    }
}

/// Date, total kcal against the goal, macro totals.
struct ShareHeaderView: View {
    let summary: ShareSummary
    var fill: Color = Theme.surface

    private var isWholeDay: Bool { summary.scope == .day }

    var body: some View {
        VStack(alignment: .leading, spacing: Layout.medium) {
            HStack(alignment: .firstTextBaseline) {
                Text("steak.")
                    .font(.steakNumber(.title3, weight: .black))
                    .foregroundStyle(Color.steakTint)
                Spacer()
                Text(summary.scopeLabel)
                    .font(.steak(.subheadline))
                    .foregroundStyle(Theme.muted)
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
        .steakPanel(fill: fill, radius: Layout.mediumCornerRadius)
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

/// One meal as a table: title and subtotal, column labels, a row per dish, ingredients indented under their dish.
struct ShareMealView: View {
    let section: ShareSummary.Section
    let dishes: [ShareDish]
    /// False for the continuation of a meal split across PDF pages.
    var showsTitle = true
    var fill: Color = Theme.surface

    var body: some View {
        VStack(alignment: .leading, spacing: Layout.small) {
            if showsTitle {
                HStack(alignment: .firstTextBaseline) {
                    Text(section.meal.label)
                        .font(.steak(.title3, weight: .bold))
                        .foregroundStyle(Color.steakTint)
                    Spacer(minLength: Layout.small)
                    Text("\(section.calories.kcalText) kcal")
                        .font(.steakNumber(.headline, weight: .bold).monospacedDigit())
                        .fixedSize()
                }
            }
            columnLabels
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
        .steakPanel(fill: fill, radius: Layout.mediumCornerRadius)
    }

    private var columnLabels: some View {
        HStack(spacing: ShareColumns.spacing) {
            Spacer(minLength: 0)
            Text("kcal").frame(width: ShareColumns.kcal, alignment: .trailing)
            Text("P").foregroundStyle(Theme.proteinColor).frame(width: ShareColumns.macro, alignment: .trailing)
            Text("C").foregroundStyle(Theme.carbsColor).frame(width: ShareColumns.macro, alignment: .trailing)
            Text("G").foregroundStyle(Theme.fatColor).frame(width: ShareColumns.macro, alignment: .trailing)
        }
        .font(.steak(.caption, weight: .semibold))
        .foregroundStyle(Theme.muted)
    }

    private func dishView(_ dish: ShareDish) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: ShareColumns.spacing) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(dish.row.name)
                        .font(.steak(.callout, weight: .medium))
                        .fixedSize(horizontal: false, vertical: true)
                    Text(dish.row.portion)
                        .font(.steak(.footnote))
                        .foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                numbers(dish.row, font: .steakNumber(.callout, weight: .semibold))
            }
            if !dish.ingredients.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(dish.ingredients.enumerated()), id: \.offset) { _, item in
                        HStack(alignment: .firstTextBaseline, spacing: ShareColumns.spacing) {
                            Text("\(item.name)  \(Text(item.portion).foregroundStyle(Theme.muted))")
                                .font(.steak(.footnote))
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            numbers(item, font: .steakNumber(.footnote, weight: .medium))
                                .foregroundStyle(Theme.muted)
                        }
                    }
                }
                .padding(.leading, Layout.medium)
                .overlay(alignment: .leading) {
                    Capsule().fill(Theme.blush).frame(width: 2)
                }
            }
        }
        .padding(.vertical, Layout.small)
    }

    /// kcal in ink, macros plain: the column labels carry the macro colours.
    private func numbers(_ row: ShareRow, font: Font) -> some View {
        Group {
            Text(row.kcal.kcalText).frame(width: ShareColumns.kcal, alignment: .trailing)
            Text(row.protein.gramsText).frame(width: ShareColumns.macro, alignment: .trailing)
            Text(row.carbs.gramsText).frame(width: ShareColumns.macro, alignment: .trailing)
            Text(row.fat.gramsText).frame(width: ShareColumns.macro, alignment: .trailing)
        }
        .font(font.monospacedDigit())
        .lineLimit(1)
        .fixedSize()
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
@MainActor enum SharePDF {
    static let pageSize = CGSize(width: 595.2, height: 841.8)
    static let margin: CGFloat = 40
    static let footerHeight: CGFloat = 28
    static let gap: CGFloat = Layout.medium
    static var contentWidth: CGFloat { pageSize.width - 2 * margin }
    static var contentHeight: CGFloat { pageSize.height - 2 * margin - footerHeight }

    /// A block that is never split across pages.
    enum Block {
        case header
        case meal(ShareSummary.Section, [ShareDish], showsTitle: Bool)
    }

    @ViewBuilder static func view(_ block: Block, _ summary: ShareSummary) -> some View {
        switch block {
        case .header:
            ShareHeaderView(summary: summary, fill: Theme.paper)
        case let .meal(section, dishes, showsTitle):
            ShareMealView(section: section, dishes: dishes, showsTitle: showsTitle, fill: Theme.paper)
        }
    }

    private static func height(_ block: Block, _ summary: ShareSummary) -> Double {
        let renderer = ImageRenderer(content: view(block, summary).frame(width: contentWidth).shareDocument(.xSmall))
        renderer.proposedSize = ProposedViewSize(width: contentWidth, height: nil)
        var height = 0.0
        renderer.render { size, _ in height = size.height }
        return height
    }

    /// Blocks grouped by page. A meal taller than a page is split between dishes, its title on the first part.
    static func pages(_ summary: ShareSummary, detail: ShareDetail) -> [[Block]] {
        var blocks: [Block] = [.header]
        for section in summary.sections {
            let dishes = section.dishes(detail)
            let whole = Block.meal(section, dishes, showsTitle: true)
            guard height(whole, summary) > contentHeight else {
                blocks.append(whole)
                continue
            }
            // Each dish measured as its own panel: the sum overestimates a chunk, so a chunk always fits.
            // shortcut: a single dish taller than a page is clipped, split its ingredients if that ever happens.
            let heights = dishes.indices.map { height(.meal(section, [dishes[$0]], showsTitle: $0 == 0), summary) }
            for chunk in ShareSummary.pages(heights: heights, pageHeight: contentHeight, spacing: 0) {
                blocks.append(.meal(section, chunk.map { dishes[$0] }, showsTitle: chunk.first == 0))
            }
        }
        let heights = blocks.map { height($0, summary) }
        return ShareSummary.pages(heights: heights, pageHeight: contentHeight, spacing: gap)
            .map { $0.map { blocks[$0] } }
    }

    static func write(_ pages: [[Block]], summary: ShareSummary) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: summary.fileName(extension: "pdf"))
        var box = CGRect(origin: .zero, size: pageSize)
        guard let context = CGContext(url as CFURL, mediaBox: &box, nil) else { throw ShareCardImage.RenderFailed() }
        for index in pages.indices {
            let renderer = ImageRenderer(content: SharePDFPage(summary: summary, blocks: pages[index], number: index + 1, count: pages.count))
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

struct SharePDFPage: View {
    let summary: ShareSummary
    let blocks: [SharePDF.Block]
    let number: Int
    let count: Int

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: SharePDF.gap) {
                ForEach(blocks.indices, id: \.self) { SharePDF.view(blocks[$0], summary) }
            }
            .frame(width: SharePDF.contentWidth, height: SharePDF.contentHeight, alignment: .top)
            HStack {
                Text("steak. · \(summary.dateText)")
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
