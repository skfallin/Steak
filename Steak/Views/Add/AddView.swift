import SwiftUI
import SwiftData
import AVFoundation

@MainActor
@Observable
final class AddViewModel {
    var searchText = ""
    var results: [OFFProduct] = []
    var isSearching = false
    var searchError: String?
    var selectedProduct: OFFProduct?
    var showManualForm = false
    var manualPrefill: OFFProduct?
    /// Scanned product without usable nutrition data.
    var notFound: OFFProduct?
    /// Scanned product whose lookup failed (network or server).
    var lookupFailed: OFFProduct?
    var isLookingUpBarcode = false
    var scannerError: String?

    private var searchTask: Task<Void, Never>?
    private let service = OpenFoodFactsService.shared

    func submitSearch() {
        searchTask?.cancel()
        let term = searchText
        guard !term.trimmingCharacters(in: .whitespaces).isEmpty else {
            results = []
            isSearching = false
            searchError = nil
            return
        }
        isSearching = true
        searchTask = Task { [weak self] in
            await self?.runSearch(term)
        }
    }

    func clearSearch() {
        searchText = ""
        results = []
        isSearching = false
        searchError = nil
        searchTask?.cancel()
    }

    /// `fallback` is the same product as already logged on this device, if any.
    func handleScannedCode(_ code: String, fallback: OFFProduct?) {
        guard !isLookingUpBarcode, selectedProduct == nil else { return }
        isLookingUpBarcode = true
        Task { [weak self] in
            await self?.lookup(code, fallback: fallback)
        }
    }

    func addManually(_ prefill: OFFProduct?) {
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

    private func runSearch(_ term: String) async {
        do {
            let products = try await service.search(term)
            guard !Task.isCancelled else { return }
            results = products.filter(\.hasNutrition)
            searchError = results.isEmpty ? "Nessun alimento trovato per “\(term)”." : nil
            isSearching = false
        } catch is CancellationError {
            // Superseded by a newer query.
        } catch {
            guard !Task.isCancelled else { return }
            results = []
            searchError = (error as? OFFError)?.errorDescription ?? "Ricerca non riuscita."
            isSearching = false
        }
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

        if let product = found?.hasNutrition == true ? found : fallback {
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
    @State private var vm = AddViewModel()
    @State private var cameraStatus: AVAuthorizationStatus = CameraPermission.status
    @State private var panelProgress: CGFloat = ProcessInfo.processInfo.arguments.contains("-uitest-expand-search") ? 1 : 0
    @GestureState(resetTransaction: Transaction(animation: .spring(duration: 0.3, bounce: 0.12)))
    private var panelDragTranslation: CGFloat = 0
    @ScaledMetric(relativeTo: .headline) private var panelHeaderHeight: CGFloat = 44
    @ScaledMetric(relativeTo: .body) private var searchControlHeight: CGFloat = 52
    @State private var scannerGuideFrame: CGRect = .zero
    @State private var isVisible = false
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var searchFocused: Bool

    var body: some View {
        let scannerActive = isVisible
            && !vm.isLookingUpBarcode
            && vm.selectedProduct == nil
            && vm.notFound == nil
            && vm.lookupFailed == nil
            && !vm.showManualForm
            && scenePhase == .active

        return GeometryReader { geo in
            ZStack(alignment: .bottom) {
                if cameraStatus == .authorized {
                    Color.black.ignoresSafeArea()
                } else {
                    AtmosphericBackground()
                }

                switch cameraStatus {
                case .authorized:
                    BarcodeScannerView(
                        isActive: scannerActive,
                        regionOfInterest: scannerGuideFrame,
                        onCodeScanned: { code, _ in
                            vm.handleScannedCode(code, fallback: loggedProduct(barcode: code))
                        },
                        onScannerError: vm.setScannerError
                    )
                        .ignoresSafeArea()
                case .notDetermined:
                    permissionPrompt
                default:
                    deniedView
                }

                if cameraStatus == .authorized {
                    scannerGuide
                        .allowsHitTesting(false)
                }

                VStack {
                    HStack {
                        Text("Aggiungi alimento")
                            .font(.steak(.largeTitle, weight: .bold))
                            .foregroundStyle(cameraStatus == .authorized ? Color.white : Theme.ink)
                        Spacer()
                        if cameraStatus == .authorized {
                            TorchButton(isScannerActive: scannerActive)
                        }
                    }
                    .padding(.horizontal, Layout.xLarge)
                    .padding(.bottom, 28)
                    .background {
                        // Keeps the title readable over a bright camera image.
                        if cameraStatus == .authorized {
                            LinearGradient(colors: [.black.opacity(0.6), .clear], startPoint: .top, endPoint: .bottom)
                                .ignoresSafeArea(edges: .top)
                        }
                    }
                    Spacer()
                }

                searchMenu(maxHeight: geo.size.height)
            }
        }
        .onAppear(perform: ensureCameraPermission)
        // Tab views stay alive off screen; the camera should not.
        .onAppear { isVisible = true }
        .onDisappear { isVisible = false }
        .sensoryFeedback(.impact, trigger: vm.isLookingUpBarcode) { _, isLookingUp in isLookingUp }
        .task {
            let args = ProcessInfo.processInfo.arguments
            if let arg = args.first(where: { $0.hasPrefix("-uitest-search=") }) {
                vm.searchText = String(arg.dropFirst("-uitest-search=".count))
                vm.submitSearch()
            }
        }
        .onChange(of: searchFocused) { _, focused in
            if focused { setPanelProgress(1) }
        }
        .sheet(item: $vm.selectedProduct) { product in
            PortionPickerSheet(product: product)
                .presentationDetents([.medium, .large])
                .onDisappear {
                    vm.clearSearch()
                    vm.resumeScanner()
                }
        }
        .sheet(isPresented: $vm.showManualForm) {
            ManualFoodForm(prefill: vm.manualPrefill)
                .presentationDetents([.large])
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

    // MARK: - Scrollable bottom menu

    private var scannerGuide: some View {
        VStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(.white, lineWidth: 3)
                .frame(maxWidth: 300)
                .frame(height: 160)
                .padding(.horizontal, 24)
                .onGeometryChange(for: CGRect.self, of: { proxy in
                    proxy.frame(in: .global)
                }) { frame in
                    scannerGuideFrame = frame
                }
                .shadow(color: .black.opacity(0.35), radius: 8)

            scannerStatus
                .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.bottom, 72)
    }

    @ViewBuilder
    private var scannerStatus: some View {
        if vm.isLookingUpBarcode {
            Label {
                Text("Cerco il codice…")
            } icon: {
                ProgressView()
                    .controlSize(.small)
            }
            .scannerStatusStyle
        } else if let scannerError = vm.scannerError {
            Label(scannerError, systemImage: "exclamationmark.triangle.fill")
                .scannerStatusStyle
        } else {
            Label("Allinea il codice a barre nel riquadro", systemImage: "barcode.viewfinder")
                .scannerStatusStyle
        }
    }

    private func searchMenu(maxHeight: CGFloat) -> some View {
        let collapsedHeight = min(maxHeight, panelHeaderHeight + searchControlHeight + 36)
        let expandedHeight = max(collapsedHeight, maxHeight * 0.78)
        let travel = expandedHeight - collapsedHeight
        let offset = SearchPanelAnchors.displayOffset(
            travel * panelProgress - panelDragTranslation, travel: travel)
        let height = collapsedHeight + max(0, offset)
        let isOpen = height > collapsedHeight + 1
        let panelShape = ConcentricRectangle(
            uniformTopCorners: .concentric(minimum: .fixed(Layout.largeCornerRadius)),
            uniformBottomCorners: .concentric
        )

        return VStack(spacing: 0) {
            VStack(spacing: 8) {
                Capsule()
                    .fill(Theme.muted.opacity(0.5))
                    .frame(width: 36, height: 4)
                    .accessibilityHidden(true)
                HStack {
                    Button(action: togglePanel) {
                        HStack(spacing: 6) {
                            Text("Cerca alimento").font(.steak(.headline))
                            Image(systemName: isOpen ? "chevron.down" : "chevron.up")
                                .font(.subheadline.weight(.heavy))
                            Spacer()
                        }
                        .frame(minHeight: panelHeaderHeight)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(isOpen ? "Chiudi la ricerca alimenti" : "Apri la ricerca alimenti")
                    .accessibilityValue("Aperta al \(Int(panelProgress * 100)) percento")
                    .accessibilityAdjustableAction { direction in
                        switch direction {
                        case .increment: setPanelProgress(min(1, panelProgress + 0.25))
                        case .decrement:
                            let progress = max(0, panelProgress - 0.25)
                            if progress == 0 { searchFocused = false }
                            setPanelProgress(progress)
                        @unknown default: break
                        }
                    }

                    Button {
                        vm.addManually(nil)
                    } label: {
                        Group {
                            // The title would not fit beside "Cerca alimento" at accessibility sizes.
                            if dynamicTypeSize.isAccessibilitySize {
                                Image(systemName: "square.and.pencil")
                            } else {
                                Label("Aggiungi a mano", systemImage: "square.and.pencil")
                            }
                        }
                        .font(.steak(.subheadline, weight: .semibold))
                            .foregroundStyle(Color.steakTint)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Aggiungi alimento a mano")
                }
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .contentShape(Rectangle())
            .highPriorityGesture(panelDrag(travel: travel))

            searchBar
                .padding(.horizontal, Layout.large)

            menuContent
                .frame(maxHeight: .infinity)
                .clipped()
                .allowsHitTesting(isOpen)
                .accessibilityHidden(!isOpen)
        }
        .padding(.bottom, Layout.large)
        .frame(maxWidth: .infinity)
        .frame(height: height, alignment: .top)
        .clipped()
        .background {
            Color.clear
                .glassEffect(.regular, in: panelShape)
                .ignoresSafeArea(.container, edges: .bottom)
        }
        .offset(y: max(0, -offset))
        .transaction { transaction in
            if reduceMotion { transaction.animation = nil }
        }
    }

    private func panelDrag(travel: CGFloat) -> some Gesture {
        // Global coordinates keep the drag stable while the header itself moves.
        DragGesture(minimumDistance: 4, coordinateSpace: .global)
            .updating($panelDragTranslation) { value, translation, transaction in
                transaction.animation = nil
                translation = value.translation.height
            }
            .onEnded { value in
                guard travel > 0 else { return }
                let progress = SearchPanelAnchors.restingProgress(
                    panelProgress * travel - value.translation.height, travel: travel)
                withAnimation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.12)) {
                    panelProgress = progress
                }
                if panelProgress == 0 { searchFocused = false }
            }
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Cerca alimento…", text: Bindable(vm).searchText)
                .focused($searchFocused)
                .submitLabel(.search)
                .onSubmit(vm.submitSearch)
            if !vm.searchText.isEmpty {
                Button {
                    vm.clearSearch()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 44, minHeight: 44)
                }
                .accessibilityLabel("Cancella ricerca")
            }
        }
        .padding(.horizontal, Layout.medium)
        .frame(minHeight: searchControlHeight)
        .background(Color(.tertiarySystemFill), in: .rect(cornerRadius: 14))
    }

    @ViewBuilder
    private var menuContent: some View {
        ScrollView {
            LazyVStack(spacing: Layout.small) {
                if vm.isSearching && vm.results.isEmpty {
                    ProgressView()
                        .padding(.vertical, 28)
                } else if vm.results.isEmpty {
                    VStack(spacing: 8) {
                        Text(vm.searchError ?? "Inquadra un codice a barre\no scrivi per cercare un alimento.")
                            .font(.steak(.subheadline))
                            .foregroundStyle(Theme.muted)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.vertical, 26)
                } else {
                    ForEach(vm.results) { product in
                        SearchResultRow(product: product) {
                            searchFocused = false
                            collapsePanel()
                            vm.selectedProduct = product
                        }
                    }
                }
            }
            .padding(.horizontal, Layout.large)
            .padding(.vertical, Layout.medium)
        }
        .scrollDismissesKeyboard(.immediately)
    }

    private func togglePanel() {
        if panelProgress > 0 {
            collapsePanel()
        } else {
            setPanelProgress(1)
        }
    }

    private func collapsePanel() {
        searchFocused = false
        setPanelProgress(0)
    }

    private func setPanelProgress(_ progress: CGFloat) {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.35)) {
            panelProgress = progress
        }
    }

    // MARK: - Permission states

    private var permissionPrompt: some View {
        Group {
            VStack(spacing: Layout.xLarge) {
                Image(systemName: "camera.fill")
                    .font(.system(size: 40))
                    .padding(Layout.xxLarge)
                    .foregroundStyle(Color.steakTint)
                    .steakPanel(fill: Theme.blush, radius: 24, raised: true)
                Text("Serve l'accesso alla fotocamera")
                    .font(.steak(.title3, weight: .semibold))
                Text("Consenti l'accesso alla fotocamera per leggere i codici a barre.")
                    .font(.steak(.subheadline))
                    .foregroundStyle(Theme.muted)
                Button("Consenti fotocamera") {
                    CameraPermission.request { granted in
                        cameraStatus = granted ? .authorized : .denied
                    }
                }
                .buttonStyle(SteakButtonStyle())
                .tint(.steakTint)
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 140)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var deniedView: some View {
        Group {
            VStack(spacing: Layout.xLarge) {
                Image(systemName: "video.slash.fill")
                    .font(.system(size: 40))
                    .padding(Layout.xxLarge)
                    .foregroundStyle(Color.steakTint)
                    .steakPanel(fill: Theme.blush, radius: 24, raised: true)
                Text("Fotocamera non disponibile")
                    .font(.steak(.title3, weight: .semibold))
                Text("Steak usa la fotocamera per leggere i codici a barre.\nAttivala in Impostazioni per continuare.")
                    .font(.steak(.subheadline))
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
                Button("Apri Impostazioni") {
                    CameraPermission.openSettings()
                }
                .buttonStyle(SteakButtonStyle())
                .tint(.steakTint)
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 140)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func ensureCameraPermission() {
        switch CameraPermission.status {
        case .notDetermined:
            CameraPermission.request { granted in
                cameraStatus = granted ? .authorized : .denied
            }
        case .authorized:
            cameraStatus = .authorized
        default:
            cameraStatus = .denied
        }
    }
}

private enum SearchPanelAnchors {
    static func displayOffset(_ offset: CGFloat, travel: CGFloat) -> CGFloat {
        guard travel > 0 else { return 0 }
        if offset < 0 { return -resistedDistance(-offset) }
        if offset > travel { return travel + resistedDistance(offset - travel) }

        let range = min(24, travel / 4)
        let distance = min(offset, travel - offset)
        guard distance < range else { return offset }
        let fraction = distance / range
        // Ease into each anchor without changing movement in the middle of the panel's travel.
        let attractedDistance = range * fraction * fraction * (2 - fraction)
        return offset < travel / 2 ? attractedDistance : travel - attractedDistance
    }

    static func restingProgress(_ offset: CGFloat, travel: CGFloat) -> CGFloat {
        guard travel > 0 else { return 0 }
        let range = min(24, travel / 4)
        if offset <= range { return 0 }
        if offset >= travel - range { return 1 }
        return offset / travel
    }

    private static func resistedDistance(_ distance: CGFloat) -> CGFloat {
        // Overpull approaches 12 points, even when the finger travels far past an anchor.
        12 * (distance / (distance + 48))
    }
}

// MARK: - Result row

struct SearchResultRow: View {
    let product: OFFProduct
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Layout.medium) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(product.name)
                        .font(.steak(.body))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    if !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.steak(.caption))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer()
                if let kcal = product.kcalPer100g {
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(kcal.kcalText)
                            .font(.steakNumber(.headline, weight: .semibold).monospacedDigit())
                        Text("kcal/100g")
                            .font(.steak(.caption2))
                            .foregroundStyle(.secondary)
                    }
                }
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, Layout.medium)
            .padding(.vertical, Layout.medium)
            .background(Color(.tertiarySystemFill), in: .rect(cornerRadius: 14))
        }
        .buttonStyle(.plain)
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
