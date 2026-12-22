import SwiftUI
import SwiftData

struct OnboardingView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    // Taller than one heading line, so a line under a bar edge fades out instead of showing only half its height.
    @ScaledMetric(relativeTo: .title) private var fadeHeight: CGFloat = 40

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
    @State private var isFinishing = false
    @FocusState private var focus: Field?

    private enum Field {
        case name, weight, height
    }

    private let steps = 4

    var body: some View {
        ZStack {
            background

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
                .scrollEdgeEffectStyle(.soft, for: .vertical)
                .safeAreaPadding(.bottom, focus == nil ? 0 : Layout.keyboardToolbarClearance)
                .id(step)
                .transition(pageTransition)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // Bars, not overlays: the pages scroll under them instead of being cut. Solid paper, because on flat paper
            // the soft edge blur is invisible and the text would collide with the bars.
            .safeAreaBar(edge: .top, spacing: 0) {
                progressBar
                    .padding(.vertical, Layout.large)
                    .frame(maxWidth: .infinity)
                    .background(Theme.paper.ignoresSafeArea(edges: .top))
                    .overlay(alignment: .bottom) { paperFade(.top) }
            }
            .safeAreaBar(edge: .bottom, spacing: 0) {
                // While typing the keyboard's "Fine" pill takes this spot: the fields get the room instead.
                if focus == nil {
                    navButtons
                        .padding(.horizontal, Layout.xxLarge)
                        .padding(.top, Layout.medium)
                        .padding(.bottom, Layout.xxLarge)
                        .frame(maxWidth: .infinity)
                        .background(Theme.paper.ignoresSafeArea(edges: .bottom))
                        .overlay(alignment: .top) { paperFade(.bottom) }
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
        .errorHaptic(when: persistenceError != nil)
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
                // Built like Peso and Altezza, so "facoltativo" stays visible while typing.
                LabeledContent {
                    TextField("Nome", text: $name, prompt: Text(""))
                        .textContentType(.givenName)
                        .textInputAutocapitalization(.words)
                        .multilineTextAlignment(.trailing)
                        .submitLabel(.next)
                        .onSubmit { focus = .weight }
                        .focused($focus, equals: .name)
                        .accessibilityLabel("Nome (facoltativo)")
                } label: {
                    Text("Nome (facoltativo)")
                        .font(.steak(.body))
                        .layoutPriority(1) // the label stays on one line, the field takes what is left
                        .accessibilityHidden(true)
                }
                .labeledContentStyle(.stackedAtAccessibilitySizes)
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
                    // A real menu Picker opens scrolled to the current age (a Menu wrapping a Picker lists from 5).
                    // Outside a Form it drops its label, so "Età" is drawn behind it.
                    // shortcut: only the value opens the menu (the UIKit menu button ignores buttonSizing here), move the panel into a Form if the whole row must be tappable.
                    Picker("Età", selection: $age) {
                        ForEach(5...120, id: \.self) { Text("\($0)").accessibilityLabel("\($0) anni").tag($0) }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .sensoryFeedback(.selection, trigger: age)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .formRow()
                    .background(alignment: .leading) {
                        Text("Età")
                            .foregroundStyle(Theme.ink)
                            .padding(.leading, Layout.large)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }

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
                    SectionHeader("Quanto ti muovi?")
                        .padding(.bottom, Layout.xSmall)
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
                    SectionHeader("Qual è il tuo obiettivo?")
                        .padding(.bottom, Layout.xSmall)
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
        StepContainer(title: "Il tuo obiettivo giornaliero", subtitle: "Calcolato con la formula Mifflin\u{2011}St\u{00A0}Jeor. Puoi cambiarlo quando vuoi.") {
            VStack(spacing: Layout.large) {
                Text("\(previewTarget)")
                    .font(.steakNumber(.largeTitle).monospacedDigit())
                    .contentTransition(.numericText())
                Text("kcal al giorno")
                    .foregroundStyle(Theme.muted)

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

    /// A paper fade off a bar's inner edge, a heading line tall, so the text scrolling under it fades instead of being sliced.
    private func paperFade(_ edge: VerticalEdge) -> some View {
        // A short solid band hides the line right at the bar edge; the rest fades over about a line.
        LinearGradient(
            stops: [.init(color: Theme.paper, location: 0), .init(color: Theme.paper, location: 0.3), .init(color: Theme.paper.opacity(0), location: 1)],
            startPoint: edge == .top ? .top : .bottom,
            endPoint: edge == .top ? .bottom : .top
        )
        .frame(height: fadeHeight)
        .offset(y: edge == .top ? fadeHeight : -fadeHeight)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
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
                    .contentTransition(.identity) // a blended swap garbles the word mid-step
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

    private func optionCard(_ label: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.steak(.headline))
                .multilineTextAlignment(.center)
                .padding(.horizontal, Layout.medium)
                .frame(maxWidth: .infinity, minHeight: 64)
                .selectionPanel(selected: selected)
        }
        .buttonStyle(PressableRowStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func selectRow(title: String, detail: String, selected: Bool, action: @escaping () -> Void) -> some View {
        // At accessibility sizes the indicator goes under the text, so long titles never break mid-word.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Layout.small))
            : AnyLayout(HStackLayout())
        return Button(action: action) {
            layout {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.steak(.headline))
                    Text(detail).font(.steak(.subheadline)).foregroundStyle(Theme.muted)
                }
                Spacer()
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selected ? Color.steakTint : Theme.muted)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Layout.large)
            .selectionPanel(selected: selected)
        }
        .buttonStyle(PressableRowStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func summaryRow(_ label: String, value: String) -> some View {
        LabeledContent {
            Text(value)
                .font(.steak(.subheadline, weight: .semibold))
                .foregroundStyle(Theme.ink)
        } label: {
            Text(label).foregroundStyle(Theme.muted)
        }
        .font(.steak(.subheadline))
        .labeledContentStyle(.stackedAtAccessibilitySizes)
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
        guard !isFinishing else { return }
        isFinishing = true
        let profile = previewProfile
        profile.name = name.trimmingCharacters(in: .whitespacesAndNewlines) // empty is fine: the Profile shows its fallback
        profile.units = .metric
        profile.hasCompletedOnboarding = true
        modelContext.insert(profile)
        do {
            try modelContext.save()
            Haptics.success()
        } catch {
            modelContext.rollback()
            isFinishing = false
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
                // The page title, so a size above the in-page SectionHeaders: never smaller than the subtitle.
                Text(title)
                    .font(.steak(.title, weight: .bold))
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                if let subtitle {
                    Text(subtitle)
                        .font(.steak(.body))
                        .foregroundStyle(Theme.muted)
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
