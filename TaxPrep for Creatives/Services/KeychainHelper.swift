// KeychainHelper.swift
// TaxPrep for Creatives
//
// Lightweight Keychain Services wrapper for storing, retrieving, and deleting
// string credentials. Uses kSecAttrAccessibleWhenUnlocked so tokens are only
// accessible while the device is unlocked.

import Foundation
import Security

enum KeychainHelper {

    enum KeychainError: LocalizedError {
        case unexpectedData
        case osStatus(OSStatus)

        var errorDescription: String? {
            switch self {
            case .unexpectedData:
                return "Unexpected data format in Keychain."
            case .osStatus(let status):
                return "Keychain error: \(status)"
            }
        }
    }

    private static let defaultService = Bundle.main.bundleIdentifier ?? "com.taxprepforcreatives"

    // MARK: - Save

    /// Saves a string value to the Keychain.
    /// Uses try-update-then-add: attempts SecItemUpdate first,
    /// falls back to SecItemAdd if the item doesn't exist yet.
    static func save(key: String, value: String, service: String? = nil) throws {
        guard let data = value.data(using: .utf8) else { return }

        let svc = service ?? defaultService

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: svc,
            kSecAttrAccount as String: key,
        ]

        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlocked,
        ]

        // Try update first
        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)

        if updateStatus == errSecItemNotFound {
            // Item doesn't exist yet — add it
            var addQuery = query
            addQuery.merge(attributes) { _, new in new }
            let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
            guard addStatus == errSecSuccess else {
                throw KeychainError.osStatus(addStatus)
            }
        } else if updateStatus != errSecSuccess {
            throw KeychainError.osStatus(updateStatus)
        }
    }

    // MARK: - Retrieve

    /// Retrieves a string value from the Keychain.
    /// Returns nil if the key is not found (this is a normal condition, not an error).
    static func retrieve(key: String, service: String? = nil) -> String? {
        let svc = service ?? defaultService

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: svc,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        guard status == errSecSuccess,
              let data = result as? Data,
              let string = String(data: data, encoding: .utf8) else {
            return nil
        }
        return string
    }

    // MARK: - Delete

    /// Deletes a value from the Keychain. No-op if the key doesn't exist.
    static func delete(key: String, service: String? = nil) {
        let svc = service ?? defaultService

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: svc,
            kSecAttrAccount as String: key,
        ]
        SecItemDelete(query as CFDictionary)
    }
}
