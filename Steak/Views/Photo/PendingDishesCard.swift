import SwiftUI
import SwiftData

/// Home card listing every dish, on any day, that waits on the user: answers to give or an estimate to confirm. Hidden when there is none.
struct PendingDishesCard: View {
    @Query(filter: #Predicate<DishAnalysis> { $0.statusRaw == "needsDetail" || $0.statusRaw == "toConfirm" })
    private var allAnalyses: [DishAnalysis]
    // An analysis without its entry is an orphan the engine removes at launch: nothing to show or open.
    private var analyses: [DishAnalysis] { allAnalyses.filter { $0.entry != nil } }

    @ScaledMetric(relativeTo: .body) private var thumbnailSize: CGFloat = 52
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if !analyses.isEmpty {
            VStack(alignment: .leading, spacing: Layout.medium) {
                SectionHeader("Piatti da completare")
                ForEach(analyses) { analysis in
                    Button { AnalysisEngine.shared.route = .review(analysis.id) } label: {
                        row(analysis)
                    }
                    .buttonStyle(PressableRowStyle())
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(name(analysis)), \(AnalysisStatusBadge.accessibilityStatus(analysis.status))")
                    .accessibilityHint("Apri per completare la stima del piatto")
                }
            }
            .padding(Layout.xLarge)
            .steakPanel(fill: Theme.blush, radius: 20)
        }
    }

    private func name(_ analysis: DishAnalysis) -> String {
        analysis.entry?.name ?? ""
    }

    private func row(_ analysis: DishAnalysis) -> some View {
        // At accessibility sizes the thumbnail stacks above the text so the name keeps the full row width.
        let isAX = dynamicTypeSize.isAccessibilitySize
        let layout = isAX ? AnyLayout(VStackLayout(alignment: .leading, spacing: Layout.medium))
                          : AnyLayout(HStackLayout(spacing: Layout.medium))
        return layout {
            DishPhoto(filename: analysis.photoFilename, maxPixelSize: 200)
                .frame(width: min(thumbnailSize, 96), height: min(thumbnailSize, 96))
                .clipShape(.rect(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 2) {
                Text(name(analysis))
                    .font(.steak(.body, weight: .semibold))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Text(AnalysisStatusBadge.label(analysis.status))
                    .font(.steak(.caption))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !isAX {
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.steak(.footnote, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Layout.medium)
        .steakPanel(radius: 16)
        .foregroundStyle(Theme.ink)
    }
}
