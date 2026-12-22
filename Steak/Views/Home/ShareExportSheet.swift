import SwiftUI
import UIKit

extension ShareDetail {
    var label: String {
        switch self {
        case .simple: "Semplice"
        case .detailed: "Dettagliata"
        }
    }
}

extension ShareFormat {
    var label: String {
        switch self {
        case .image: "Immagine"
        case .pdf: "PDF"
        }
    }
}

/// Level and format of the export, a live preview, then the system share sheet. The last choice is remembered.
struct ShareExportSheet: View {
    let summary: ShareSummary

    @AppStorage("share.detail") private var detail: ShareDetail = .simple
    @AppStorage("share.format") private var format: ShareFormat = .image
    @Environment(\.dismiss) private var dismiss

    /// What the preview shows and the share button sends, rebuilt when an option changes.
    private struct Export {
        let images: [UIImage]
        let pdf: URL?
    }

    @State private var export: Export?
    @State private var failed = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Livello", selection: $detail) {
                        ForEach(ShareDetail.allCases, id: \.self) { Text($0.label) }
                    }
                    .pickerStyle(.segmented)
                    .sensoryFeedback(.selection, trigger: detail)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                } header: {
                    Text("Livello")
                } footer: {
                    Text(detail == .simple
                        ? "Una riga per piatto: porzione, kcal e macro."
                        : "Aggiunge gli ingredienti dei piatti fotografati, con i loro valori.")
                        .font(.steak(.footnote))
                        .foregroundStyle(Theme.muted)
                }

                Section("Formato") {
                    Picker("Formato", selection: $format) {
                        ForEach(ShareFormat.allCases, id: \.self) { Text($0.label) }
                    }
                    .pickerStyle(.segmented)
                    .sensoryFeedback(.selection, trigger: format)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }

                Section {
                    preview
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                } header: {
                    Text("Anteprima")
                } footer: {
                    if let note = summary.omittedNote {
                        Text(note)
                            .font(.steak(.footnote))
                            .foregroundStyle(Theme.muted)
                    }
                }
            }
            .steakForm()
            .navigationTitle("Esporta")
            .navigationSubtitle(summary.scopeLabel)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fine") { dismiss() }
                        .font(.steak(.body))
                        .navBarButtonTextSize()
                }
                ToolbarItem(placement: .confirmationAction) {
                    shareButton
                }
            }
            .task(id: "\(detail.rawValue)-\(format.rawValue)") {
                export = nil
                failed = false
                await Task.yield() // lets "Preparo l'anteprima" show before the synchronous render
                render()
            }
        }
    }

    @ViewBuilder private var shareButton: some View {
        if let export, let first = export.images.first {
            if let pdf = export.pdf {
                ShareLink(item: pdf, preview: SharePreview(pdf.lastPathComponent, image: Image(uiImage: first))) {
                    Label("Condividi", systemImage: "square.and.arrow.up")
                }
            } else {
                ShareLink(
                    item: ShareCardImage(summary: summary, detail: detail),
                    preview: SharePreview(summary.fileName(extension: "png"), image: Image(uiImage: first))
                ) {
                    Label("Condividi", systemImage: "square.and.arrow.up")
                }
            }
        } else {
            Button {} label: {
                Label("Condividi", systemImage: "square.and.arrow.up")
            }
            .disabled(true)
        }
    }

    @ViewBuilder private var preview: some View {
        if let export {
            VStack(spacing: Layout.medium) {
                ForEach(export.images.indices, id: \.self) { index in
                    Image(uiImage: export.images[index])
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: format == .pdf ? 4 : Layout.smallCornerRadius))
                        .overlay {
                            RoundedRectangle(cornerRadius: format == .pdf ? 4 : Layout.smallCornerRadius)
                                .strokeBorder(Theme.blush, lineWidth: 1)
                        }
                        .shadow(color: .black.opacity(0.08), radius: 8, y: 2) // lifts the cream card off the cream form
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(previewLabel(pages: export.images.count))
            .accessibilityAddTraits(.isImage)
        } else if failed {
            ContentUnavailableView(
                "Esportazione non riuscita",
                systemImage: "exclamationmark.triangle",
                description: Text("Riprova, oppure scegli l'altro formato.")
            )
        } else {
            ProgressView("Preparo l'anteprima")
                .frame(maxWidth: .infinity, minHeight: 200)
        }
    }

    private func previewLabel(pages: Int) -> String {
        let what = format == .pdf ? (pages == 1 ? "PDF di 1 pagina" : "PDF di \(pages) pagine") : "Immagine"
        let scope = summary.mealLabel?.lowercased() ?? "giornata"
        return "Anteprima: \(what), \(detail.label.lowercased()), \(scope) di \(summary.dateText.lowercased())"
    }

    private func render() {
        switch format {
        case .image:
            let renderer = ShareCard.renderer(summary, detail)
            renderer.scale = 2
            if let image = renderer.uiImage {
                export = Export(images: [image], pdf: nil)
            } else {
                failed = true
            }
        case .pdf:
            let pages = SharePDF.pages(summary, detail: detail)
            let images = pages.indices.compactMap { index in
                let renderer = ImageRenderer(content: SharePDFPage(summary: summary, lines: pages[index], number: index + 1, count: pages.count))
                renderer.scale = 2
                return renderer.uiImage
            }
            if let url = try? SharePDF.write(pages, summary: summary), images.count == pages.count {
                export = Export(images: images, pdf: url)
            } else {
                failed = true
            }
        }
    }
}

#if DEBUG
/// DEBUG-only: `-uitest-export <dir>` writes the four combinations of today's export to `dir`, for review.
enum ShareExportDump {
    @MainActor static func run(_ summary: ShareSummary) {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-uitest-export"), args.indices.contains(index + 1) else { return }
        let dir = URL(filePath: args[index + 1], directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for detail in ShareDetail.allCases {
            let renderer = ShareCard.renderer(summary, detail)
            renderer.scale = 3
            try? renderer.uiImage?.pngData()?.write(to: dir.appending(path: "image-\(detail.rawValue).png"))
            let pages = SharePDF.pages(summary, detail: detail)
            if let url = try? SharePDF.write(pages, summary: summary) {
                let target = dir.appending(path: "pdf-\(detail.rawValue).pdf")
                try? FileManager.default.removeItem(at: target)
                try? FileManager.default.copyItem(at: url, to: target)
            }
        }
    }
}
#endif
