import SwiftUI
import SwiftData

struct ProfileView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(ToastCenter.self) private var toast
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .system
    @Query private var profiles: [UserProfile]

    @State private var entryCount = 0
    @State private var showResetConfirm = false
    @State private var showWipeConfirm = false
    @State private var persistenceError: String?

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
                    Button("Fine") {
                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    }
                    .font(.steak(.body, weight: .semibold))
                }
            }
        }
        .onAppear(perform: refreshEntryCount)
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
                profileSection(profile)
                planSection(profile)
                unitsSection(profile)
                dataSection
                aboutSection
            }
            .listRowBackground(Theme.surface)
        }
        .steakForm()
        // The decimal pad has no return key; scrolling ends editing and commits.
        .scrollDismissesKeyboard(.immediately)
        .contentMargins(.top, Layout.small, for: .scrollContent)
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

    private func profileSection(_ profile: UserProfile) -> some View {
        Section("Profilo") {
            HStack {
                Text("Nome")
                Spacer()
                TextField("Nome", text: persistedBinding(profile, keyPath: \.name))
                    .multilineTextAlignment(.trailing)
            }

            Picker("Sesso", selection: persistedBinding(profile, keyPath: \.sex)) {
                ForEach(Sex.allCases) { sex in
                    Text(sex.label).tag(sex)
                }
            }

            Stepper(value: persistedBinding(profile, keyPath: \.age), in: 5...120) {
                HStack {
                    Text("Età")
                    Spacer()
                    Text("\(profile.age)")
                        .foregroundStyle(Theme.muted)
                }
            }

            UnitAwareNumberField(
                label: "Altezza",
                value: profile.heightCm,
                display: { Units.displayHeight(cm: $0, system: profile.units) },
                commit: { text in
                    if let cm = Units.parseHeightToCm(text, system: profile.units), (80..<260).contains(cm) {
                        updateProfile(profile, keyPath: \.heightCm, value: cm)
                        return true
                    }
                    return false
                }
            )

            UnitAwareNumberField(
                label: "Peso",
                value: profile.weightKg,
                display: { Units.displayWeight(kg: $0, system: profile.units) },
                commit: { text in
                    if let kg = Units.parseWeightToKg(text, system: profile.units), (25..<500).contains(kg) {
                        updateProfile(profile, keyPath: \.weightKg, value: kg)
                        return true
                    }
                    return false
                }
            )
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

            if let manual = profile.manualCalorieGoal {
                UnitAwareNumberField(
                    label: "Obiettivo giornaliero",
                    value: Double(manual),
                    display: { "\(Int($0))" },
                    prefill: { "\(Int($0))" },
                    keyboard: .numberPad,
                    suffix: "kcal",
                    spokenUnit: "chilocalorie",
                    invalidMessage: "Inserisci un valore tra 1000 e 6000 kcal",
                    font: .steakNumber(.body, weight: .semibold),
                    commit: { text in
                        guard profile.manualCalorieGoal != nil, // the toggle may have just been switched off
                              let kcal = Int(text.trimmingCharacters(in: .whitespacesAndNewlines)),
                              (1000...6000).contains(kcal) else { return false }
                        updateProfile(profile, keyPath: \.manualCalorieGoal, value: kcal)
                        return true
                    }
                )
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
        saveChangesOrRollback {
            try modelContext.delete(model: FoodEntry.self)
        }
    }

    private func resetAll() {
        dismissPendingUndo()
        saveChangesOrRollback {
            try modelContext.delete(model: FoodEntry.self)
            for p in profiles {
                modelContext.delete(p)
            }
        }
    }

    /// A pending "Annulla" must not bring back an entry the user just wiped.
    private func dismissPendingUndo() {
        if let id = toast.current?.id { toast.dismiss(id: id) }
    }

    private func saveChangesOrRollback(_ changes: () throws -> Void) {
        do {
            try changes()
            try modelContext.save()
        } catch {
            modelContext.rollback()
            persistenceError = "I dati non sono stati modificati. Riprova."
        }
        refreshEntryCount()
    }

    private func refreshEntryCount() {
        entryCount = (try? modelContext.fetchCount(FetchDescriptor<FoodEntry>())) ?? 0
    }
}

/// Numeric field showing the current value in the user's units. Tapping it selects the value
/// (kcal: `prefill`) or clears it (height/weight); the typed value is committed when the field loses focus,
/// when "Fine" is tapped, or when the view disappears. `commit` returns whether the value was accepted.
private struct UnitAwareNumberField: View {
    let label: String
    let value: Double
    let display: (Double) -> String
    /// Editable text for the current value, when it can be typed back as is (no unit in it).
    var prefill: ((Double) -> String)?
    var keyboard: UIKeyboardType = .decimalPad
    var suffix = ""
    /// Spoken after the value by VoiceOver, e.g. "chilocalorie".
    var spokenUnit = ""
    /// Shown under the field when `commit` rejects the typed value.
    var invalidMessage: String?
    var font: Font = .steak(.body)
    let commit: (String) -> Bool

    @State private var draft = ""
    @State private var isInvalid = false
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Layout.xSmall) {
            LabeledContent {
                HStack(spacing: Layout.xSmall) {
                    TextField("", text: $draft, prompt: Text(display(value)).foregroundStyle(Theme.ink))
                        .font(font)
                        .keyboardType(keyboard)
                        .multilineTextAlignment(.trailing)
                        .focused($focused)
                        .padding(.horizontal, Layout.small)
                        .padding(.vertical, Layout.xSmall)
                        .background(Theme.blush.opacity(0.6), in: .rect(cornerRadius: 10))
                        .accessibilityLabel(label)
                        .accessibilityValue(spokenValue)
                        .onReceive(NotificationCenter.default.publisher(for: UITextField.textDidBeginEditingNotification)) { note in
                            guard focused, let field = note.object as? UITextField else { return }
                            DispatchQueue.main.async { field.selectAll(nil) }
                        }
                    if !suffix.isEmpty {
                        Text(suffix).font(font).foregroundStyle(Theme.muted)
                            .accessibilityHidden(true)
                    }
                }
            } label: {
                Text(label).accessibilityHidden(true)
            }
            if isInvalid, let invalidMessage {
                Text(invalidMessage)
                    .font(.steak(.footnote))
                    .foregroundStyle(.red)
            }
        }
        .onChange(of: focused) { _, isFocused in
            if isFocused {
                isInvalid = false
                if draft.isEmpty, let prefill { draft = prefill(value) }
            } else {
                finish()
            }
        }
        .onDisappear { if focused { finish() } } // safety net: leaving the screen with the keyboard open must not lose the draft
    }

    private var spokenValue: String {
        let text = draft.isEmpty ? display(value) : draft
        return spokenUnit.isEmpty ? text : "\(text) \(spokenUnit)"
    }

    private func finish() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty || text == prefill?(value) {
            draft = ""
        } else if commit(text) {
            draft = ""
            isInvalid = false
        } else if invalidMessage != nil {
            isInvalid = true // keep the draft so the user sees what to fix
        } else {
            draft = "" // no message to explain the rejection: fall back to the saved value
        }
    }
}
