import Foundation
import Security

struct KeychainError: Error, Equatable {
    let status: OSStatus
}

/// API keys live here and nowhere else. Readable after the first unlock so the
/// engine can resume the queue while the screen is locked; never synced or backed up.
struct KeychainStore {
    let service: String

    init(service: String = "com.fra.steak.photoAI") {
        self.service = service
    }

    private func identity(_ account: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: account]
    }

    func read(account: String) -> String? {
        var query = identity(account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// Trims whitespace and newlines (pasted keys carry them). An empty value removes the entry.
    func save(_ value: String, account: String) throws {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return delete(account: account) }
        let data = Data(trimmed.utf8)
        let attributes: [String: Any] = [kSecValueData as String: data, kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]

        var status = SecItemUpdate(identity(account) as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            status = SecItemAdd(identity(account).merging(attributes) { $1 } as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw KeychainError(status: status) }
    }

    func delete(account: String) {
        SecItemDelete(identity(account) as CFDictionary)
    }
}
