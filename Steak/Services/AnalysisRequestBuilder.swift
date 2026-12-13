import Foundation

struct AnalysisInput: Sendable {
    struct Revision: Sendable {
        let currentJSON: String
        let correction: String
        let manualIDs: [String]
    }

    let jpeg: Data
    let context: String
    let revision: Revision?
    let allowQuestions: Bool
}

enum AnalysisRequestBuilder {
    static let anthropicVersion = "2026-10-21"

    /// The body is returned apart so the background upload can read it from a file; `httpBody` stays nil.
    /// The key goes only into the auth header.
    static func make(settings: AIProviderSettings, apiKey: String?, input: AnalysisInput) throws(AnalysisError) -> (request: URLRequest, body: Data) {
        let key = (apiKey ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard settings.issue(hasKey: !key.isEmpty) == nil else { throw .notConfigured }

        let system = AnalysisPrompt.system(allowQuestions: input.allowQuestions)
        var text = AnalysisPrompt.userText(context: input.context)
        if let revision = input.revision {
            text += "\n\n" + AnalysisPrompt.revisionText(currentJSON: revision.currentJSON, correction: revision.correction, manualIDs: revision.manualIDs)
        }
        let image = input.jpeg.base64EncodedString()
        let schema = AnalysisPayload.jsonSchema

        let url: URL
        let body: [String: Any]
        var headers = ["content-type": "application/json"]
        switch settings.kind {
        case .anthropic:
            url = URL(string: "https://api.anthropic.com/v1/messages")!
            headers["x-api-key"] = key
            headers["anthropic-version"] = anthropicVersion
            body = [
                "model": settings.modelName,
                "max_tokens": 16000,
                "system": system,
                "output_config": ["effort": "medium", "format": ["type": "json_schema", "schema": schema]],
                "messages": [["role": "user", "content": [
                    ["type": "image", "source": ["type": "base64", "media_type": "image/jpeg", "data": image]],
                    ["type": "text", "text": text],
                ]]],
            ]
        case .openAICompatible:
            // Validated by `issue`, so this cannot fail.
            guard let endpoint = URL(string: settings.normalizedBaseURL + "/chat/completions") else { throw .notConfigured }
            url = endpoint
            if !key.isEmpty { headers["authorization"] = "Bearer " + key }
            body = [
                "model": settings.modelName,
                "messages": [
                    ["role": "system", "content": system],
                    ["role": "user", "content": [
                        ["type": "text", "text": text],
                        ["type": "image_url", "image_url": ["url": "data:image/jpeg;base64," + image]],
                    ]],
                ],
                "response_format": ["type": "json_schema", "json_schema": ["name": "dish_analysis", "strict": true, "schema": schema]],
            ]
        }

        guard let data = try? JSONSerialization.data(withJSONObject: body, options: [.withoutEscapingSlashes]) else { throw .invalidResponse }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 120
        for (field, value) in headers { request.setValue(value, forHTTPHeaderField: field) }
        return (request, data)
    }
}
