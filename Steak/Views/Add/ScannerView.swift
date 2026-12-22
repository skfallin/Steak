import SwiftUI
import VisionKit
import Vision
import AVFoundation

// MARK: - Scanner representable

struct BarcodeScannerView: UIViewControllerRepresentable {
    let isActive: Bool
    let regionOfInterest: CGRect
    let onCodeScanned: (String, VNBarcodeSymbology) -> Void
    let onScannerError: (String?) -> Void

    static let symbologies: [VNBarcodeSymbology] = [
        .ean13,
        .ean8,
        .upce
    ]

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let controller = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: Self.symbologies)],
            qualityLevel: .accurate,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false,
            isPinchToZoomEnabled: true,
            // Our own label carries the guidance, lookup and error states.
            isGuidanceEnabled: false,
            isHighlightingEnabled: false
        )
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {
        context.coordinator.onCode = onCodeScanned
        context.coordinator.onError = onScannerError

        #if targetEnvironment(simulator)
        // Camera capture isn't available in the simulator; VisionKit would
        // present a spurious permission prompt if started.
        context.coordinator.update(scanner: controller, regionOfInterest: regionOfInterest, isActive: false)
        Self.log("scanner unavailable: simulator")
        context.coordinator.scheduleError("La scansione dei codici a barre non è disponibile nel simulatore.")
        #else
        context.coordinator.update(scanner: controller, regionOfInterest: regionOfInterest, isActive: isActive)
        #endif
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onCode: onCodeScanned, onError: onScannerError)
    }

    static func dismantleUIViewController(_ controller: DataScannerViewController, coordinator: Coordinator) {
        coordinator.deactivate(scanner: controller)
    }

    private static func message(for error: DataScannerViewController.ScanningUnavailable) -> String {
        switch error {
        case .unsupported:
            "Questo dispositivo non supporta la scansione dei codici a barre."
        case .cameraRestricted:
            "L'accesso alla fotocamera è limitato. Attivalo in Impostazioni per leggere i codici a barre."
        @unknown default:
            "La scansione è temporaneamente non disponibile. Riprova."
        }
    }

    private static func log(_ message: @autoclosure () -> String) {
        #if DEBUG
        print("[BarcodeScanner] \(message())")
        #endif
    }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var onCode: (String, VNBarcodeSymbology) -> Void
        var onError: (String?) -> Void
        private var lastScheduledError: String?
        private var hasScheduledError = false
        private var errorDeliveryGeneration = 0
        private weak var scanner: DataScannerViewController?
        private var latestRegionOfInterest: CGRect = .zero
        private var lastAppliedRegionOfInterest: CGRect?
        private var isUsingFullFrameFallback = false
        private var isScannerRequested = false
        private var roiRetryScheduled = false
        private var roiRetryGeneration = 0
        private var lastROILog: String?
        private var lastAcceptedCode: String?
        private var sameCodeIgnoredUntil = Date.distantPast

        init(onCode: @escaping (String, VNBarcodeSymbology) -> Void, onError: @escaping (String?) -> Void) {
            self.onCode = onCode
            self.onError = onError
        }

        func dataScanner(
            _ dataScanner: DataScannerViewController,
            didAdd addedItems: [RecognizedItem],
            allItems: [RecognizedItem]
        ) {
            handle(items: addedItems, scanner: dataScanner)
        }

        func dataScanner(
            _ dataScanner: DataScannerViewController,
            didUpdate updatedItems: [RecognizedItem],
            allItems: [RecognizedItem]
        ) {
            handle(items: updatedItems, scanner: dataScanner)
        }

        func dataScanner(
            _ dataScanner: DataScannerViewController,
            becameUnavailableWithError error: DataScannerViewController.ScanningUnavailable
        ) {
            guard isScannerRequested, scanner === dataScanner else { return }

            errorDeliveryGeneration += 1
            let message = BarcodeScannerView.message(for: error)
            BarcodeScannerView.log("scanner unavailable: \(String(describing: error))")
            lastScheduledError = message
            hasScheduledError = true
            onError(message)
        }

        func update(
            scanner: DataScannerViewController,
            regionOfInterest: CGRect,
            isActive: Bool
        ) {
            guard isActive else {
                deactivate(scanner: scanner)
                return
            }

            let becameActive = !isScannerRequested
            self.scanner = scanner
            latestRegionOfInterest = regionOfInterest
            isScannerRequested = true
            if becameActive {
                // The product just handled is usually still in view when scanning resumes.
                sameCodeIgnoredUntil = Date().addingTimeInterval(3)
                invalidateRegionOfInterestRetry()
                resetRegionOfInterestState()
            }

            applyRegionOfInterest(to: scanner)
            startScanningIfPossible(scanner)
        }

        func deactivate(scanner: DataScannerViewController? = nil) {
            let scannerToStop = scanner ?? self.scanner
            isScannerRequested = false
            self.scanner = nil
            invalidateRegionOfInterestRetry()
            cancelPendingErrorDelivery()
            if let scannerToStop {
                stopScanning(scannerToStop)
            }
            resetRegionOfInterestState()
        }

        func stopScanning(_ scanner: DataScannerViewController) {
            guard scanner.isScanning else { return }
            scanner.stopScanning()
            BarcodeScannerView.log("scanner stopped")
        }

        func scheduleError(_ error: String?) {
            guard !hasScheduledError || lastScheduledError != error else { return }

            lastScheduledError = error
            hasScheduledError = true
            errorDeliveryGeneration += 1
            let generation = errorDeliveryGeneration

            DispatchQueue.main.async { [weak self] in
                guard let self, self.errorDeliveryGeneration == generation else { return }
                self.onError(error)
            }
        }

        /// Shows a message that clears itself, so one bad read doesn't stick on screen.
        private func showTransientError(_ message: String) {
            errorDeliveryGeneration += 1
            let generation = errorDeliveryGeneration
            onError(message)
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
                guard let self, self.errorDeliveryGeneration == generation else { return }
                self.onError(nil)
            }
        }

        func cancelPendingErrorDelivery() {
            errorDeliveryGeneration += 1
            lastScheduledError = nil
            hasScheduledError = false
        }

        private func applyRegionOfInterest(to scanner: DataScannerViewController) {
            guard latestRegionOfInterest.width > 0, latestRegionOfInterest.height > 0 else {
                logROI("ROI deferred: guide frame is unavailable")
                useFullFrameFallback(on: scanner)
                return
            }

            guard let scannerView = scanner.viewIfLoaded,
                  scannerView.window != nil,
                  !scannerView.bounds.isEmpty else {
                logROI("ROI deferred: scanner view is not attached or laid out")
                useFullFrameFallback(on: scanner)
                scheduleRegionOfInterestRetry()
                return
            }

            let convertedFrame = scannerView.convert(latestRegionOfInterest, from: nil)
            let visibleRegion = convertedFrame.intersection(scannerView.bounds)
            guard !visibleRegion.isNull, !visibleRegion.isEmpty else {
                logROI("ROI rejected: guide frame is outside scanner bounds")
                useFullFrameFallback(on: scanner)
                return
            }

            guard isUsingFullFrameFallback || visibleRegion != lastAppliedRegionOfInterest else { return }

            scanner.regionOfInterest = visibleRegion
            lastAppliedRegionOfInterest = visibleRegion
            isUsingFullFrameFallback = false
            invalidateRegionOfInterestRetry()
            logROI("ROI applied: \(visibleRegion.debugDescription)")
        }

        private func useFullFrameFallback(on scanner: DataScannerViewController) {
            guard !isUsingFullFrameFallback else { return }

            scanner.regionOfInterest = nil
            lastAppliedRegionOfInterest = nil
            isUsingFullFrameFallback = true
        }

        private func resetRegionOfInterestState() {
            lastAppliedRegionOfInterest = nil
            isUsingFullFrameFallback = false
        }

        private func scheduleRegionOfInterestRetry() {
            guard isScannerRequested, !roiRetryScheduled else { return }
            roiRetryScheduled = true
            let generation = roiRetryGeneration

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
                guard let self,
                      self.roiRetryGeneration == generation,
                      self.isScannerRequested else {
                    return
                }
                self.roiRetryScheduled = false
                guard let scanner = self.scanner else {
                    return
                }
                self.applyRegionOfInterest(to: scanner)
                guard self.isScannerRequested,
                      self.scanner === scanner else {
                    return
                }
                self.startScanningIfPossible(scanner)
            }
        }

        private func invalidateRegionOfInterestRetry() {
            roiRetryGeneration += 1
            roiRetryScheduled = false
        }

        private func startScanningIfPossible(_ scanner: DataScannerViewController) {
            guard DataScannerViewController.isSupported else {
                BarcodeScannerView.log("scanner unavailable: unsupported device")
                scheduleError("Questo dispositivo non supporta la scansione dei codici a barre.")
                return
            }

            guard DataScannerViewController.isAvailable else {
                BarcodeScannerView.log("scanner unavailable: camera unavailable")
                scheduleError("La fotocamera non è disponibile. Chiudi le altre app che la usano e riprova.")
                return
            }

            guard !scanner.isScanning else {
                scheduleError(nil)
                return
            }

            do {
                try scanner.startScanning()
                BarcodeScannerView.log("scanner started")
                scheduleError(nil)
            } catch let error as DataScannerViewController.ScanningUnavailable {
                BarcodeScannerView.log("scanner unavailable: \(String(describing: error))")
                scheduleError(BarcodeScannerView.message(for: error))
            } catch {
                BarcodeScannerView.log("scanner unavailable: \(String(reflecting: type(of: error))): \(String(describing: error))")
                scheduleError("Non è stato possibile avviare lo scanner. Riprova.")
            }
        }

        private func logROI(_ message: String) {
            guard message != lastROILog else { return }
            lastROILog = message
            BarcodeScannerView.log(message)
        }

        private func handle(items: [RecognizedItem], scanner: DataScannerViewController) {
            guard isScannerRequested, self.scanner === scanner else { return }

            for item in items {
                guard case .barcode(let barcode) = item else { continue }

                let symbology = barcode.observation.symbology
                guard let code = barcode.payloadStringValue else {
                    BarcodeScannerView.log("nil payload for symbology: \(String(describing: symbology))")
                    continue
                }

                BarcodeScannerView.log("recognized candidate: \(code), symbology: \(String(describing: symbology))")
                let normalized = symbology == .upce
                    ? BarcodeValidator.expandedUPCE(code)
                    : BarcodeValidator.canonicalGTIN(code)
                guard let normalized else {
                    let reason = symbology == .upce
                        ? "UPC-E expansion or GTIN checksum validation failed"
                        : "canonical GTIN checksum validation failed"
                    BarcodeScannerView.log("candidate rejected: \(code), reason: \(reason)")
                    showTransientError("Questo codice a barre non è un codice prodotto supportato.")
                    return
                }
                if normalized == lastAcceptedCode, Date() < sameCodeIgnoredUntil { continue }

                lastAcceptedCode = normalized
                BarcodeScannerView.log("accepted candidate: \(normalized)")
                deactivate(scanner: scanner)
                onCode(normalized, symbology)
                return
            }
        }
    }
}

// MARK: - Camera permission

enum CameraPermission {
    static var status: AVAuthorizationStatus {
        AVCaptureDevice.authorizationStatus(for: .video)
    }

    static func request(_ completion: @escaping @MainActor (Bool) -> Void) {
        AVCaptureDevice.requestAccess(for: .video) { granted in
            Task { @MainActor in completion(granted) }
        }
    }

    @MainActor
    static func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}

// MARK: - Torch button

struct TorchButton: View {
    /// False on devices without a flash and on the simulator; the button is hidden there.
    static let isAvailable = AVCaptureDevice.default(for: .video)?.hasTorch == true

    let isScannerActive: Bool
    @State private var isOn = false

    var body: some View {
        // Toolbar item: the bar supplies the glass and the tap target.
        Button("Torcia", systemImage: isOn ? "flashlight.on.fill" : "flashlight.off.fill", action: toggleTorch)
        .accessibilityValue(isOn ? "Accesa" : "Spenta")
        // Only for a tap: the torch also goes out by itself with the capture session.
        .sensoryFeedback(trigger: isOn) { _, _ in isScannerActive ? .selection : nil }
        // The torch goes out with the capture session.
        .onChange(of: isScannerActive) { _, active in
            if !active { isOn = false }
        }
    }

    private func toggleTorch() {
        guard let device = AVCaptureDevice.default(for: .video), device.hasTorch else { return }
        do {
            try device.lockForConfiguration()
            device.torchMode = device.torchMode == .on ? .off : .on
            isOn = device.torchMode == .on
            device.unlockForConfiguration()
        } catch {
            // Torch unavailable; ignore.
        }
    }
}
