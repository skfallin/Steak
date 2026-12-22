import SwiftUI
import SwiftData

/// A photo ready for the context sheet: the prepared JPEG, its shooting date and the user's context.
struct PhotoDraft: Identifiable {
    let id = UUID()
    let jpeg: Data
    let date: Date
    let image: UIImage
    var detail = ""
    var chipKeys: Set<String> = []
    var meal: MealType

    init?(jpeg: Data, date: Date) {
        // Preview-sized: ten 1568 px bitmaps would sit in memory for the whole sheet.
        guard let image = DishPhotoStore.downsample(jpeg, maxPixelSize: 800) else { return nil }
        self.jpeg = jpeg
        self.date = date
        self.image = image
        self.meal = .suggested(for: date)
    }
}

/// One camera shot or one library selection; each photo becomes its own dish.
struct PhotoBatch: Identifiable {
    let id = UUID()
    let photos: [PhotoDraft]
}

/// "Dettagli piatto": optional detail and chips per photo, then one "Analizza" queues every photo.
struct PhotoContextSheet: View {
    let onSubmitted: () -> Void

    @State private var photos: [PhotoDraft]
    @State private var isSaving = false
    @State private var saveError = false
    @FocusState private var focusedPhoto: PhotoDraft.ID?
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(batch: PhotoBatch, onSubmitted: @escaping () -> Void) {
        _photos = State(initialValue: batch.photos)
        self.onSubmitted = onSubmitted
    }

    /// The camera shot or the picked photos would be lost: confirm before closing once the user added context.
    private var isDirty: Bool {
        photos.contains { !$0.detail.isEmpty || !$0.chipKeys.isEmpty }
    }

    var body: some View {
        NavigationStack {
            Form {
                ForEach($photos) { $photo in
                    let index = photos.firstIndex { $0.id == photo.id } ?? 0
                    Section {
                        PhotoPreview(image: photo.image, label: photoLabel(index), isCompact: photos.count > 1)
                            .listRowInsets(EdgeInsets())
                        TextField("Aggiungi un dettaglio", text: $photo.detail, axis: .vertical)
                            // Two reserved lines at AX sizes, so the prompt wraps instead of truncating.
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2...6 : 1...4)
                            .focused($focusedPhoto, equals: photo.id)
                            .accessibilityLabel("Aggiungi un dettaglio")
                        ChipPicker(selection: $photo.chipKeys)
                        MealPicker(selection: $photo.meal)
                    } header: {
                        if photos.count > 1 {
                            Text(photoLabel(index))
                                .accessibilityHidden(true) // the photo below carries the same label
                        }
                    }
                    .listRowBackground(Theme.surface)
                }
            }
            .steakForm()
            .scrollDismissesKeyboard(.interactively)
            .safeAreaPadding(.bottom, Layout.keyboardToolbarClearance)
            .disabled(isSaving)
            .navigationTitle("Dettagli piatto")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CancelButton(isDirty: isDirty) { dismiss() }
                        .disabled(isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView()
                            .accessibilityLabel("Salvataggio in corso")
                    } else {
                        Button("Analizza") { Task { await analyze() } }
                            .font(.steak(.body, weight: .semibold))
                            .navBarButtonTextSize()
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Fine") { focusedPhoto = nil }
                }
            }
        }
        .errorHaptic(when: saveError)
        .alert("Salvataggio non riuscito", isPresented: $saveError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(photos.count > 1 ? "Le foto non sono state salvate. Riprova." : "La foto non è stata salvata. Riprova.")
        }
        .interactiveDismissDisabled(isDirty || isSaving)
    }

    private func photoLabel(_ index: Int) -> String {
        photos.count > 1 ? "Foto \(index + 1) di \(photos.count)" : "Foto del piatto"
    }

    /// Writes every photo and its placeholder entry in one save. On failure nothing is kept:
    /// the inserts are rolled back and only the files written here are deleted.
    private func analyze() async {
        guard !isSaving else { return } // a double tap would queue every dish twice
        focusedPhoto = nil
        isSaving = true
        var written: [String] = []
        do {
            for photo in photos {
                let id = UUID()
                let filename = try DishPhotoStore.save(photo.jpeg, id: id)
                written.append(filename)

                let entry = FoodEntry(
                    name: "Foto del piatto",
                    calories: 0, protein: 0, carbs: 0, fat: 0, grams: 0,
                    mealType: photo.meal,
                    day: Calendar.current.startOfDay(for: photo.date),
                    origin: .photoAI
                )
                entry.createdAt = photo.date
                let analysis = DishAnalysis(id: id, photoFilename: filename, status: .queued)
                analysis.userDetail = photo.detail.trimmingCharacters(in: .whitespacesAndNewlines)
                analysis.chipKeys = ChipPicker.chips.map(\.key).filter(photo.chipKeys.contains)
                modelContext.insert(entry)
                entry.analysis = analysis
            }
            try modelContext.save()
        } catch {
            modelContext.rollback()
            written.forEach(DishPhotoStore.delete)
            isSaving = false
            saveError = true
            return
        }
        AnalysisEngine.shared.pump()
        await AnalysisNotifications.requestAuthorizationIfNeeded()
        dismiss()
        onSubmitted()
    }
}

// MARK: - Photo

private struct PhotoPreview: View {
    let image: UIImage
    let label: String
    let isCompact: Bool

    var body: some View {
        // The clear frame sets the size; the photo fills it without pushing the row wider.
        Color.clear
            .frame(height: isCompact ? 160 : 240)
            .frame(maxWidth: .infinity)
            .overlay {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            }
            .clipped()
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityAddTraits(.isImage)
    }
}

// MARK: - Chips

/// The five context chips, as toggles. Wraps onto more lines as the text grows.
private struct ChipPicker: View {
    @Binding var selection: Set<String>

    static let chips: [(key: String, title: String, spoken: String)] = [
        ("chip.fried", "Fritto", "Fritto"),
        ("chip.oilButter", "Con olio/burro", "Con olio o burro"),
        ("chip.sauce", "Con salsa", "Con salsa"),
        ("chip.half", "Ne ho mangiato metà", "Ne ho mangiato metà"),
        ("chip.large", "Porzione abbondante", "Porzione abbondante")
    ]

    var body: some View {
        FlowLayout(spacing: Layout.small) {
            ForEach(Self.chips, id: \.key) { chip in
                let isOn = selection.contains(chip.key)
                SelectableChip(title: chip.title, spoken: chip.spoken, isOn: isOn) {
                    if isOn { selection.remove(chip.key) } else { selection.insert(chip.key) }
                }
            }
        }
        .padding(.vertical, Layout.xSmall)
        .sensoryFeedback(.selection, trigger: selection)
    }
}
