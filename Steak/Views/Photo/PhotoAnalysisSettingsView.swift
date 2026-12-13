import SwiftUI

/// Provider, model and API key for the photo analysis. Pushed from Profilo and embedded in the
/// "not configured" sheet of the Add tab. The key goes straight to the Keychain and is never shown again.
struct PhotoAnalysisSettingsView: View {
    /// Shown above the fields when the screen opens because the analysis is not configured yet.
    var explanation: String?

    @State private var settings = AIProviderSettings.load(from: .standard)
    @State private var hasKey = false
    @State private var keyDraft = ""
    @State private var isReplacingKey = false
    @State private var isConfirmingRemoval = false
    @State private var keyError: String?
    @FocusState private var focusedField: Field?

    private enum Field { case baseURL, model, key }

    private let keychain = KeychainStore()

    var body: some View {
        Form {
            Group {
                if let explanation {
                    Section {
                        Text(explanation)
                            .font(.steak(.subheadline))
                            .foregroundStyle(Theme.muted)
                    }
                }
                providerSection
                keySection
            }
            .listRowBackground(Theme.surface)
        }
        .steakForm()
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Analisi foto")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: refreshKeyState)
        .onChange(of: settings) { _, new in new.save(to: .standard) }
        .onChange(of: settings.kind) { _, _ in
            keyDraft = ""
            isReplacingKey = false
            refreshKeyState()
        }
        .confirmationDialog("Rimuovere la chiave API?", isPresented: $isConfirmingRemoval, titleVisibility: .visible) {
            Button("Rimuovi chiave", role: .destructive) {
                keychain.delete(account: settings.keychainAccount)
                refreshKeyState()
            }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("Senza chiave le foto dei piatti non vengono analizzate.")
        }
    }

    // MARK: - Sections

    private var providerSection: some View {
        Section("Provider") {
            Picker("Provider", selection: $settings.kind) {
                Text("Anthropic").tag(AIProviderKind.anthropic)
                Text("Compatibile OpenAI").tag(AIProviderKind.openAICompatible)
            }

            switch settings.kind {
            case .anthropic:
                Picker("Modello", selection: $settings.anthropicModel) {
                    Text("Sonnet 5.5").tag(AnthropicModel.sonnet)
                    Text("Haiku 5.5").tag(AnthropicModel.haiku)
                }
            case .openAICompatible:
                TextField("URL base", text: $settings.baseURL, prompt: Text(verbatim: "https://"))
                    .keyboardType(.URL)
                    .textContentType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focusedField, equals: .baseURL)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .model }
                    .accessibilityLabel("URL base")
                TextField("Nome modello", text: $settings.customModel)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focusedField, equals: .model)
                    .submitLabel(.done)
                    .accessibilityLabel("Nome modello")
            }
        }
    }

    private var keySection: some View {
        Section {
            if hasKey && !isReplacingKey {
                Label {
                    Text("Chiave salvata nel portachiavi")
                } icon: {
                    Image(systemName: "lock.fill").foregroundStyle(Color.steakTint)
                }
                // The icon is decorative; without this the row reads "Blocca".
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Chiave salvata nel portachiavi")
                Button("Sostituisci chiave") {
                    isReplacingKey = true
                    focusedField = .key
                }
                Button("Rimuovi chiave", role: .destructive) { isConfirmingRemoval = true }
            } else {
                SecureField("Chiave API", text: $keyDraft, prompt: Text("Incolla la chiave API"))
                    .textContentType(.password)
                    .accessibilityLabel("Chiave API") // the prompt alone left the field unlabelled
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focusedField, equals: .key)
                    .submitLabel(.done)
                    .onSubmit(saveKey)
                Button("Salva chiave", action: saveKey)
                    .disabled(trimmedDraft.isEmpty)
                if isReplacingKey {
                    Button("Annulla") {
                        keyDraft = ""
                        isReplacingKey = false
                    }
                }
            }
        } header: {
            if settings.kind == .openAICompatible {
                Text("Chiave API (facoltativa)")
                    .accessibilityLabel("Chiave API, facoltativa")
            } else {
                Text("Chiave API")
            }
        } footer: {
            VStack(alignment: .leading, spacing: Layout.medium) {
                if let message = keyError ?? issueMessage {
                    Label(message, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(Color.steakTint)
                }
                Text("Foto e dettagli vengono inviati solo al provider che hai scelto. La chiave API resta nel portachiavi del telefono e nessun server di Steak è coinvolto.")
            }
            .font(.steak(.footnote))
        }
    }

    // MARK: - Key

    private var trimmedDraft: String { keyDraft.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func saveKey() {
        guard !trimmedDraft.isEmpty else { return }
        do {
            try keychain.save(trimmedDraft, account: settings.keychainAccount)
            keyError = nil
            isReplacingKey = false
            focusedField = nil
        } catch {
            keyError = "La chiave non è stata salvata. Riprova."
        }
        // The draft never outlives the attempt, so the key is not kept in memory or shown again.
        keyDraft = ""
        refreshKeyState()
    }

    private func refreshKeyState() {
        hasKey = keychain.read(account: settings.keychainAccount) != nil
    }

    private var issueMessage: String? {
        switch settings.issue(hasKey: hasKey) {
        case nil: nil
        case .missingKey: "Inserisci la chiave API per usare Anthropic."
        case .missingBaseURL: "Inserisci l'URL base del server."
        case .invalidBaseURL: "L'URL base non è valido. Deve iniziare con https:// o http://."
        case .insecureRemoteURL: "Usa HTTPS per indirizzi esterni. HTTP è ammesso solo sulla rete locale."
        case .missingModel: "Inserisci il nome del modello."
        }
    }
}

extension AIProviderSettings {
    /// "Anthropic · Sonnet 5.5"; nil when the analysis is not configured.
    static func currentSummary() -> String? {
        let settings = load(from: .standard)
        guard settings.issue(hasKey: KeychainStore().read(account: settings.keychainAccount) != nil) == nil else { return nil }
        switch settings.kind {
        case .anthropic:
            return "Anthropic · " + (settings.anthropicModel == .sonnet ? "Sonnet 5.5" : "Haiku 5.5")
        case .openAICompatible:
            return "Compatibile OpenAI · " + settings.modelName
        }
    }
}
