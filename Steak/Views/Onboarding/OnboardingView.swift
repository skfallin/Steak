import SwiftUI
import SwiftData

struct OnboardingView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var step = 0
    @State private var name = ""
    @State private var sex: Sex = .male
    @State private var ageText = "25"
    @State private var weightText = ""
    @State private var heightText = ""
    @State private var activity: ActivityLevel = .moderate
    @State private var goal: Goal = .maintain
    @State private var persistenceError: String?

    private let steps = 8

    var body: some View {
        ZStack {
            background

            VStack(spacing: 0) {
                progressBar
                    .padding(.top, Layout.large)

                ScrollView {
                    switch step {
                    case 0: welcomeStep
                    case 1: nameStep
                    case 2: sexStep
                    case 3: ageStep
                    case 4: bodyStep
                    case 5: activityStep
                    case 6: goalStep
                    default: planStep
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .transition(.opacity.combined(with: .move(edge: .trailing)))

                navButtons
                    .padding(.horizontal, Layout.xxLarge)
                    .padding(.bottom, Layout.xxLarge)
            }
        }
        .animation(reduceMotion ? nil : .smooth(duration: 0.35), value: step)
        .alert("Profilo non salvato", isPresented: Binding(
            get: { persistenceError != nil },
            set: { if !$0 { persistenceError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(persistenceError ?? "Il profilo non è stato salvato. Riprova.")
        }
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
    }

    private var nameStep: some View {
        StepContainer(
            title: "Come ti chiami?",
            subtitle: nil
        ) {
            TextField("Il tuo nome", text: $name)
                .textFieldStyle(.plain)
                .font(.steak(.title2, weight: .medium))
                .multilineTextAlignment(.center)
                .padding(Layout.xLarge)
                .steakPanel(radius: 16)
        }
    }

    private var sexStep: some View {
        StepContainer(title: "Sesso biologico", subtitle: "Serve a stimare il tuo metabolismo.") {
            HStack(spacing: Layout.medium) {
                ForEach(Sex.allCases) { option in
                    optionCard(option.label, selected: sex == option) { sex = option }
                }
            }
        }
    }

    private var ageStep: some View {
        StepContainer(title: "Quanti anni hai?", subtitle: nil) {
            numberField("Età", text: $ageText)
        }
    }

    private var bodyStep: some View {
        StepContainer(title: "Altezza e peso", subtitle: "Servono a calcolare il tuo fabbisogno calorico.") {
            VStack(spacing: Layout.medium) {
                Text("Chilogrammi e centimetri. Puoi cambiare unità più tardi nel Profilo.")
                    .font(.steak(.caption))
                    .foregroundStyle(Theme.muted)

                numberField("Peso (kg)", text: $weightText)
                numberField("Altezza (cm)", text: $heightText)
            }
        }
    }

    private var activityStep: some View {
        StepContainer(title: "Livello di attività", subtitle: "Quanto ti muovi?") {
            VStack(spacing: Layout.small) {
                ForEach(ActivityLevel.allCases) { level in
                    selectRow(
                        title: level.label,
                        detail: level.detail,
                        selected: activity == level
                    ) { activity = level }
                }
            }
        }
    }

    private var goalStep: some View {
        StepContainer(title: "Qual è il tuo obiettivo?", subtitle: nil) {
            VStack(spacing: Layout.small) {
                ForEach(Goal.allCases) { option in
                    selectRow(
                        title: option.label,
                        detail: deltaText(option),
                        selected: goal == option
                    ) { goal = option }
                }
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
                        .animation(reduceMotion ? nil : .smooth, value: step)
                }
        }
        .frame(height: 8)
        .padding(.horizontal, Layout.section)
    }

    private var navButtons: some View {
        Group {
            HStack(spacing: Layout.medium) {
                if step > 0 {
                    Button {
                        withAnimation { step -= 1 }
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.steak(.title3, weight: .semibold))
                            .frame(width: 56, height: 56)
                    }
                    .buttonStyle(SteakButtonStyle(prominent: false))
                    .accessibilityLabel("Passo precedente")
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
    }

    private func optionCard(_ label: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.steak(.headline))
                .frame(maxWidth: .infinity)
                .frame(height: 64)
                .steakPanel(fill: selected ? Theme.blush : Theme.surface, radius: 16)
                .overlay {
                    if selected {
                        RoundedRectangle(cornerRadius: Layout.mediumCornerRadius)
                            .strokeBorder(Color.steakTint, lineWidth: 3)
                    }
                }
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
                    .font(.steak(.title3))
                    .foregroundStyle(selected ? Color.steakTint : Color.secondary)
            }
            .padding(Layout.large)
            .steakPanel(fill: selected ? Theme.blush : Theme.surface, radius: 16)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func numberField(_ placeholder: String, text: Binding<String>) -> some View {
        TextField(placeholder, text: text)
            .keyboardType(.decimalPad)
            .textFieldStyle(.plain)
            .font(.steak(.title2, weight: .medium))
            .multilineTextAlignment(.center)
            .padding(Layout.xLarge)
            .steakPanel(radius: 16)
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
        p.age = Int(ageText) ?? 25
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

    private var canAdvance: Bool {
        switch step {
        case 1: return !name.trimmingCharacters(in: .whitespaces).isEmpty
        case 2: return true
        case 3: return Int(ageText).map { (5...120).contains($0) } ?? false
        case 4:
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
            withAnimation { step += 1 }
        } else {
            finish()
        }
    }

    private func finish() {
        let profile = previewProfile
        profile.name = name.trimmingCharacters(in: .whitespaces)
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
                if let subtitle {
                    Text(subtitle)
                        .font(.steak(.body))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            content
                .padding(.horizontal, Layout.largeCornerRadius)
            Spacer(minLength: Layout.xxLarge)
        }
    }
}
