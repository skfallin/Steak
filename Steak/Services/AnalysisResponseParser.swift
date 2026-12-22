import Foundation

enum AnalysisError: Error, Equatable, Sendable {
    case invalidKey, rateLimited, billing, server, timeout, offline, localNetworkDenied
    case refused, truncated, notFood(String), invalidResponse, notConfigured, unreachable

    var isRetryable: Bool { self == .server || self == .timeout || self == .unreachable }
    /// Whether the failed sheet offers "Riprova": the same photo would just be refused again (deck: `error.refused`, `error.notFood`).
    var offersRetry: Bool {
        if case .notFood = self { return false }
        return self != .refused
    }
    /// A wrong model or address is the usual cause of an unreadable or unreachable server: the fix is in settings.
    var opensSettings: Bool { [.invalidKey, .notConfigured, .localNetworkDenied, .invalidResponse, .unreachable].contains(self) }

    /// Stable string stored in `lastErrorCode`.
    var code: String {
        switch self {
        case .invalidKey: "invalidKey"
        case .rateLimited: "rateLimited"
        case .billing: "billing"
        case .server: "server"
        case .timeout: "timeout"
        case .offline: "offline"
        case .localNetworkDenied: "localNetworkDenied"
        case .refused: "refused"
        case .truncated: "truncated"
        case .notFood(let reason): "notFood:" + reason
        case .invalidResponse: "invalidResponse"
        case .notConfigured: "notConfigured"
        case .unreachable: "unreachable"
        }
    }

    init?(code: String) {
        if code.hasPrefix("notFood:") {
            self = .notFood(String(code.dropFirst("notFood:".count)))
            return
        }
        let simple: [AnalysisError] = [.invalidKey, .rateLimited, .billing, .server, .timeout, .offline, .localNetworkDenied, .refused, .truncated, .invalidResponse, .notConfigured, .unreachable]
        guard let match = simple.first(where: { $0.code == code }) else { return nil }
        self = match
    }
}

enum AnalysisResponseParser {
    private struct AnthropicResponse: Decodable {
        struct Block: Decodable {
            let type: String
            let text: String?
        }
        let stopReason: String?
        let content: [Block]?

        enum CodingKeys: String, CodingKey { case stopReason = "stop_reason", content }
    }

    private struct OpenAIResponse: Decodable {
        struct Choice: Decodable {
            struct Message: Decodable { let content: String? }
            let message: Message
        }
        let choices: [Choice]
    }

    static func payload(kind: AIProviderKind, statusCode: Int, body: Data) throws(AnalysisError) -> AnalysisPayload {
        guard statusCode == 200 else { throw failure(statusCode: statusCode, body: body) }

        let text: String
        switch kind {
        case .anthropic:
            guard let response = try? JSONDecoder().decode(AnthropicResponse.self, from: body) else { throw .invalidResponse }
            if response.stopReason == "refusal" { throw .refused }
            if response.stopReason == "max_tokens" || response.stopReason == "model_context_window_exceeded" { throw .truncated }
            // Sonnet 5.6: the text may be unfinished even if it looks like JSON.
            if response.stopReason == "schema_enforcement_failed" { throw .invalidResponse }
            // Thinking blocks may come first: take the first text block.
            guard let first = response.content?.first(where: { $0.type == "text" })?.text else { throw .invalidResponse }
            text = first
        case .openAICompatible:
            guard let response = try? JSONDecoder().decode(OpenAIResponse.self, from: body),
                  let content = response.choices.first?.message.content else { throw .invalidResponse }
            text = content
        }

        guard let json = AnalysisPayload.extractJSONObject(from: text) else { throw .invalidResponse }
        do throws(AnalysisValidationError) {
            return try AnalysisPayload.decodeValidated(json)
        } catch {
            if case .notFood(let reason) = error { throw .notFood(reason) }
            throw .invalidResponse
        }
    }

    /// Maps a transport failure; nil for a cancelled task, which is not an analysis error.
    /// iOS reports a denied local-network permission as "not connected" while the network is up.
    static func transportError(_ code: URLError.Code, isLocalProvider: Bool, networkSatisfied: Bool) -> AnalysisError? {
        switch code {
        case .cancelled: return nil
        case .notConnectedToInternet: return isLocalProvider && networkSatisfied ? .localNetworkDenied : .offline
        case .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff: return .offline
        case .timedOut: return .timeout
        case .cannotConnectToHost, .cannotFindHost: return .unreachable
        default: return .server
        }
    }

    private static func failure(statusCode: Int, body: Data) -> AnalysisError {
        switch statusCode {
        case 401, 403: return .invalidKey
        case 429: return .rateLimited
        case 402: return .billing
        case 408: return .timeout
        case 500...599: return .server
        case 400 where String(decoding: body, as: UTF8.self).lowercased().contains("credit balance"): return .billing
        default: return .invalidResponse
        }
    }
}
