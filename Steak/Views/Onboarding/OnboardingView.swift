import SwiftUI
import SwiftData

struct OnboardingView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var step = 0
    /// Direction of the last step change: pages slide in from the side they move toward.
    @State private var isForward = true
    @State private var name = ""
    @State private var sex: Sex = .male
    @State private var age = 25
    @State private var weightText = ""
    @State private var heightText = ""
    @State private var activity: ActivityLevel = .moderate
    @State private var goal: Goal = .maintain
    @State private var persistenceError: String?
    @FocusState private var focus: Field?

    private enum Field {
        case name, weight, height
    }

    private let steps = 4

    var body: some View {
        ZStack {
            background

            VStack(spacing: 0) {
                progressBar
                    .padding(.top, Layout.large)

                // ZStack, not VStack: during the transition the old and new pages overlap instead of stacking.
                ZStack {
                    ScrollView {
                        switch step {
                        case 0: welcomeStep
                        case 1: aboutStep
                        case 2: activityStep
                        default: planStep
                        }
                    }
                    .scrollDismissesKeyboard(.immediately)
                    .safeAreaPadding(.bottom, focus == nil ? 0 : Layout.keyboardToolbarClearance)
                    .id(step)
                    .transition(pageTransition)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                // While typing the keyboard's "Fine" pill takes this spot: the fields get the room instead.
                if focus == nil {
                    navButtons
                        .padding(.horizontal, Layout.xxLarge)
                        .padding(.bottom, Layout.xxLarge)
                }
            }
        }
        .animation(.smooth(duration: 0.35), value: step)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                // The decimal pad has no return key: from weight the button moves on to height.
                if focus == .weight {
                    Button("Avanti") { focus = .height }
                } else {
                    Button("Fine") { focus = nil }
                }
            }
        }
        .alert("Profilo non salvato", isPresented: Binding(
            get: { persistenceError != nil },
            set: { if !$0 { persistenceError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(persistenceError ?? "Il profilo non è stato salvato. Riprova.")
        }
    }

    private var pageTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .move(edge: isForward ? .trailing : .leading),
            removal: .move(edge: isForward ? .leading : .trailing)
        )
        .combined(with: .opacity)
    }

    // MARK: - Steps

    private var welcomeStep: some View {
        VStack(spacing: Layout.xLarge) {
            SteakIllustration()
                .frame(maxWidth: 260)
                .rotationEffect(.degrees(-8))
                .padding(.top, 48)
                .padding(.bottom, 16)

            Text("steak.")
                .font(.steakNumber(.largeTitle))
                .foregroundStyle(Color.steakTint)

            Text("Segna quello che mangi.\nRaggiungi i tuoi obiettivi.")
                .font(.steak(.body))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, Layout.xxLarge)
    }

    private var aboutStep: some View {
        StepContainer(title: "Su di te", subtitle: "Servono a calcolare il tuo fabbisogno calorico.") {
            VStack(spacing: Layout.large) {
                TextField("Nome", text: $name, prompt: Text("Nome (facoltativo)"))
                    .textContentType(.givenName)
                    .textInputAutocapitalization(.words)
                    .submitLabel(.next)
                    .onSubmit { focus = .weight }
                    .focused($focus, equals: .name)
                    .formRow()
                    .contentShape(.rect)
                    .onTapGesture { focus = .name }
                    .steakPanel(radius: Layout.smallCornerRadius)

                optionStack {
                    ForEach(Sex.allCases) { option in
                        optionCard(option.label, selected: sex == option) { sex = option }
                    }
                }
                .sensoryFeedback(.selection, trigger: sex)

                VStack(spacing: 0) {
                    LabeledContent {
                        // Empty title: the menu button would otherwise read its title plus the label ("Età, Età").
                        Picker("", selection: $age) {
                            ForEach(5...120, id: \.self) { Text("\($0)").tag($0) }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .accessibilityLabel("Età")
                        .accessibilityValue("\(age) anni")
                    } label: {
                        Text("Età").accessibilityHidden(true)
                    }
                    .formRow()

                    Divider().padding(.leading, Layout.large)

                    NumericField("Peso", text: $weightText, suffix: "kg", spokenUnit: "chilogrammi")
                        .focused($focus, equals: .weight)
                        .formRow()

                    Divider().padding(.leading, Layout.large)

                    NumericField("Altezza", text: $heightText, suffix: "cm", spokenUnit: "centimetri")
                        .focused($focus, equals: .height)
                        .formRow()
                }
                .labeledContentStyle(.stackedAtAccessibilitySizes)
                .steakPanel(radius: Layout.smallCornerRadius)

                Text("Chilogrammi e centimetri. Puoi cambiare unità più tardi nel Profilo.")
                    .font(.steak(.caption))
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private var activityStep: some View {
        StepContainer(title: "Attività e obiettivo", subtitle: nil) {
            VStack(alignment: .leading, spacing: Layout.section) {
                VStack(alignment: .leading, spacing: Layout.small) {
                    groupHeader("Quanto ti muovi?")
                    ForEach(ActivityLevel.allCases) { level in
                        selectRow(
                            title: level.label,
                            detail: level.detail,
                            selected: activity == level
                        ) { activity = level }
                    }
                }
                .sensoryFeedback(.selection, trigger: activity)

                VStack(alignment: .leading, spacing: Layout.small) {
                    groupHeader("Qual è il tuo obiettivo?")
                    ForEach(Goal.allCases) { option in
                        selectRow(
                            title: option.label,
                            detail: deltaText(option),
                            selected: goal == option
                        ) { goal = option }
                    }
                }
                .sensoryFeedback(.selection, trigger: goal)
            }
        }
    }

    private var planStep: some View {
        StepContainer(title: "Il tuo obiettivo giornaliero", subtitle: "Calcolato con la formula Mifflin-St Jeor. Puoi cambiarlo quando vuoi.") {
            VStack(spacing: Layout.large) {
                Text("\(previewTarget)")
                    .font(.steakNumber(.largeTitle).monospacedDigit())
                    .contentTransition(.numericText())
                Text("kcal al giorno")
                    .foregroundStyle(.secondary)

                VStack(spacing: Layout.small) {
                    summaryRow("Mantenimento", value: "\(previewTDEE.kcalText) kcal")
                    summaryRow("Obiettivo", value: goal.label)
                }
                .padding(Layout.large)
                .steakPanel(fill: Theme.blush, radius: 20)
            }
        }
    }

    // MARK: - Pieces

    private var background: some View {
        AtmosphericBackground()
    }

    private var progressBar: some View {
        GeometryReader { geo in
            Capsule()
                .fill(Theme.blush)
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(Color.steakTint)
                        .frame(width: geo.size.width * CGFloat(step + 1) / CGFloat(steps))
                }
        }
        .frame(height: 8)
        .padding(.horizontal, Layout.section)
        .accessibilityElement()
        .accessibilityLabel("Avanzamento")
        .accessibilityValue("Passo \(step + 1) di \(steps)")
    }

    private var navButtons: some View {
        HStack(spacing: Layout.medium) {
            if step > 0 {
                Button {
                    go(to: step - 1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.title3.weight(.semibold))
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.circle)
                .accessibilityLabel("Indietro")
            }

            Button {
                advance()
            } label: {
                Text(step == steps - 1 ? "Inizia" : (step == 0 ? "Cominciamo" : "Continua"))
                    .font(.steak(.headline))
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
            }
            .buttonStyle(SteakButtonStyle())
            .tint(.steakTint)
            .disabled(!canAdvance)
        }
    }

    /// Side by side; stacked at accessibility sizes so the labels never truncate.
    private func optionStack<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Layout.medium))
            : AnyLayout(HStackLayout(spacing: Layout.medium))
        return layout(content)
    }

    private func groupHeader(_ text: String) -> some View {
        Text(text)
            .font(.steak(.title3, weight: .semibold))
            .accessibilityAddTraits(.isHeader)
            .padding(.bottom, Layout.xSmall)
    }

    private func optionCard(_ label: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.steak(.headline))
                .multilineTextAlignment(.center)
                .padding(.horizontal, Layout.medium)
                .frame(maxWidth: .infinity, minHeight: 64)
                .selectionPanel(selected: selected)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func selectRow(title: String, detail: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.steak(.headline))
                    Text(detail).font(.steak(.subheadline)).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selected ? Color.steakTint : Color.secondary)
                    .accessibilityHidden(true)
            }
            .padding(Layout.large)
            .selectionPanel(selected: selected)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func summaryRow(_ label: String, value: String) -> some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(value).font(.steak(.subheadline, weight: .semibold))
        }
        .font(.steak(.subheadline))
    }

    // MARK: - Logic

    private var previewProfile: UserProfile {
        let p = UserProfile()
        p.sex = sex
        p.age = age
        p.heightCm = Units.parseHeightToCm(heightText, system: .metric) ?? 175
        p.weightKg = Units.parseWeightToKg(weightText, system: .metric) ?? 70
        p.activity = activity
        p.goal = goal
        return p
    }

    private var previewTDEE: Double {
        let value = CalorieCalculator.tdee(profile: previewProfile)
        return value.isFinite ? value : 0
    }
    private var previewTarget: Int { CalorieCalculator.dailyTarget(for: previewProfile) }

    /// Only the body measures gate a step: the name is optional.
    private var canAdvance: Bool {
        switch step {
        case 1:
            return (Units.parseWeightToKg(weightText, system: .metric).map { (25..<500).contains($0) } ?? false)
                && (Units.parseHeightToCm(heightText, system: .metric).map { (80..<260).contains($0) } ?? false)
        default: return true
        }
    }

    private func deltaText(_ goal: Goal) -> String {
        switch goal {
        case .lose: return "−500 kcal al giorno"
        case .maintain: return "Resta al mantenimento"
        case .gain: return "+300 kcal al giorno"
        }
    }

    private func advance() {
        if step < steps - 1 {
            go(to: step + 1)
        } else {
            finish()
        }
    }

    private func go(to newStep: Int) {
        focus = nil
        let forward = newStep > step
        guard forward != isForward else { step = newStep; return }
        // The outgoing page keeps the transition from its last render, so let it re-render
        // with the new direction before it is removed (otherwise it exits on the wrong edge).
        isForward = forward
        Task { step = newStep }
    }

    private func finish() {
        let profile = previewProfile
        profile.name = name.trimmingCharacters(in: .whitespacesAndNewlines) // empty is fine: the Profile shows its fallback
        profile.units = .metric
        profile.hasCompletedOnboarding = true
        modelContext.insert(profile)
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            persistenceError = "Il profilo non è stato salvato. Riprova."
        }
    }
}

private struct StepContainer<Content: View>: View {
    let title: String
    let subtitle: String?
    @ViewBuilder let content: Content

    init(title: String, subtitle: String?, @ViewBuilder content: () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.content = content()
    }

    var body: some View {
        VStack(spacing: Layout.xxLarge) {
            Spacer(minLength: Layout.xxLarge)
            VStack(spacing: Layout.small) {
                Text(title)
                    .font(.steak(.largeTitle, weight: .bold))
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                if let subtitle {
                    Text(subtitle)
                        .font(.steak(.body))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(.horizontal, Layout.xxLarge)
            content
                .padding(.horizontal, Layout.largeCornerRadius)
            Spacer(minLength: Layout.xxLarge)
        }
    }
}

private extension View {
    /// One row of the "Su di te" card: the same insets and tap height as a Form row.
    func formRow() -> some View {
        padding(.horizontal, Layout.large)
            .padding(.vertical, Layout.medium)
            .frame(minHeight: 52)
    }

    /// Selected fill plus a tint border drawn with the panel's own radius, so the two corners stay concentric.
    func selectionPanel(selected: Bool) -> some View {
        steakPanel(fill: selected ? Theme.blush : Theme.surface, radius: Layout.smallCornerRadius)
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: Layout.smallCornerRadius)
                        .strokeBorder(Color.steakTint, lineWidth: 3)
                }
            }
    }
}
