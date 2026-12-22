import SwiftUI
import SwiftData
import AVFoundation
import PhotosUI

@MainActor
@Observable
final class AddViewModel {
    var searchText = ""
    var results: [OFFProduct] = []
    var isSearching = false
    var isWaitingForRateLimit = false
    var searchError: String?
    /// Last submitted query; nil until the first search.
    var lastSearchedTerm: String?
    var selectedProduct: OFFProduct?
    /// Where `selectedProduct` came from; set together with it.
    var selectedOrigin: FoodEntryOrigin = .search
    var showManualForm = false
    var manualPrefill: OFFProduct?
    /// Scanned product without usable nutrition data.
    var notFound: OFFProduct?
    /// Scanned product whose lookup failed (network or server).
    var lookupFailed: OFFProduct?
    var isLookingUpBarcode = false
    var scannerError: String?
    /// Bumped when a scanned barcode finds its product; drives the success haptic.
    private(set) var scanFoundCount = 0

    private var searchTask: Task<Void, Never>?
    private var rateLimitTask: Task<Void, Never>?
    private var lookupTask: Task<Void, Never>?
    /// Tells a late rate-limit callback apart from the current search.
    private var searchID = 0
    private let service = OpenFoodFactsService.shared

    func submitSearch() {
        searchTask?.cancel()
        searchID += 1
        isWaitingForRateLimit = false
        searchError = nil
        let term = searchText.trimmingCharacters(in: .whitespaces)
        guard !term.isEmpty else {
            results = []
            isSearching = false
            lastSearchedTerm = nil
            return
        }
        isSearching = true
        lastSearchedTerm = term
        let id = searchID
        searchTask = Task { [weak self] in
            await self?.runSearch(term, id: id)
        }
    }

    func clearSearch() {
        searchText = ""
        results = []
        isSearching = false
        isWaitingForRateLimit = false
        searchError = nil
        lastSearchedTerm = nil
        searchID += 1
        searchTask?.cancel()
        rateLimitTask?.cancel()
    }

    /// `fallback` is the same product as already logged on this device, if any.
    func handleScannedCode(_ code: String, fallback: OFFProduct?) {
        guard !isLookingUpBarcode, selectedProduct == nil else { return }
        isLookingUpBarcode = true
        lookupTask = Task { [weak self] in
            await self?.lookup(code, fallback: fallback)
        }
    }

    func cancelLookup() {
        lookupTask?.cancel()
        lookupTask = nil
        resumeScanner()
    }

    func addManually(_ prefill: OFFProduct?) {
        cancelLookup()
        manualPrefill = prefill
        showManualForm = true
    }

    func setScannerError(_ error: String?) {
        guard scannerError != error else { return }
        scannerError = error
    }

    func resumeScanner() {
        isLookingUpBarcode = false
    }

    private func runSearch(_ term: String, id: Int) async {
        do {
            let products = try await service.search(term) { [weak self] seconds in
                Task { @MainActor in
                    self?.rateLimitTask?.cancel()
                    self?.rateLimitTask = Task { [weak self] in await self?.showRateLimitWait(seconds, id: id) }
                }
            }
            guard !Task.isCancelled else { return }
            results = products.filter(\.hasNutrition)
            isWaitingForRateLimit = false
            isSearching = false
        } catch is CancellationError {
            // Superseded by a newer query.
        } catch {
            guard !Task.isCancelled else { return }
            results = []
            searchError = (error as? OFFError ?? .badResponse).errorDescription
            isWaitingForRateLimit = false
            isSearching = false
        }
    }

    private func showRateLimitWait(_ seconds: Int, id: Int) async {
        guard id == searchID else { return }
        isWaitingForRateLimit = true
        try? await Task.sleep(for: .seconds(seconds))
        // The wait is over and the request starts; a cancelled wait was replaced or cleared.
        if !Task.isCancelled, id == searchID { isWaitingForRateLimit = false }
    }

    private func lookup(_ barcode: String, fallback: OFFProduct?) async {
        barcodeLog("lookup started: \(barcode)")
        var found: OFFProduct?
        var failed = false
        do {
            found = try await service.product(barcode: barcode)
        } catch OFFError.notFound {
            barcodeLog("lookup not found: \(barcode)")
        } catch {
            failed = true
            barcodeLog("lookup failed: \(String(reflecting: type(of: error))): \(String(describing: error))")
        }
        // Cancelled from the scanner: no sheet, no alert.
        guard !Task.isCancelled else { return }

        if let product = found?.hasNutrition == true ? found : fallback {
            scanFoundCount += 1
            selectedOrigin = .barcode
            selectedProduct = product
            barcodeLog("lookup succeeded: \(barcode)")
            return
        }
        isLookingUpBarcode = false
        let unknown = found ?? OFFProduct(
            barcode: barcode, name: "", brand: "",
            kcalPer100g: nil, proteinPer100g: nil, carbsPer100g: nil, fatPer100g: nil,
            servingQuantityGrams: nil, servingSizeLabel: nil, quantityLabel: ""
        )
        if failed {
            lookupFailed = unknown
        } else {
            notFound = unknown
        }
    }

    private func barcodeLog(_ message: @autoclosure () -> String) {
        #if DEBUG
        print("[BarcodeScanner] \(message())")
        #endif
    }
}

struct AddView: View {
    /// Called once photos are queued for analysis; the tab view moves to Oggi.
    var onPhotoSubmitted: () -> Void = {}

    @State private var vm = AddViewModel()
    @State private var isCameraPresented = false
    /// Held from the shutter until the camera cover finishes dismissing.
    @State private var capturedPhoto: (image: UIImage, date: Date)?
    @State private var isLibraryPresented = false
    @State private var libraryItems: [PhotosPickerItem] = []
    @State private var isPreparingPhotos = false
    @State private var photoBatch: PhotoBatch?
    @State private var isPhotoSetupPresented = false
    @State private var photoError: String?
    @State private var cameraStatus: AVAuthorizationStatus = CameraPermission.status
    @State private var isSearchPresented = false
    @FocusState private var isSearchFocused: Bool
    @State private var scannerGuideFrame: CGRect = .zero
    @State private var isVisible = false
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let scannerActive = isVisible
            && !isSearchPresented
            && !vm.isLookingUpBarcode
            && vm.selectedProduct == nil
            && vm.notFound == nil
            && vm.lookupFailed == nil
            && !vm.showManualForm
            && !isCameraPresented // the system camera needs the hardware
            && capturedPhoto == nil
            && !isLibraryPresented
            && !isPreparingPhotos
            && photoBatch == nil
            && !isPhotoSetupPresented
            && scenePhase == .active
        let showsCamera = cameraStatus == .authorized

        // Split in two statements to keep the type checker fast.
        let screen = NavigationStack {
            ZStack {
                Group {
                    // Unmounted during search so the bar sits on paper; the scanner restarts on close.
                    if showsCamera && !isSearchPresented {
                        Color.black.ignoresSafeArea()
                        BarcodeScannerView(
                            isActive: scannerActive,
                            regionOfInterest: scannerGuideFrame,
                            onCodeScanned: { code, _ in
                                vm.handleScannedCode(code, fallback: loggedProduct(barcode: code))
                            },
                            onScannerError: vm.setScannerError
                        )
                            .ignoresSafeArea()
                        // Paper behind the bar keeps the title readable over any camera image in the system scheme.
                        // No forced dark bar: the search field's glass keeps a forced scheme after the camera goes.
                        LinearGradient(
                            stops: [
                                .init(color: Theme.paper, location: 0),
                                .init(color: Theme.paper.opacity(0.85), location: 0.16),
                                .init(color: Theme.paper.opacity(0), location: 0.3)
                            ],
                            startPoint: .top, endPoint: .bottom
                        )
                            .ignoresSafeArea()
                            .allowsHitTesting(false)
                        scannerGuide
                    } else {
                        AtmosphericBackground()
                        if isSearchPresented {
                            // Covered by the results; kept out of the tree so VoiceOver skips it.
                        } else if cameraStatus == .notDetermined {
                            permissionPrompt
                        } else if cameraStatus == .restricted {
                            unavailableView(
                                title: "Fotocamera bloccata",
                                message: "Le restrizioni di questo iPhone non permettono di usare la fotocamera.",
                                showsSettings: false
                            )
                        } else {
                            unavailableView(
                                title: "Fotocamera non disponibile",
                                message: "Steak usa la fotocamera per leggere i codici a barre.\nAttivala in Impostazioni per continuare.",
                                showsSettings: true
                            )
                        }
                    }
                }
                .accessibilityHidden(isSearchPresented)

                if isSearchPresented {
                    searchResults
                }
            }
            .safeAreaInset(edge: .bottom) {
                if !isSearchPresented {
                    photoButtons
                }
            }
            .navigationTitle("Aggiungi")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                if showsCamera && !isSearchPresented && TorchButton.isAvailable {
                    ToolbarItem(placement: .topBarTrailing) {
                        TorchButton(isScannerActive: scannerActive)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Aggiungi a mano", systemImage: "square.and.pencil") { vm.addManually(nil) }
                        .accessibilityLabel("Aggiungi alimento a mano")
                }
            }
            .searchable(text: $vm.searchText, isPresented: $isSearchPresented, prompt: "Cerca alimento")
            .searchFocused($isSearchFocused)
            .searchToolbarBehavior(.minimize)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .onSubmit(of: .search) { vm.submitSearch() }
        }
        .onChange(of: isSearchPresented) { _, presented in
            if presented { vm.cancelLookup() } else { vm.clearSearch() }
        }
        // The field's clear button empties the text; drop the old results with it.
        .onChange(of: vm.searchText) { _, text in
            if text.isEmpty { vm.clearSearch() }
        }
        .onAppear(perform: ensureCameraPermission)
        // Picks up a change made in Settings without relaunching.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { cameraStatus = CameraPermission.status }
        }
        // Tab views stay alive off screen; the camera should not.
        .onAppear { isVisible = true }
        .onDisappear {
            isVisible = false
            vm.cancelLookup()
        }
        .sensoryFeedback(.success, trigger: vm.scanFoundCount)
        #if DEBUG
        .task {
            let args = ProcessInfo.processInfo.arguments
            if let arg = args.first(where: { $0.hasPrefix("-uitest-search=") }) {
                vm.searchText = String(arg.dropFirst("-uitest-search=".count))
                // Under .minimize the system keeps the field collapsed; results still show.
                isSearchPresented = true
                vm.submitSearch()
            }
        }
        #endif
        return screen
        .sheet(item: $vm.selectedProduct) { product in
            // Search stays open under the sheet: cancelling returns to the same results, adding closes it.
            PortionPickerSheet(product: product, origin: vm.selectedOrigin, onAdded: { isSearchPresented = false })
                .presentationDetents(dynamicTypeSize.isAccessibilitySize ? [.large] : [.medium, .large])
                .onDisappear { vm.resumeScanner() }
        }
        .sheet(isPresented: $vm.showManualForm) {
            ManualFoodForm(prefill: vm.manualPrefill)
                .presentationDetents([.large])
        }
        // The context sheet opens once the cover is gone: presented during its dismissal it can be dropped.
        .fullScreenCover(isPresented: $isCameraPresented, onDismiss: {
            guard let shot = capturedPhoto else { return }
            capturedPhoto = nil
            Task { await importCameraPhoto(shot.image, date: shot.date) }
        }) {
            SystemCameraPicker { image in
                capturedPhoto = image.map { ($0, Date()) }
                isCameraPresented = false
            }
            .ignoresSafeArea()
        }
        .photosPicker(
            isPresented: $isLibraryPresented,
            selection: $libraryItems,
            maxSelectionCount: 10, // shortcut: caps memory and parallel uploads; raise with a streaming import
            matching: .images,
            preferredItemEncoding: .compatible
        )
        .onChange(of: libraryItems) { _, items in
            guard !items.isEmpty else { return }
            libraryItems = []
            Task { await loadLibraryPhotos(items) }
        }
        .sheet(item: $photoBatch) { batch in
            PhotoContextSheet(batch: batch, onSubmitted: onPhotoSubmitted)
                .presentationDetents([.large])
        }
        .sheet(isPresented: $isPhotoSetupPresented) {
            NavigationStack {
                PhotoAnalysisSettingsView(explanation: "Per analizzare le foto dei piatti scegli un provider e inserisci la tua chiave API in Impostazioni. Con un server locale compatibile OpenAI la chiave è facoltativa.")
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Fine") { isPhotoSetupPresented = false }
                                .font(.steak(.body, weight: .semibold))
                                .navBarButtonTextSize()
                        }
                    }
            }
            .presentationDetents([.large])
        }
        .errorHaptic(when: photoError != nil || vm.notFound != nil || vm.lookupFailed != nil)
        .alert("Foto non importate", isPresented: Binding(
            get: { photoError != nil },
            set: { if !$0 { photoError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(photoError ?? "")
        }
        .alert(
            "Valori nutrizionali mancanti",
            isPresented: Binding(
                get: { vm.notFound != nil },
                set: { if !$0 { vm.notFound = nil } }
            ),
            presenting: vm.notFound
        ) { product in
            Button("Aggiungi a mano") { vm.addManually(product) }
            Button("Annulla", role: .cancel) {}
        } message: { _ in
            Text("Non abbiamo trovato i valori nutrizionali di questo prodotto. Puoi inserirlo a mano.")
        }
        .alert(
            "Ricerca del codice non riuscita",
            isPresented: Binding(
                get: { vm.lookupFailed != nil },
                set: { if !$0 { vm.lookupFailed = nil } }
            ),
            presenting: vm.lookupFailed
        ) { product in
            Button("Riprova") { vm.handleScannedCode(product.barcode, fallback: nil) }
            Button("Aggiungi a mano") { vm.addManually(product) }
            Button("Annulla", role: .cancel) {}
        } message: { _ in
            Text("Controlla la connessione e riprova.")
        }
    }

    /// Per-100 g values rebuilt from the latest logged entry with this barcode,
    /// so known products still work offline or when Open Food Facts lacks them.
    private func loggedProduct(barcode: String) -> OFFProduct? {
        var descriptor = FetchDescriptor<FoodEntry>(
            predicate: #Predicate { $0.barcode == barcode && $0.grams > 0 },
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        guard let entry = try? modelContext.fetch(descriptor).first,
              NutritionSafety.isValidServingGrams(entry.grams) else { return nil }
        let factor = 100 / entry.grams
        return OFFProduct(
            barcode: barcode, name: entry.name, brand: entry.brand,
            kcalPer100g: entry.calories * factor, proteinPer100g: entry.protein * factor,
            carbsPer100g: entry.carbs * factor, fatPer100g: entry.fat * factor,
            servingQuantityGrams: nil, servingSizeLabel: nil, quantityLabel: ""
        )
    }

    // MARK: - Photo entry

    /// Stacked: side by side, "Foto al piatto" truncates on a 6.3" iPhone already at the default text size.
    /// Capped like the tab bar (with the large content viewer): at AX sizes it would squeeze the scanner status into "…".
    private var photoButtons: some View {
        VStack(spacing: Layout.small) { photoButtonPair }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .padding(.horizontal, Layout.large)
            .padding(.bottom, Layout.small)
    }

    @ViewBuilder
    private var photoButtonPair: some View {
        Button {
            startPhotoFlow { isCameraPresented = true }
        } label: {
            Label("Foto al piatto", systemImage: "camera.fill")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(SteakButtonStyle())
        .disabled(!SystemCameraPicker.isAvailable || isPreparingPhotos)
        .accessibilityShowsLargeContentViewer()
        .accessibilityHint("Apri la fotocamera per fotografare un piatto")

        Button {
            startPhotoFlow { isLibraryPresented = true }
        } label: {
            Group {
                if isPreparingPhotos {
                    ProgressView()
                        .accessibilityLabel("Preparo le foto")
                } else {
                    Label("Scegli foto", systemImage: "photo.on.rectangle")
                }
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(SteakButtonStyle(prominent: false))
        .disabled(isPreparingPhotos)
        .accessibilityShowsLargeContentViewer()
        .accessibilityHint("Importa una o più foto dalla libreria")
    }

    /// Opens the camera or the library only when a provider is configured; otherwise explains and offers the settings.
    private func startPhotoFlow(_ open: () -> Void) {
        let settings = AIProviderSettings.load(from: .standard)
        let hasKey = KeychainStore().read(account: settings.keychainAccount) != nil
        if settings.issue(hasKey: hasKey) != nil {
            isPhotoSetupPresented = true
        } else {
            open()
        }
    }

    /// One photo at a time, off the main actor, keeping only the small JPEG:
    /// ten full-size decodes held together could exhaust memory and freeze the spinner.
    private func loadLibraryPhotos(_ items: [PhotosPickerItem]) async {
        isPreparingPhotos = true
        defer { isPreparingPhotos = false }
        var prepared: [(jpeg: Data, date: Date)] = []
        for item in items {
            guard let data = try? await item.loadTransferable(type: Data.self),
                  let photo = await Self.prepare(data) else { continue }
            prepared.append(photo)
        }
        showDrafts(prepared, attempted: items.count)
    }

    private func importCameraPhoto(_ image: UIImage, date: Date) async {
        isPreparingPhotos = true
        defer { isPreparingPhotos = false }
        let jpeg = await Self.prepareJPEG(image)
        showDrafts(jpeg.map { [($0, date)] } ?? [], attempted: 1)
    }

    @concurrent
    private nonisolated static func prepare(_ data: Data) async -> (jpeg: Data, date: Date)? {
        autoreleasepool {
            guard let image = DishPhotoStore.downsample(data),
                  let jpeg = DishPhotoStore.prepareJPEG(from: image) else { return nil }
            return (jpeg, DishPhotoStore.shootingDate(of: data) ?? Date())
        }
    }

    @concurrent
    private nonisolated static func prepareJPEG(_ image: UIImage) async -> Data? {
        autoreleasepool { DishPhotoStore.prepareJPEG(from: image) }
    }

    private func showDrafts(_ prepared: [(jpeg: Data, date: Date)], attempted: Int) {
        let drafts = prepared.compactMap { PhotoDraft(jpeg: $0.jpeg, date: $0.date) }
        if !drafts.isEmpty {
            // shortcut: photos that fail to load next to good ones are dropped silently; an alert would clash with the sheet.
            photoBatch = PhotoBatch(photos: drafts)
        } else if attempted > 0 {
            photoError = "Le foto scelte non sono state lette. Riprova o scegline altre."
        }
    }

    // MARK: - Scanner and search results

    /// At AX sizes the guide gets shorter and the status scrolls when it still does not fit,
    /// so long scanner errors and the lookup's Annulla stay whole above the photo buttons.
    private var scannerGuide: some View {
        VStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(.white, lineWidth: 3)
                .frame(maxWidth: 300)
                .frame(height: dynamicTypeSize.isAccessibilitySize ? 110 : 160)
                .padding(.horizontal, 24)
                .onGeometryChange(for: CGRect.self, of: { proxy in
                    proxy.frame(in: .global)
                }) { frame in
                    scannerGuideFrame = frame
                }
                .shadow(color: .black.opacity(0.35), radius: 8)
                .allowsHitTesting(false)

            ViewThatFits(in: .vertical) {
                scannerStatus
                ScrollView { scannerStatus }
                    .scrollBounceBehavior(.basedOnSize)
                    .clipped() // otherwise the text runs on under the photo buttons
            }
            .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var scannerStatus: some View {
        if vm.isLookingUpBarcode {
            VStack(spacing: Layout.medium) {
                Label {
                    Text("Cerco il codice…")
                } icon: {
                    ProgressView()
                        .controlSize(.small)
                }
                .scannerStatusStyle
                Button("Annulla") { vm.cancelLookup() }
                    .buttonStyle(.glass)
                    .controlSize(.large)
            }
        } else if let scannerError = vm.scannerError {
            Label(scannerError, systemImage: "exclamationmark.triangle.fill")
                .scannerStatusStyle
        } else {
            Label("Allinea il codice a barre nel riquadro", systemImage: "barcode.viewfinder")
                .scannerStatusStyle
        }
    }

    private var searchResults: some View {
        ScrollView {
            LazyVStack(spacing: Layout.small) {
                // On top, so a new query shows it is loading over the old results.
                if vm.isSearching {
                    Group {
                        if vm.isWaitingForRateLimit {
                            ProgressView("Ancora un attimo…")
                        } else {
                            ProgressView()
                        }
                    }
                    .font(.steak(.subheadline))
                    .foregroundStyle(Theme.muted)
                    .padding(.vertical, 28)
                }
                ForEach(vm.results) { product in
                    SearchResultRow(product: product) {
                        isSearchFocused = false // the keyboard would cover the sheet
                        vm.selectedOrigin = .search
                        vm.selectedProduct = product
                    }
                }
            }
            .padding(.horizontal, Layout.large)
            .padding(.vertical, Layout.medium)
        }
        .overlay {
            if !vm.isSearching && vm.results.isEmpty {
                searchPlaceholder
            }
        }
        .scrollDismissesKeyboard(.immediately)
        .background(Theme.paper)
    }

    @ViewBuilder
    private var searchPlaceholder: some View {
        if let error = vm.searchError {
            ContentUnavailableView {
                Label("Ricerca non riuscita", systemImage: "exclamationmark.magnifyingglass")
            } description: {
                Text(error)
            } actions: {
                Button("Riprova") { vm.submitSearch() }
            }
        } else if let term = vm.lastSearchedTerm {
            ContentUnavailableView.search(text: term)
        } else {
            Text(cameraStatus == .authorized
                 ? "Inquadra un codice a barre\no scrivi per cercare un alimento."
                 : "Scrivi per cercare un alimento.")
                .font(.steak(.subheadline))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Layout.large)
        }
    }

    // MARK: - Permission states

    private var permissionPrompt: some View {
        statusScreen {
            Image(systemName: "camera.fill")
                .font(.system(size: 40))
                .accessibilityHidden(true)
                .padding(Layout.xxLarge)
                .foregroundStyle(Color.steakTint)
                .steakPanel(fill: Theme.blush, radius: 24, raised: true)
            Text("Serve l'accesso alla fotocamera")
                .font(.steak(.title3, weight: .semibold))
            Text("Consenti l'accesso alla fotocamera per leggere i codici a barre.")
                .font(.steak(.subheadline))
                .foregroundStyle(Theme.muted)
            Button("Consenti l'accesso") {
                CameraPermission.request { granted in
                    cameraStatus = granted ? .authorized : .denied
                }
            }
            .buttonStyle(SteakButtonStyle())
            .tint(.steakTint)
        }
    }

    private func unavailableView(title: String, message: String, showsSettings: Bool) -> some View {
        statusScreen {
            Image(systemName: "video.slash.fill")
                .font(.system(size: 40))
                .accessibilityHidden(true)
                .padding(Layout.xxLarge)
                .foregroundStyle(Color.steakTint)
                .steakPanel(fill: Theme.blush, radius: 24, raised: true)
            Text(title)
                .font(.steak(.title3, weight: .semibold))
            Text(message)
                .font(.steak(.subheadline))
                .foregroundStyle(Theme.muted)
            if showsSettings {
                Button("Apri Impostazioni") {
                    CameraPermission.openSettings()
                }
                .buttonStyle(SteakButtonStyle())
                .tint(.steakTint)
            }
        }
    }

    /// Centered when it fits, scrolls at large text sizes instead of truncating.
    private func statusScreen<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        let content = content()
        return GeometryReader { proxy in
            ScrollView {
                VStack(spacing: Layout.xLarge) { content }
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 24)
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private func ensureCameraPermission() {
        switch CameraPermission.status {
        case .notDetermined:
            CameraPermission.request { granted in
                cameraStatus = granted ? .authorized : .denied
            }
        case let status:
            cameraStatus = status
        }
    }
}

// MARK: - Result row

struct SearchResultRow: View {
    let product: OFFProduct
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Accessibility sizes stack kcal under the name so nothing truncates.
        let isStacked = typeSize.isAccessibilitySize
        let layout = isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Layout.small))
            : AnyLayout(HStackLayout(spacing: Layout.medium))
        Button(action: action) {
            layout {
                VStack(alignment: .leading, spacing: 3) {
                    Text(product.name)
                        .font(.steak(.body))
                        .lineLimit(isStacked ? nil : 2)
                        .multilineTextAlignment(.leading)
                    if !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.steak(.caption))
                            .foregroundStyle(Theme.muted)
                            .lineLimit(isStacked ? nil : 1)
                    }
                }
                if !isStacked { Spacer() }
                if let kcal = product.kcalPer100g {
                    VStack(alignment: isStacked ? .leading : .trailing, spacing: 1) {
                        Text(kcal.kcalText)
                            .font(.steakNumber(.headline, weight: .semibold).monospacedDigit())
                        Text("kcal/100g")
                            .font(.steak(.caption2))
                            .foregroundStyle(Theme.muted)
                    }
                }
                if !isStacked {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.muted)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Layout.medium)
            .padding(.vertical, Layout.medium)
            .steakPanel(radius: 16)
        }
        .buttonStyle(PressableRowStyle())
        .accessibilityLabel(spokenLabel)
    }

    /// Units spelled out for VoiceOver, like `FoodEntry.accessibilityDescription`.
    private var spokenLabel: String {
        let kcal = product.kcalPer100g.map { "\($0.kcalText) chilocalorie per 100 grammi" } ?? ""
        return [product.name, subtitle.replacingOccurrences(of: " · ", with: ", "), kcal]
            .filter { !$0.isEmpty }
            .joined(separator: ", ")
    }

    /// Brand and pack size tell apart results that share a name.
    private var subtitle: String {
        let brand = product.brand.caseInsensitiveCompare(product.name) == .orderedSame ? "" : product.brand
        return [brand, product.quantityLabel].filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

private extension View {
    var scannerStatusStyle: some View {
        self
            .font(.steak(.subheadline, weight: .medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .multilineTextAlignment(.center)
            .background(.black.opacity(0.52), in: .rect(cornerRadius: 16))
    }
}
