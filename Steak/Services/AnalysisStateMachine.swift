import Foundation

struct AnalysisProgress: Equatable, Sendable {
    var status: AnalysisStatus
    var attempts: Int
    var questionRounds: Int
    var lastErrorCode: String?
}

/// Pure queue transitions. Never touches the entry's values: on `failed` the engine leaves `FoodEntry` as is.
enum AnalysisStateMachine {
    static let maxAttempts = 3
    static let maxQuestionRounds = 2
    private static let backoff: [TimeInterval] = [2, 10]

    static func allowsQuestions(_ p: AnalysisProgress) -> Bool { p.questionRounds < maxQuestionRounds }

    /// A queued analysis waiting out `afterFailure`'s `retryAfter` is not sent before its slot.
    static func isDue(notBefore: Date?, now: Date) -> Bool { notBefore.map { $0 <= now } ?? true }

    static func afterSuccess(_ p: AnalysisProgress, questionCount: Int) -> AnalysisProgress {
        var next = p
        next.attempts = 0
        next.lastErrorCode = nil
        if questionCount > 0 && allowsQuestions(p) {
            next.status = .needsDetail
            next.questionRounds += 1
        } else {
            next.status = .toConfirm
        }
        return next
    }

    /// `hasEstimate`: a revision of an existing estimate. Giving up returns it to `toConfirm`, error kept, so the estimate stays confirmable.
    static func afterFailure(_ p: AnalysisProgress, error: AnalysisError, hasEstimate: Bool = false) -> (progress: AnalysisProgress, retryAfter: TimeInterval?) {
        var next = p
        if error == .offline {
            next.status = .queued
            return (next, nil)
        }
        next.lastErrorCode = error.code
        let givenUp: AnalysisStatus = hasEstimate ? .toConfirm : .failed
        guard error.isRetryable else {
            next.status = givenUp
            return (next, nil)
        }
        next.attempts += 1
        guard next.attempts < maxAttempts else {
            next.status = givenUp
            return (next, nil)
        }
        next.status = .queued
        return (next, backoff[next.attempts - 1])
    }

    static func recoverOnLaunch(_ p: AnalysisProgress, hasLiveTask: Bool) -> AnalysisProgress {
        guard p.status == .analyzing, !hasLiveTask else { return p }
        var next = p
        next.status = .queued
        return next
    }
}
