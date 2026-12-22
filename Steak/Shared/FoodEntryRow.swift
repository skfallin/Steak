import SwiftUI

/// Diary row card: name, brand, portion and kcal. VoiceOver reads it as one sentence.
/// `badge` sits beside the portion (status marks such as "to confirm" or the AI icon); `accessibilityStatus`
/// is its spoken form, appended to the sentence since the row reads as one element.
struct FoodEntryRow<Badge: View>: View {
    let entry: FoodEntry
    private let accessibilityStatus: String?
    private let badge: Badge

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// A photo still without an estimate: its 0 g / 0 kcal would be noise, the badge carries the state.
    private var hasValues: Bool { entry.origin != .photoAI || entry.analysis?.ingredients.isEmpty == false }

    init(entry: FoodEntry, accessibilityStatus: String? = nil, @ViewBuilder badge: () -> Badge) {
        self.entry = entry
        self.accessibilityStatus = accessibilityStatus
        self.badge = badge()
    }

    var body: some View {
        Group {
            // Accessibility sizes: kcal under the name, so the name keeps the full width.
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Layout.small) {
                    details
                    badge // own line: a two-line status beside the kcal would squeeze both
                    if hasValues { calories }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: Layout.medium) {
                    details
                    Spacer()
                    if hasValues { calories }
                }
            }
        }
        .padding(.horizontal, Layout.large)
        .padding(.vertical, Layout.medium)
        .steakPanel(radius: 16)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([hasValues ? entry.accessibilityDescription : entry.name, accessibilityStatus].compactMap(\.self).joined(separator: ", "))
        .accessibilityHint(entry.origin == .photoAI ? "Apri la scheda del piatto" : "Modifica l'alimento")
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
            // Beside the portion, not the kcal: a capsule there would squeeze the name to a few letters.
            HStack(spacing: Layout.small) {
                if hasValues {
                    Text(entry.portionText)
                        .font(.steak(.caption).monospacedDigit())
                        .foregroundStyle(Theme.muted)
                }
                if !dynamicTypeSize.isAccessibilitySize { badge }
            }
        }
    }

    private var calories: some View {
        HStack(spacing: Layout.medium) {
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
        self.init(entry: entry, accessibilityStatus: nil) { EmptyView() }
    }
}

/// Diary status of a photo entry: a spinner while it runs, a capsule while it waits on the user, the AI mark once confirmed.
/// Decorative: the row speaks `accessibilityStatus(_:)` instead.
struct AnalysisStatusBadge: View {
    let status: AnalysisStatus

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    static func label(_ status: AnalysisStatus) -> String {
        switch status {
        case .queued: "In coda"
        case .analyzing: "In analisi"
        case .needsDetail: "Serve un dettaglio"
        case .toConfirm: "Da confermare"
        case .confirmed: "Stimato da foto con AI"
        case .failed: "Analisi non riuscita"
        }
    }

    /// The copy deck's VoiceOver form: "Stato: …", or the AI label for a confirmed entry.
    static func accessibilityStatus(_ status: AnalysisStatus) -> String {
        status == .confirmed ? label(status) : "Stato: \(label(status).lowercased())"
    }

    var body: some View {
        switch status {
        case .queued, .analyzing:
            HStack(spacing: Layout.xSmall) {
                ProgressView().controlSize(.small)
                Text(Self.label(status))
            }
            .font(.steak(.caption))
            .foregroundStyle(Theme.muted)
        case .needsDetail, .toConfirm, .failed:
            // Waiting on the user reads as filled; a failure stays outlined.
            let isFailure = status == .failed
            Text(Self.label(status))
                .font(.steak(.caption, weight: .semibold))
                // One line beside the portion; on its own line at accessibility sizes it may wrap rather than truncate.
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Layout.small)
                .padding(.vertical, 3)
                .foregroundStyle(isFailure ? Color.steakTint : .white)
                .background(isFailure ? Color.clear : Color.steakAccent, in: .rect(cornerRadius: 10))
                .overlay {
                    RoundedRectangle(cornerRadius: 10).strokeBorder(isFailure ? Color.steakTint : .clear, lineWidth: 1)
                }
        case .confirmed:
            Image(systemName: "checkmark.seal")
                .font(.steak(.caption))
                .foregroundStyle(Color.steakTint)
        }
    }
}
