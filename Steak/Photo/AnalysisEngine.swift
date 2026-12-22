import Foundation
import Network
import SwiftData
import UIKit
import UserNotifications

/// Sheet to open for an analysis: questions when it needs detail, otherwise confirmation or error.
enum PhotoRoute: Identifiable, Hashable {
    case review(UUID)

    var id: UUID {
        switch self {
        case .review(let id): id
        }
    }
}

/// Runs photo analyses. The queue lives in SwiftData; uploads go through a background URLSession,
/// so a request still finishes, and wakes the app, after the app is suspended.
@MainActor @Observable
final class AnalysisEngine {
    static let shared = AnalysisEngine()
    static let sessionIdentifier = "com.fra.steak.photo-analysis"

    var route: PhotoRoute?

    @ObservationIgnored private let session: URLSession
    @ObservationIgnored private let monitor = NWPathMonitor()
    @ObservationIgnored private let notificationRouter = NotificationRouter()
    /// The live upload of each analysis: a completion from any other task with the same id is stale.
    @ObservationIgnored private var inFlight: [UUID: URLSessionTask] = [:]
    /// Retry slots from `afterFailure`: no pump() caller may send a backing-off analysis early.
    @ObservationIgnored private var notBefore: [UUID: Date] = [:]
    @ObservationIgnored private var isStarted = false
    @ObservationIgnored private var isNetworkSatisfied = false
    @ObservationIgnored private var backgroundEventsDone: CheckedContinuation<Void, Never>?
    @ObservationIgnored private var backgroundEventsFinishedEarly = false

    private static let uploadsFolder = URL.cachesDirectory.appending(path: "AnalysisUploads", directoryHint: .isDirectory)

    private static func uploadFile(for id: UUID) -> URL {
        uploadsFolder.appending(path: "\(id.uuidString).json", directoryHint: .notDirectory)
    }

    private var context: ModelContext { SteakStore.shared.mainContext }

    private init() {
        let configuration = URLSessionConfiguration.background(withIdentifier: Self.sessionIdentifier)
        configuration.sessionSendsLaunchEvents = true
        configuration.isDiscretionary = false
        session = URLSession(configuration: configuration, delegate: AnalysisSessionDelegate(), delegateQueue: nil)
    }

    // MARK: - Lifecycle

    /// Once at launch, before any view can save a new photo.
    func start() {
        guard !isStarted else { return }
        isStarted = true
        UNUserNotificationCenter.current().delegate = notificationRouter
        // Undo windows die with the process, so an unreferenced photo is an orphan. A failed fetch keeps everything.
        if let all = try? context.fetch(FetchDescriptor<DishAnalysis>()) {
            DishPhotoStore.removeOrphans(keeping: Set(all.map(\.photoFilename)))
        }
        Task { await recoverInterruptedAnalyses() }
        monitor.pathUpdateHandler = { path in
            let satisfied = path.status == .satisfied
            // The main queue keeps path updates in order; separate Tasks could swap them.
            DispatchQueue.main.async {
                MainActor.assumeIsolated { AnalysisEngine.shared.networkChanged(satisfied: satisfied) }
            }
        }
        monitor.start(queue: DispatchQueue(label: "com.fra.steak.photo-analysis.network"))
    }

    /// Answers the system's background launch once the session has delivered every pending event.
    func handleBackgroundEvents() async {
        start()
        if backgroundEventsFinishedEarly {
            backgroundEventsFinishedEarly = false
            return
        }
        await withCheckedContinuation { continuation in
            backgroundEventsDone?.resume()
            backgroundEventsDone = continuation
        }
    }

    /// In the foreground no background launch is pending: a flag left by events the system never asked for must not
    /// make the next background wake return before its events arrive.
    func sceneBecameActive() {
        backgroundEventsFinishedEarly = false
        pump()
    }

    fileprivate func finishBackgroundEvents() {
        guard let continuation = backgroundEventsDone else {
            backgroundEventsFinishedEarly = true
            return
        }
        backgroundEventsDone = nil
        continuation.resume()
    }

    /// An analysis with a live upload stays `analyzing` and its delegate completes it; the others go back to the queue.
    private func recoverInterruptedAnalyses() async {
        let tasks = await session.allTasks
        var live = Set<UUID>()
        for task in tasks where task.state == .running || task.state == .suspended {
            guard let id = task.taskDescription.flatMap(UUID.init(uuidString:)) else { continue }
            live.insert(id)
            if inFlight[id] == nil { inFlight[id] = task }
        }
        for analysis in fetch(.analyzing) {
            analysis.progress = AnalysisStateMachine.recoverOnLaunch(analysis.progress, hasLiveTask: live.contains(analysis.id))
        }
        let bodies = (try? FileManager.default.contentsOfDirectory(at: Self.uploadsFolder, includingPropertiesForKeys: nil)) ?? []
        let liveBodies = Set(inFlight.keys.map { Self.uploadFile(for: $0).lastPathComponent })
        for file in bodies where !liveBodies.contains(file.lastPathComponent) {
            try? FileManager.default.removeItem(at: file)
        }
        save()
        pump()
    }

    private func networkChanged(satisfied: Bool) {
        let cameOnline = satisfied && !isNetworkSatisfied
        isNetworkSatisfied = satisfied
        if cameOnline { pump() }
    }

    // MARK: - Queue

    func submit(_ analysis: DishAnalysis) {
        analysis.status = .queued
        save()
        pump()
    }

    func requestRevision(_ analysis: DishAnalysis, correction: String) {
        guard inFlight[analysis.id] == nil else { return } // the UI disables actions while analyzing
        AnalysisNotifications.remove(analysisID: analysis.id)
        analysis.pendingCorrection = correction
        requeue(analysis)
    }

    /// Manual "Riprova": a fresh round of automatic attempts.
    func retry(_ analysis: DishAnalysis) {
        guard inFlight[analysis.id] == nil else { return }
        requeue(analysis)
    }

    private func requeue(_ analysis: DishAnalysis) {
        notBefore[analysis.id] = nil
        analysis.attempts = 0
        analysis.lastErrorCode = nil
        analysis.status = .queued
        save()
        pump()
    }

    /// Stops the upload of a deleted analysis; a no-op when nothing is in flight.
    func cancel(analysisID: UUID) {
        inFlight.removeValue(forKey: analysisID)?.cancel()
        notBefore[analysisID] = nil
        try? FileManager.default.removeItem(at: Self.uploadFile(for: analysisID))
    }

    /// Wipe / reset: stops every upload and removes every request body.
    func cancelAll() {
        for task in inFlight.values { task.cancel() }
        inFlight = [:]
        notBefore = [:]
        try? FileManager.default.removeItem(at: Self.uploadsFolder)
        // If the wipe then fails to save, the analyses must not stay `analyzing` with no upload behind them.
        for analysis in fetch(.analyzing) { analysis.status = .queued }
        save()
        // Analysis results are the app's only notifications.
        let center = UNUserNotificationCenter.current()
        center.removeAllDeliveredNotifications()
        center.removeAllPendingNotificationRequests()
    }

    /// Starts every queued analysis, all in parallel, when the network is up.
    func pump() {
        guard isStarted, isNetworkSatisfied else { return }
        let now = Date.now
        let queued = fetch(.queued).filter { inFlight[$0.id] == nil && AnalysisStateMachine.isDue(notBefore: notBefore[$0.id], now: now) }
        guard !queued.isEmpty else { return }
        let settings = AIProviderSettings.load(from: .standard)
        let apiKey = KeychainStore().read(account: settings.keychainAccount)
        for analysis in queued {
            do throws(AnalysisError) {
                try startUpload(analysis, settings: settings, apiKey: apiKey)
            } catch {
                fail(analysis, with: error)
            }
        }
        save()
    }

    private func startUpload(_ analysis: DishAnalysis, settings: AIProviderSettings, apiKey: String?) throws(AnalysisError) {
        let photo = DishPhotoStore.url(for: analysis.photoFilename)
        guard FileManager.default.fileExists(atPath: photo.path) else { throw .refused }
        // Unreadable before the first unlock: stays queued for the next pump.
        guard let jpeg = try? Data(contentsOf: photo) else { return }

        let revision = analysis.pendingCorrection.map { correction in
            AnalysisInput.Revision(
                currentJSON: AnalysisContext.currentJSON(
                    dishName: analysis.entry?.name ?? "", confidence: analysis.confidence ?? .medium,
                    confidenceReason: analysis.confidenceReason ?? "", ingredients: analysis.ingredients
                ),
                correction: correction,
                manualIDs: analysis.ingredients.filter(\.isManual).map(\.id)
            )
        }
        let input = AnalysisInput(
            jpeg: jpeg,
            context: AnalysisContext.text(chipKeys: analysis.chipKeys, userDetail: analysis.userDetail),
            revision: revision,
            allowQuestions: AnalysisStateMachine.allowsQuestions(analysis.progress)
        )
        // Throws notConfigured when the provider settings are incomplete.
        let (request, body) = try AnalysisRequestBuilder.make(settings: settings, apiKey: apiKey, input: input)

        let file = Self.uploadFile(for: analysis.id)
        do {
            try FileManager.default.createDirectory(at: Self.uploadsFolder, withIntermediateDirectories: true)
            try body.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        } catch {
            return // disk full or similar: stays queued
        }
        let task = session.uploadTask(with: request, fromFile: file)
        task.taskDescription = analysis.id.uuidString
        inFlight[analysis.id] = task
        analysis.status = .analyzing
        analysis.providerRaw = settings.kind.rawValue
        analysis.modelName = settings.modelName
        task.resume()
    }

    // MARK: - Completion

    fileprivate func complete(analysisID id: UUID, taskIdentifier: Int, statusCode: Int?, body: Data, transportError: URLError.Code?, host: String?) {
        if let current = inFlight[id], current.taskIdentifier != taskIdentifier { return } // replaced by a newer upload
        inFlight[id] = nil
        notBefore[id] = nil
        try? FileManager.default.removeItem(at: Self.uploadFile(for: id))
        #if DEBUG
        print("[AnalysisEngine] \(id.uuidString) HTTP \(statusCode.map(String.init) ?? "-")")
        #endif

        // Deleted while in flight (or by a wipe): the result is dropped.
        guard let analysis = fetch(id: id), analysis.status == .analyzing || analysis.status == .queued else { return }

        do throws(AnalysisError) {
            if let transportError {
                let isLocal = host.map(LocalNetworkHost.isLocal) ?? false
                guard let error = AnalysisResponseParser.transportError(transportError, isLocalProvider: isLocal, networkSatisfied: isNetworkSatisfied) else {
                    analysis.status = .queued // cancelled by the system: the next pump sends it again
                    save()
                    return
                }
                throw error
            }
            let kind = analysis.providerRaw.flatMap(AIProviderKind.init(rawValue:)) ?? AIProviderSettings.load(from: .standard).kind
            let payload = try AnalysisResponseParser.payload(kind: kind, statusCode: statusCode ?? 0, body: body)
            succeed(analysis, with: payload)
            save()
            present(analysis)
        } catch {
            fail(analysis, with: error)
            save()
        }
    }

    /// Only a decoded, validated payload reaches the entry.
    private func succeed(_ analysis: DishAnalysis, with payload: AnalysisPayload) {
        let ingredients = analysis.pendingCorrection.map {
            RevisionMerge.apply(revised: payload.storedIngredients, current: analysis.ingredients, correction: $0)
        } ?? payload.storedIngredients
        let progress = AnalysisStateMachine.afterSuccess(analysis.progress, questionCount: payload.questions.count)
        analysis.ingredients = ingredients
        analysis.confidence = payload.confidence
        analysis.confidenceReason = payload.confidenceReason
        analysis.questions = progress.status == .needsDetail ? payload.questions : []
        analysis.pendingCorrection = nil
        analysis.progress = progress
        if let entry = analysis.entry {
            entry.name = payload.dishName.trimmingCharacters(in: .whitespacesAndNewlines)
            entry.applyTotals(ingredients.totals)
        }
    }

    /// Never touches the entry: its values stay as they were.
    private func fail(_ analysis: DishAnalysis, with error: AnalysisError) {
        let (progress, retryAfter) = AnalysisStateMachine.afterFailure(analysis.progress, error: error, hasEstimate: !analysis.ingredients.isEmpty)
        analysis.progress = progress
        if progress.status == .toConfirm { analysis.pendingCorrection = nil } // the failed correction is dropped, the estimate kept
        guard let retryAfter else { return }
        let id = analysis.id
        let due = Date.now.addingTimeInterval(retryAfter)
        notBefore[id] = due
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(retryAfter))
            guard let self else { return }
            // Its own slot only: a later failure may have set a newer one. Clearing it survives wall-clock changes.
            if notBefore[id] == due { notBefore[id] = nil }
            pump()
        }
    }

    /// In the app, the first result opens its sheet; the others wait in the diary. Outside, a notification.
    private func present(_ analysis: DishAnalysis) {
        guard analysis.status == .toConfirm || analysis.status == .needsDetail else { return }
        // `.inactive` too: a banner there would be dropped, since the router has no willPresent.
        if UIApplication.shared.applicationState != .background {
            autoOpen(analysis.id)
        } else {
            AnalysisNotifications.post(for: analysis, dishName: analysis.entry?.name ?? "")
        }
    }

    /// Opens a review the user did not ask for. Over another sheet SwiftUI either dismisses it (losing what the user
    /// typed) or refuses ours and leaves `route` stuck on this dish: skip it, the pending card and the diary still lead there.
    func autoOpen(_ id: UUID) {
        if route == nil, !isPresentingSheet { route = .review(id) }
    }

    /// Any sheet, cover, popover or alert up in the app, including our own review.
    private var isPresentingSheet: Bool {
        UIApplication.shared.connectedScenes.contains {
            ($0 as? UIWindowScene)?.keyWindow?.rootViewController?.presentedViewController != nil
        }
    }

    // MARK: - Store

    private func fetch(_ status: AnalysisStatus) -> [DishAnalysis] {
        let raw = status.rawValue
        return (try? context.fetch(FetchDescriptor<DishAnalysis>(predicate: #Predicate { $0.statusRaw == raw }))) ?? []
    }

    private func fetch(id: UUID) -> DishAnalysis? {
        var descriptor = FetchDescriptor<DishAnalysis>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    private func save() {
        do {
            try context.save()
        } catch {
            context.rollback()
            #if DEBUG
            print("[AnalysisEngine] save failed")
            #endif
        }
    }
}

private extension DishAnalysis {
    var progress: AnalysisProgress {
        get { AnalysisProgress(status: status, attempts: attempts, questionRounds: questionRounds, lastErrorCode: lastErrorCode) }
        set {
            status = newValue.status
            attempts = newValue.attempts
            questionRounds = newValue.questionRounds
            lastErrorCode = newValue.lastErrorCode
        }
    }
}

/// Collects response bytes per task off the main actor and hands each finished upload to the engine.
/// Logs nothing: the request carries the API key and the response carries the user's data.
nonisolated final class AnalysisSessionDelegate: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var buffers: [Int: Data] = [:]

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        lock.withLock { buffers[dataTask.taskIdentifier, default: Data()].append(data) }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
        let body = lock.withLock { buffers.removeValue(forKey: task.taskIdentifier) } ?? Data()
        guard let id = task.taskDescription.flatMap(UUID.init(uuidString:)) else { return }
        let taskIdentifier = task.taskIdentifier
        let statusCode = (task.response as? HTTPURLResponse)?.statusCode
        let transportError = error.map { ($0 as? URLError)?.code ?? .unknown }
        let host = task.originalRequest?.url?.host()
        // The main queue keeps completions in order and ahead of urlSessionDidFinishEvents.
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                AnalysisEngine.shared.complete(analysisID: id, taskIdentifier: taskIdentifier, statusCode: statusCode, body: body, transportError: transportError, host: host)
            }
        }
    }

    func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        DispatchQueue.main.async {
            MainActor.assumeIsolated { AnalysisEngine.shared.finishBackgroundEvents() }
        }
    }
}
