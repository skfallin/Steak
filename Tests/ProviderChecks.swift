import Foundation

@main
struct ProviderChecks {
    static func main() {
        checkBuilder()
        checkParser()
        checkSettings()
        checkLocalHost()
        checkErrorCodes()
        print("Provider checks passed: builders, parser status mapping, settings issues, local hosts, error codes.")
    }

    static let jpeg = Data([0xFF, 0xD8, 0xFF, 0xD9])

    static func input(revision: AnalysisInput.Revision? = nil, allowQuestions: Bool = true) -> AnalysisInput {
        AnalysisInput(jpeg: jpeg, context: "a casa", revision: revision, allowQuestions: allowQuestions)
    }

    static func json(_ data: Data) -> [String: Any] { try! JSONSerialization.jsonObject(with: data) as! [String: Any] }

    static func fails(_ expected: AnalysisError, _ line: UInt = #line, _ body: () throws -> Void) {
        do { try body() } catch {
            precondition(error as? AnalysisError == expected, "expected \(expected), got \(error), line \(line)")
            return
        }
        preconditionFailure("expected \(expected), got success, line \(line)")
    }

    static func checkBuilder() {
        let anthropic = AIProviderSettings(kind: .anthropic, anthropicModel: .sonnet, baseURL: "", customModel: "")
        let (request, body) = try! AnalysisRequestBuilder.make(settings: anthropic, apiKey: "sk-ant-x", input: input())
        precondition(request.url?.absoluteString == "https://api.anthropic.com/v1/messages" && request.httpMethod == "POST")
        precondition(request.value(forHTTPHeaderField: "x-api-key") == "sk-ant-x")
        precondition(request.value(forHTTPHeaderField: "anthropic-version") == "2026-10-21")
        precondition(request.value(forHTTPHeaderField: "content-type") == "application/json")
        precondition(request.httpBody == nil && request.timeoutInterval == 120)
        let object = json(body)
        precondition(object["model"] as? String == "claude-sonnet-5-6" && object["max_tokens"] as? Int == 16000)
        precondition(object["temperature"] == nil && object["thinking"] == nil)
        precondition((object["system"] as? String)?.isEmpty == false)
        let outputConfig = object["output_config"] as! [String: Any]
        let format = outputConfig["format"] as! [String: Any]
        precondition(format["type"] as? String == "json_schema" && format["schema"] != nil)
        precondition(outputConfig["effort"] as? String == "medium")
        let content = ((object["messages"] as! [[String: Any]])[0]["content"]) as! [[String: Any]]
        let source = content[0]["source"] as! [String: Any]
        precondition(content[0]["type"] as? String == "image" && source["media_type"] as? String == "image/jpeg" && source["type"] as? String == "base64")
        precondition(source["data"] as? String == jpeg.base64EncodedString())
        precondition(content[1]["type"] as? String == "text")
        fails(.notConfigured) { _ = try AnalysisRequestBuilder.make(settings: anthropic, apiKey: nil, input: input()) }
        fails(.notConfigured) { _ = try AnalysisRequestBuilder.make(settings: anthropic, apiKey: "  ", input: input()) }

        let local = AIProviderSettings(kind: .openAICompatible, anthropicModel: .sonnet, baseURL: "http://192.168.1.20:11434/v1/", customModel: "llava")
        let (open, openBody) = try! AnalysisRequestBuilder.make(settings: local, apiKey: "", input: input())
        precondition(open.url?.absoluteString == "http://192.168.1.20:11434/v1/chat/completions")
        precondition(open.value(forHTTPHeaderField: "authorization") == nil && open.httpBody == nil)
        let (keyed, _) = try! AnalysisRequestBuilder.make(settings: local, apiKey: "sk-x", input: input())
        precondition(keyed.value(forHTTPHeaderField: "authorization") == "Bearer sk-x")
        let openObject = json(openBody)
        precondition(openObject["model"] as? String == "llava")
        let messages = openObject["messages"] as! [[String: Any]]
        precondition(messages[0]["role"] as? String == "system" && messages[1]["role"] as? String == "user")
        let parts = messages[1]["content"] as! [[String: Any]]
        precondition(parts[0]["type"] as? String == "text")
        let url = (parts[1]["image_url"] as! [String: Any])["url"] as! String
        precondition(url.hasPrefix("data:image/jpeg;base64,"))
        let responseFormat = openObject["response_format"] as! [String: Any]
        let schemaBox = responseFormat["json_schema"] as! [String: Any]
        precondition(responseFormat["type"] as? String == "json_schema" && schemaBox["name"] as? String == "dish_analysis" && schemaBox["strict"] as? Bool == true && schemaBox["schema"] != nil)
        let insecure = AIProviderSettings(kind: .openAICompatible, anthropicModel: .sonnet, baseURL: "http://example.com/v1", customModel: "m")
        fails(.notConfigured) { _ = try AnalysisRequestBuilder.make(settings: insecure, apiKey: "k", input: input()) }

        // The allowQuestions flag and the revision text reach the request.
        let off = String(data: try! AnalysisRequestBuilder.make(settings: anthropic, apiKey: "k", input: input(allowQuestions: false)).body, encoding: .utf8)!
        precondition(off != String(data: body, encoding: .utf8)!)
        let revision = AnalysisInput.Revision(currentJSON: "{\"x\":1}", correction: "era pollo", manualIDs: ["i2"])
        let revText = String(data: try! AnalysisRequestBuilder.make(settings: anthropic, apiKey: "k", input: input(revision: revision)).body, encoding: .utf8)!
        precondition(revText.contains("era pollo") && revText.contains("i2"))
    }

    static func anthropicBody(text: String, stop: String = "end_turn", thinking: Bool = false) -> Data {
        var blocks: [[String: Any]] = []
        if thinking { blocks.append(["type": "thinking", "thinking": "hmm", "signature": "s"]) }
        blocks.append(["type": "text", "text": text])
        return try! JSONSerialization.data(withJSONObject: ["stop_reason": stop, "content": blocks] as [String: Any])
    }

    static func openAIBody(_ text: String) -> Data {
        try! JSONSerialization.data(withJSONObject: ["choices": [["message": ["content": text]]]] as [String: Any])
    }

    static func checkParser() {
        let validObject: [String: Any] = [
            "is_food": true, "not_food_reason": "", "dish_name": "Pasta",
            "confidence": "high", "confidence_reason": "",
            "ingredients": [["id": "i1", "name": "Pasta", "state": "cotta", "grams": 200, "kcal_per_100g": 150, "protein_per_100g": 5, "carbs_per_100g": 30, "fat_per_100g": 1]] as [[String: Any]],
            "questions": [[String: Any]](),
        ]
        let valid = String(data: try! JSONSerialization.data(withJSONObject: validObject), encoding: .utf8)!
        let ok = try! AnalysisResponseParser.payload(kind: .anthropic, statusCode: 200, body: anthropicBody(text: valid, thinking: true))
        precondition(ok.dishName == "Pasta" && ok.ingredients.count == 1)
        fails(.refused) { _ = try AnalysisResponseParser.payload(kind: .anthropic, statusCode: 200, body: anthropicBody(text: valid, stop: "refusal")) }
        fails(.truncated) { _ = try AnalysisResponseParser.payload(kind: .anthropic, statusCode: 200, body: anthropicBody(text: "{\"is", stop: "max_tokens")) }
        fails(.truncated) { _ = try AnalysisResponseParser.payload(kind: .anthropic, statusCode: 200, body: anthropicBody(text: valid, stop: "model_context_window_exceeded")) }
        fails(.invalidResponse) { _ = try AnalysisResponseParser.payload(kind: .anthropic, statusCode: 200, body: anthropicBody(text: valid, stop: "schema_enforcement_failed")) }
        fails(.invalidResponse) { _ = try AnalysisResponseParser.payload(kind: .anthropic, statusCode: 200, body: anthropicBody(text: "non lo so")) }
        fails(.invalidResponse) { _ = try AnalysisResponseParser.payload(kind: .anthropic, statusCode: 200, body: Data("not json".utf8)) }
        let onlyThinking = try! JSONSerialization.data(withJSONObject: ["stop_reason": "end_turn", "content": [["type": "thinking", "thinking": "x"]]] as [String: Any])
        fails(.invalidResponse) { _ = try AnalysisResponseParser.payload(kind: .anthropic, statusCode: 200, body: onlyThinking) }

        var notFoodObject = validObject
        notFoodObject["is_food"] = false
        notFoodObject["not_food_reason"] = "È un gatto"
        let notFoodText = String(data: try! JSONSerialization.data(withJSONObject: notFoodObject), encoding: .utf8)!
        fails(.notFood("È un gatto")) { _ = try AnalysisResponseParser.payload(kind: .anthropic, statusCode: 200, body: anthropicBody(text: notFoodText)) }

        let empty = Data()
        let statuses: [(Int, AnalysisError)] = [(401, .invalidKey), (403, .invalidKey), (429, .rateLimited), (402, .billing), (408, .timeout), (500, .server), (503, .server), (529, .server), (404, .invalidResponse), (302, .invalidResponse)]
        for (status, expected) in statuses {
            fails(expected) { _ = try AnalysisResponseParser.payload(kind: .anthropic, statusCode: status, body: empty) }
        }
        let credit = Data(#"{"type":"error","error":{"type":"invalid_request_error","message":"Your credit balance is too low"}}"#.utf8)
        fails(.billing) { _ = try AnalysisResponseParser.payload(kind: .anthropic, statusCode: 400, body: credit) }
        fails(.invalidResponse) { _ = try AnalysisResponseParser.payload(kind: .anthropic, statusCode: 400, body: empty) }

        let fenced = openAIBody("Ecco:\n```json\n\(valid)\n```")
        precondition(try! AnalysisResponseParser.payload(kind: .openAICompatible, statusCode: 200, body: fenced).dishName == "Pasta")
        fails(.invalidResponse) { _ = try AnalysisResponseParser.payload(kind: .openAICompatible, statusCode: 200, body: openAIBody("niente json")) }
        fails(.invalidResponse) { _ = try AnalysisResponseParser.payload(kind: .openAICompatible, statusCode: 200, body: Data("{}".utf8)) }
        fails(.rateLimited) { _ = try AnalysisResponseParser.payload(kind: .openAICompatible, statusCode: 429, body: empty) }
    }

    static func checkSettings() {
        func settings(_ kind: AIProviderKind, url: String = "", model: String = "") -> AIProviderSettings {
            AIProviderSettings(kind: kind, anthropicModel: .sonnet, baseURL: url, customModel: model)
        }
        precondition(settings(.anthropic).issue(hasKey: false) == .missingKey)
        precondition(settings(.anthropic).issue(hasKey: true) == nil)
        precondition(settings(.openAICompatible, model: "m").issue(hasKey: false) == .missingBaseURL)
        precondition(settings(.openAICompatible, url: "http://example.com/v1", model: "m").issue(hasKey: true) == .insecureRemoteURL)
        precondition(settings(.openAICompatible, url: "http://134744072:11434/v1", model: "m").issue(hasKey: true) == .insecureRemoteURL)
        precondition(settings(.openAICompatible, url: "http://[2001:db8::1%25en0]:1234/v1", model: "m").issue(hasKey: true) == .insecureRemoteURL)
        precondition(settings(.openAICompatible, url: "example.com", model: "m").issue(hasKey: true) == .invalidBaseURL)
        precondition(settings(.openAICompatible, url: "ftp://example.com", model: "m").issue(hasKey: true) == .invalidBaseURL)
        precondition(settings(.openAICompatible, url: "http://mac-mini:1234", model: "m").issue(hasKey: false) == nil)
        precondition(settings(.openAICompatible, url: "https://api.example.com/v1", model: "m").issue(hasKey: false) == nil)
        precondition(settings(.openAICompatible, url: "https://api.example.com/v1").issue(hasKey: false) == .missingModel)
        precondition(settings(.openAICompatible, url: "https://api.example.com/v1", model: "  ").issue(hasKey: false) == .missingModel)
        precondition(settings(.anthropic).keychainAccount == "anthropic" && settings(.openAICompatible).keychainAccount == "openAICompatible")
        precondition(settings(.anthropic).modelName == "claude-sonnet-5-6")
        precondition(AIProviderSettings(kind: .anthropic, anthropicModel: .haiku, baseURL: "", customModel: "").modelName == "claude-haiku-5-5")
        precondition(settings(.openAICompatible, model: " llava ").modelName == "llava")

        let suite = "ProviderChecks.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(AIProviderSettings.load(from: defaults) == settings(.anthropic))
        let custom = AIProviderSettings(kind: .openAICompatible, anthropicModel: .haiku, baseURL: "http://nas.local:1234/v1", customModel: "llava")
        custom.save(to: defaults)
        precondition(AIProviderSettings.load(from: defaults) == custom)
        for key in ["photoAI.provider", "photoAI.anthropicModel", "photoAI.baseURL", "photoAI.customModel"] { precondition(defaults.object(forKey: key) != nil, key) }
        defaults.set("garbage", forKey: "photoAI.provider")
        precondition(AIProviderSettings.load(from: defaults).kind == .anthropic)
    }

    static func checkLocalHost() {
        for host in ["10.0.0.5", "172.20.1.1", "172.16.0.1", "172.31.255.1", "192.168.1.1", "127.0.0.1", "169.254.1.1", "::1", "fe80::1", "fc00::1", "fd12::1", "nas.local", "NAS.LOCAL", "localhost", "mac-mini", "fe80::1%en0", "[fe80::1]", "[::1]"] {
            precondition(LocalNetworkHost.isLocal(host), host)
        }
        for host in ["172.32.0.1", "172.15.0.1", "8.8.8.8", "example.com", "api.openai.com", "11.0.0.1", "2001:db8::1", "fec0::1", "10.0.0.256", "", "134744072", "0x8080808", "0X8080808", "010", "[2001:db8::1]", "2001:db8::1%en0", "not:an:address", "fe80::zz"] {
            precondition(!LocalNetworkHost.isLocal(host), host)
        }
    }

    static func checkErrorCodes() {
        let all: [AnalysisError] = [.invalidKey, .rateLimited, .billing, .server, .timeout, .offline, .localNetworkDenied, .refused, .truncated, .notFood("È un gatto"), .invalidResponse, .notConfigured, .unreachable]
        for error in all { precondition(AnalysisError(code: error.code) == error, "\(error)") }
        precondition(AnalysisError.notFood("È un gatto").code == "notFood:È un gatto")
        precondition(AnalysisError(code: "boh") == nil)
        precondition(all.filter(\.isRetryable) == [.server, .timeout, .unreachable])
        precondition(all.filter { !$0.offersRetry } == [.refused, .notFood("È un gatto")])
        precondition(all.filter(\.opensSettings) == [.invalidKey, .localNetworkDenied, .invalidResponse, .notConfigured, .unreachable])
    }
}
