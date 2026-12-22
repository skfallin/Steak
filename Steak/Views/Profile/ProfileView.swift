import SwiftUI
import SwiftData

struct ProfileView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(ToastCenter.self) private var toast
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .system
    @AppStorage(PanSounds.storageKey) private var hasPanSounds = true
    @Query private var profiles: [UserProfile]

    @State private var entryCount = 0
    @State private var showResetConfirm = false
    @State private var showWipeConfirm = false
    @State private var persistenceError: String?
    /// "Anthropic · Sonnet 5.6", or nil when the photo analysis is not configured.
    @State private var photoAnalysisSummary: String?
    @FocusState private var focusedField: Field?

    private enum Field {
        case name, height, weight, calorieGoal
    }

    private var profile: UserProfile? { profiles.first }

    var body: some View {
        NavigationStack {
            ZStack {
                AtmosphericBackground()

                Group {
                    if let profile {
                        content(profile)
                    } else {
                        ContentUnavailableView("Nessun profilo", systemImage: "person.crop.circle.badge.questionmark")
                    }
                }
            }
            .navigationTitle("Profilo")
            .tint(.steakTint)
            .toolbar {
                // Declared once here: one copy per number field would stack several "Fine" buttons.
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Fine") { focusedField = nil }
                    .font(.steak(.body, weight: .semibold))
                }
            }
        }
        .onAppear(perform: refreshEntryCount)
        .onAppear { photoAnalysisSummary = AIProviderSettings.currentSummary() }
        // Any save elsewhere (e.g. the undo toast's "Annulla") changes the count.
        .onReceive(NotificationCenter.default.publisher(for: ModelContext.didSave).receive(on: DispatchQueue.main)) { _ in
            refreshEntryCount()
        }
    }

    private func content(_ profile: UserProfile) -> some View {
        Form {
            Section {
                HStack(spacing: 20) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(profile.name.isEmpty ? "Il tuo profilo" : profile.name)
                            .font(.steak(.title2, weight: .bold))
                        (Text("\(Double(profile.dailyCalorieGoal).kcalText) kcal").font(.steakNumber(.subheadline, weight: .semibold))
                            + Text(" al giorno").font(.steak(.subheadline)))
                    }
                    .foregroundStyle(.white)
                    Spacer(minLength: 0)
                    SteakIllustration().frame(width: 90).rotationEffect(.degrees(10))
                }
                .padding(.vertical, 14)
            }
            .listRowBackground(Color.steakAccent)
            Group {
                appearanceSection
                soundSection
                profileSection(profile)
                planSection(profile)
                unitsSection(profile)
                photoAnalysisSection
                dataSection
                aboutSection
            }
            .listRowBackground(Theme.surface)
        }
        .steakForm()
        .sensoryFeedback(.selection, trigger: menuChoices(profile))
        // The decimal pad has no return key; scrolling ends editing and commits.
        .scrollDismissesKeyboard(.immediately)
        .contentMargins(.top, Layout.small, for: .scrollContent)
        .safeAreaPadding(.bottom, Layout.keyboardToolbarClearance)
    }

    // MARK: - Sections

    private var appearanceSection: some View {
        Section {
            Picker("Tema", selection: $appearance) {
                ForEach(AppAppearance.allCases) { option in
                    Text(option.label).tag(option)
                }
            }
            .pickerStyle(.menu)
        } header: {
            Text("Aspetto")
        } footer: {
            Text("Sistema segue l'aspetto del dispositivo.")
        }
    }

    private var soundSection: some View {
        Section {
            Toggle("Suoni della padella", isOn: $hasPanSounds)
        } header: {
            Text("Suoni")
        } footer: {
            Text("Si sentono quando tocchi o lanci la bistecca. Ogni tanto, quando apri il diario, sfrigola da sola. Con l'iPhone in silenzioso non suona nulla.")
        }
    }

    private func profileSection(_ profile: UserProfile) -> some View {
        Section("Profilo") {
            LabeledContent("Nome") {
                TextField("Nome", text: persistedBinding(profile, keyPath: \.name), prompt: Text("Facoltativo"))
                    .multilineTextAlignment(.trailing)
                    .focused($focusedField, equals: .name)
            }
            .contentShape(.rect)
            .onTapGesture { focusedField = .name }

            Picker("Sesso", selection: persistedBinding(profile, keyPath: \.sex)) {
                ForEach(Sex.allCases) { sex in
                    Text(sex.label).tag(sex)
                }
            }

            Picker("Età", selection: persistedBinding(profile, keyPath: \.age)) {
                ForEach(5...120, id: \.self) { Text("\($0)").tag($0) }
            }
            .pickerStyle(.menu)

            UnitAwareNumberField(
                label: "Altezza",
                current: Units.editableHeight(cm: profile.heightCm, system: profile.units),
                suffix: profile.units == .metric ? "cm" : "in",
                spokenUnit: profile.units == .metric ? "centimetri" : "pollici",
                commit: { text in
                    if let cm = Units.parseHeightToCm(text, system: profile.units), (80..<260).contains(cm) {
                        updateProfile(profile, keyPath: \.heightCm, value: cm)
                        return true
                    }
                    return false
                }
            )
            .focused($focusedField, equals: .height)

            UnitAwareNumberField(
                label: "Peso",
                current: Units.editableWeight(kg: profile.weightKg, system: profile.units),
                suffix: profile.units == .metric ? "kg" : "lb",
                spokenUnit: profile.units == .metric ? "chilogrammi" : "libbre",
                commit: { text in
                    if let kg = Units.parseWeightToKg(text, system: profile.units), (25..<500).contains(kg) {
                        updateProfile(profile, keyPath: \.weightKg, value: kg)
                        return true
                    }
                    return false
                }
            )
            .focused($focusedField, equals: .weight)
        }
    }

    private func planSection(_ profile: UserProfile) -> some View {
        Section("Piano") {
            Picker("Attività", selection: persistedBinding(profile, keyPath: \.activity)) {
                ForEach(ActivityLevel.allCases) { level in
                    Text(level.label).tag(level)
                }
            }

            Picker("Obiettivo", selection: persistedBinding(profile, keyPath: \.goal)) {
                ForEach(Goal.allCases) { goal in
                    Text(goal.label).tag(goal)
                }
            }

            LabeledContent("Mantenimento") {
                Text("\(CalorieCalculator.tdee(profile: profile).kcalText) kcal")
                    .font(.steakNumber(.body, weight: .medium))
                    .foregroundStyle(Theme.muted)
            }

            Toggle("Obiettivo personalizzato", isOn: Binding(
                get: { profile.manualCalorieGoal != nil },
                set: { on in
                    updateProfile(
                        profile,
                        keyPath: \.manualCalorieGoal,
                        value: on ? min(6000, max(1000, CalorieCalculator.dailyTarget(for: profile))) : nil
                    )
                }
            ))
            .toggleStyle(.stackedAtAccessibilitySizes)

            if let manual = profile.manualCalorieGoal {
                UnitAwareNumberField(
                    label: "Obiettivo giornaliero",
                    current: "\(manual)",
                    keyboard: .numberPad,
                    suffix: "kcal",
                    spokenUnit: "chilocalorie",
                    invalidMessage: "Inserisci un valore tra 1000 e 6000 kcal",
                    commit: { text in
                        guard profile.manualCalorieGoal != nil, // the toggle may have just been switched off
                              let kcal = Int(text.trimmingCharacters(in: .whitespacesAndNewlines)),
                              (1000...6000).contains(kcal) else { return false }
                        updateProfile(profile, keyPath: \.manualCalorieGoal, value: kcal)
                        return true
                    }
                )
                .font(.steakNumber(.body, weight: .semibold))
                .focused($focusedField, equals: .calorieGoal)
            } else {
                LabeledContent("Obiettivo giornaliero") {
                    Text("\(profile.dailyCalorieGoal) kcal")
                        .font(.steakNumber(.body, weight: .semibold))
                }
            }
        }
    }

    private func unitsSection(_ profile: UserProfile) -> some View {
        Section("Unità") {
            Picker("Misure", selection: persistedBinding(profile, keyPath: \.units)) {
                ForEach(UnitsSystem.allCases) { system in
                    Text(system.label).tag(system)
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        }
    }

    private var photoAnalysisSection: some View {
        Section("Analisi foto") {
            NavigationLink {
                PhotoAnalysisSettingsView()
                    .onDisappear { photoAnalysisSummary = AIProviderSettings.currentSummary() }
            } label: {
                VStack(alignment: .leading, spacing: Layout.xSmall) {
                    Text("Provider AI")
                    Text(photoAnalysisSummary ?? "Configura un provider AI in Impostazioni per analizzare le foto dei piatti.")
                        .font(.steak(.subheadline))
                        .foregroundStyle(Theme.muted)
                }
            }
        }
    }

    private var dataSection: some View {
        Section("Dati") {
            LabeledContent("Alimenti registrati") {
                Text("\(entryCount)")
                    .foregroundStyle(Theme.muted)
            }

            Button(role: .destructive) {
                showWipeConfirm = true
            } label: {
                Text("Elimina tutti gli alimenti")
            }

            Button(role: .destructive) {
                showResetConfirm = true
            } label: {
                Text("Azzera l'app e rifai la configurazione")
            }
        }
        .confirmationDialog(
            "Eliminare tutti gli alimenti registrati?",
            isPresented: $showWipeConfirm,
            titleVisibility: .visible
        ) {
            Button("Elimina tutto", role: .destructive) { wipeEntries() }
        } message: {
            Text("Tutta la cronologia degli alimenti verrà eliminata. Il profilo resta.")
        }
        .confirmationDialog(
            "Azzerare l'app?",
            isPresented: $showResetConfirm,
            titleVisibility: .visible
        ) {
            Button("Azzera tutto", role: .destructive) { resetAll() }
        } message: {
            Text("Profilo e cronologia verranno cancellati e la configurazione ripartirà da capo.")
        }
        .errorHaptic(when: persistenceError != nil)
        .alert("Dati non aggiornati", isPresented: Binding(
            get: { persistenceError != nil },
            set: { if !$0 { persistenceError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(persistenceError ?? "I dati non sono stati modificati. Riprova.")
        }
    }

    private var aboutSection: some View {
        Section("Info") {
            LabeledContent("Versione") {
                Text(appVersion).foregroundStyle(Theme.muted)
            }
            LabeledContent("Dati alimenti") {
                Link("Open Food Facts", destination: URL(string: "https://world.openfoodfacts.org")!)
            }
        }
    }

    // MARK: - Helpers

    /// Everything chosen from a menu; typed fields stay silent.
    private func menuChoices(_ profile: UserProfile) -> [AnyHashable] {
        [appearance, profile.sex, profile.age, profile.activity, profile.goal, profile.units]
    }

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        return version
    }

    private func persistedBinding<Value>(
        _ profile: UserProfile,
        keyPath: ReferenceWritableKeyPath<UserProfile, Value>
    ) -> Binding<Value> {
        Binding(
            get: { profile[keyPath: keyPath] },
            set: { updateProfile(profile, keyPath: keyPath, value: $0) }
        )
    }

    private func updateProfile<Value>(
        _ profile: UserProfile,
        keyPath: ReferenceWritableKeyPath<UserProfile, Value>,
        value: Value
    ) {
        profile[keyPath: keyPath] = value
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            persistenceError = "La modifica al profilo non è stata salvata. Riprova."
        }
    }

    private func wipeEntries() {
        dismissPendingUndo()
        AnalysisEngine.shared.cancelAll()
        if saveChangesOrRollback({
            for e in try modelContext.fetch(FetchDescriptor<FoodEntry>()) { modelContext.delete(e) }
        }) {
            DishPhotoStore.deleteAll()
            Haptics.success()
        }
    }

    private func resetAll() {
        dismissPendingUndo()
        AnalysisEngine.shared.cancelAll()
        if saveChangesOrRollback({
            for e in try modelContext.fetch(FetchDescriptor<FoodEntry>()) { modelContext.delete(e) }
            for p in profiles {
                modelContext.delete(p)
            }
        }) {
            DishPhotoStore.deleteAll()
            Haptics.success()
        }
    }

    /// A pending "Annulla" must not bring back an entry the user just wiped.
    private func dismissPendingUndo() {
        if let id = toast.current?.id { toast.dismiss(id: id) }
    }

    /// Returns whether the changes were saved.
    private func saveChangesOrRollback(_ changes: () throws -> Void) -> Bool {
        defer { refreshEntryCount() }
        do {
            try changes()
            try modelContext.save()
            return true
        } catch {
            modelContext.rollback()
            persistenceError = "I dati non sono stati modificati. Riprova."
            return false
        }
    }

    private func refreshEntryCount() {
        entryCount = (try? modelContext.fetchCount(FetchDescriptor<FoodEntry>())) ?? 0
    }
}

/// Profile number field. The draft starts from the current value in the user's units; the typed value
/// is committed when the field loses focus or the view disappears. `commit` returns whether it was accepted.
private struct UnitAwareNumberField: View {
    let label: String
    /// Editable text for the saved value, without the unit.
    let current: String
    var keyboard: UIKeyboardType = .decimalPad
    var suffix = ""
    /// Spoken after the value by VoiceOver, e.g. "chilocalorie".
    var spokenUnit = ""
    /// Shown under the field when `commit` rejects the typed value.
    var invalidMessage: String?
    let commit: (String) -> Bool

    /// `nil` shows `current`, so a value saved elsewhere (or a units switch) is never hidden by a stale draft.
    @State private var draft: String?
    @State private var isInvalid = false
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Layout.xSmall) {
            NumericField(
                label,
                text: Binding(get: { draft ?? current }, set: { draft = $0 }),
                suffix: suffix,
                spokenUnit: spokenUnit,
                keyboard: keyboard,
                prompt: ""
            )
            .focused($focused)
            if isInvalid, let invalidMessage {
                Text(invalidMessage)
                    .font(.steak(.footnote))
                    .foregroundStyle(.red)
            }
        }
        .onChange(of: focused) { _, isFocused in
            if isFocused {
                isInvalid = false
            } else {
                finish()
            }
        }
        .onDisappear { if focused { finish() } } // safety net: leaving the screen with the keyboard open must not lose the draft
    }

    private func finish() {
        guard let text = draft?.trimmingCharacters(in: .whitespacesAndNewlines) else { return }
        if text.isEmpty || text == current {
            draft = nil
        } else if commit(text) {
            draft = nil
            isInvalid = false
        } else if invalidMessage != nil {
            isInvalid = true // keep the draft so the user sees what to fix
        } else {
            draft = nil // no message to explain the rejection: fall back to the saved value
        }
    }
}
