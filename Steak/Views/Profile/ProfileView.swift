import SwiftUI
import SwiftData

struct ProfileView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .system
    @Query private var profiles: [UserProfile]
    @Query private var allEntries: [FoodEntry]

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
        }
    }

    private func content(_ profile: UserProfile) -> some View {
        Form {
            Section {
                HStack(spacing: 20) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(profile.name.isEmpty ? "Il tuo profilo" : profile.name)
                            .font(.steak(.title2, weight: .bold))
                        Text("\(Double(profile.dailyCalorieGoal).kcalText) kcal al giorno")
                            .font(.steak(.subheadline))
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
                    }
                }
            )

            UnitAwareNumberField(
                label: "Peso",
                value: profile.weightKg,
                display: { Units.displayWeight(kg: $0, system: profile.units) },
                commit: { text in
                    if let kg = Units.parseWeightToKg(text, system: profile.units), (25..<500).contains(kg) {
                        updateProfile(profile, keyPath: \.weightKg, value: kg)
                    }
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
                    .foregroundStyle(Theme.muted)
            }

            Toggle("Obiettivo personalizzato", isOn: Binding(
                get: { profile.manualCalorieGoal != nil },
                set: { on in
                    updateProfile(
                        profile,
                        keyPath: \.manualCalorieGoal,
                        value: on ? CalorieCalculator.dailyTarget(for: profile) : nil
                    )
                }
            ))

            if let manual = profile.manualCalorieGoal {
                UnitAwareNumberField(
                    label: "Obiettivo giornaliero",
                    value: Double(manual),
                    display: { "\(Int($0))" },
                    keyboard: .numberPad,
                    suffix: "kcal",
                    commit: { text in
                        if let kcal = Int(text.trimmingCharacters(in: .whitespaces)), (1000...6000).contains(kcal) {
                            updateProfile(profile, keyPath: \.manualCalorieGoal, value: kcal)
                        }
                    }
                )
            } else {
                LabeledContent("Obiettivo giornaliero") {
                    Text("\(profile.dailyCalorieGoal) kcal")
                        .font(.steak(.body, weight: .semibold))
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
                Text("\(allEntries.count)")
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
        for entry in allEntries {
            modelContext.delete(entry)
        }
        saveChangesOrRollback()
    }

    private func resetAll() {
        for entry in allEntries {
            modelContext.delete(entry)
        }
        for p in profiles {
            modelContext.delete(p)
        }
        saveChangesOrRollback()
    }

    private func saveChangesOrRollback() {
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            persistenceError = "I dati non sono stati modificati. Riprova."
        }
    }
}

/// Numeric field whose placeholder is the current value in the user's units;
/// a typed value is committed when the field loses focus.
private struct UnitAwareNumberField: View {
    let label: String
    let value: Double
    let display: (Double) -> String
    var keyboard: UIKeyboardType = .decimalPad
    var suffix = ""
    let commit: (String) -> Void

    @State private var draft = ""
    @FocusState private var focused: Bool

    var body: some View {
        LabeledContent(label) {
            HStack(spacing: Layout.xSmall) {
                TextField("", text: $draft, prompt: Text(display(value)).foregroundStyle(Theme.muted))
                    .keyboardType(keyboard)
                    .multilineTextAlignment(.trailing)
                    .focused($focused)
                    .accessibilityLabel(label)
                    .accessibilityValue(draft.isEmpty ? display(value) : draft)
                if !suffix.isEmpty {
                    Text(suffix).foregroundStyle(Theme.muted)
                }
            }
        }
        .onChange(of: focused) { _, isFocused in
            guard !isFocused, !draft.isEmpty else { return }
            commit(draft)
            draft = ""
        }
    }
}
