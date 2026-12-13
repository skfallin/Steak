import Foundation

enum AIProviderKind: String, CaseIterable, Sendable {
    case anthropic, openAICompatible
}

enum AnthropicModel: String, CaseIterable, Sendable {
    case sonnet = "claude-sonnet-5-5"
    case haiku = "claude-haiku-5-5"
}

enum AIProviderSettingsIssue: Equatable {
    case missingKey, missingBaseURL, invalidBaseURL, insecureRemoteURL, missingModel
}

/// Non-secret provider choice, kept in UserDefaults. The API key lives only in the Keychain.
struct AIProviderSettings: Equatable, Sendable {
    var kind: AIProviderKind = .anthropic
    var anthropicModel: AnthropicModel = .sonnet
    var baseURL: String = ""
    var customModel: String = ""

    private enum Key {
        static let provider = "photoAI.provider"
        static let anthropicModel = "photoAI.anthropicModel"
        static let baseURL = "photoAI.baseURL"
        static let customModel = "photoAI.customModel"
    }

    static func load(from defaults: UserDefaults) -> Self {
        AIProviderSettings(
            kind: defaults.string(forKey: Key.provider).flatMap(AIProviderKind.init(rawValue:)) ?? .anthropic,
            anthropicModel: defaults.string(forKey: Key.anthropicModel).flatMap(AnthropicModel.init(rawValue:)) ?? .sonnet,
            baseURL: defaults.string(forKey: Key.baseURL) ?? "",
            customModel: defaults.string(forKey: Key.customModel) ?? ""
        )
    }

    func save(to defaults: UserDefaults) {
        defaults.set(kind.rawValue, forKey: Key.provider)
        defaults.set(anthropicModel.rawValue, forKey: Key.anthropicModel)
        defaults.set(baseURL, forKey: Key.baseURL)
        defaults.set(customModel, forKey: Key.customModel)
    }

    var modelName: String {
        switch kind {
        case .anthropic: anthropicModel.rawValue
        case .openAICompatible: customModel.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    var keychainAccount: String { kind.rawValue }

    /// The base URL with surrounding spaces and trailing slashes removed.
    var normalizedBaseURL: String {
        var text = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while text.hasSuffix("/") { text.removeLast() }
        return text
    }

    func issue(hasKey: Bool) -> AIProviderSettingsIssue? {
        switch kind {
        case .anthropic:
            return hasKey ? nil : .missingKey
        case .openAICompatible:
            guard !normalizedBaseURL.isEmpty else { return .missingBaseURL }
            guard let components = URLComponents(string: normalizedBaseURL),
                  let scheme = components.scheme?.lowercased(), scheme == "http" || scheme == "https",
                  let host = components.host, !host.isEmpty
            else { return .invalidBaseURL }
            if scheme == "http", !LocalNetworkHost.isLocal(host) { return .insecureRemoteURL }
            return modelName.isEmpty ? .missingModel : nil
        }
    }
}

/// Hosts where cleartext HTTP is acceptable: the user's own network.
enum LocalNetworkHost {
    static func isLocal(_ host: String) -> Bool {
        var name = host.lowercased()
        if name.hasPrefix("["), name.hasSuffix("]") { name = String(name.dropFirst().dropLast()) }

        // Anything with a colon is IPv6 and nothing else; a parse failure is never local.
        if name.contains(":") {
            if let zone = name.firstIndex(of: "%") { name = String(name[..<zone]) }
            var v6 = in6_addr()
            guard inet_pton(AF_INET6, name, &v6) == 1 else { return false }
            let b = withUnsafeBytes(of: &v6) { Array($0) }
            let isLoopback = b[0..<15].allSatisfy { $0 == 0 } && b[15] == 1
            return isLoopback || (b[0] == 0xfe && b[1] & 0xc0 == 0x80) || b[0] & 0xfe == 0xfc
        }

        while name.hasSuffix(".") { name.removeLast() }
        guard !name.isEmpty else { return false }

        // inet_aton also takes decimal, hex and octal forms ("134744072", "0x8080808"), which resolvers
        // map to real IPv4 addresses: classify by the address, never by the spelling.
        var v4 = in_addr()
        if inet_aton(name, &v4) != 0 {
            let b = withUnsafeBytes(of: &v4) { Array($0) }
            return b[0] == 10 || b[0] == 127
                || (b[0] == 172 && (16...31).contains(b[1]))
                || (b[0] == 192 && b[1] == 168)
                || (b[0] == 169 && b[1] == 254)
        }
        return name.hasSuffix(".local") || !name.contains(".")
    }
}
