import Foundation
import Security
import IPTVCore
import IPTVDomain

/// iOS Keychain-backed credential store. Never persists secrets to UserDefaults, SwiftData, or logs.
public actor KeychainCredentialStore: CredentialStore {
    private let service: String
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public init(service: String = "com.simpleiptv.player.credentials") {
        self.service = service
    }

    public func saveSecret(_ secret: PlaylistSecret, for reference: PlaylistCredentialReference) async throws {
        guard !reference.key.isEmpty else {
            throw AppError.storageError("Credential reference key cannot be empty.")
        }

        let data: Data
        do {
            data = try encoder.encode(secret)
        } catch {
            throw AppError.storageError("Failed to encode credential payload.")
        }

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: reference.key
        ]

        let attributesToUpdate: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]

        let updateStatus = SecItemUpdate(query as CFDictionary, attributesToUpdate as CFDictionary)
        if updateStatus == errSecSuccess {
            return
        }

        if updateStatus == errSecItemNotFound {
            var addQuery = query
            addQuery[kSecValueData as String] = data
            addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
            guard addStatus == errSecSuccess else {
                throw AppError.storageError("Keychain save failed (status: \(addStatus)).")
            }
            return
        }

        throw AppError.storageError("Keychain update failed (status: \(updateStatus)).")
    }

    public func loadSecret(for reference: PlaylistCredentialReference) async throws -> PlaylistSecret? {
        guard !reference.key.isEmpty else { return nil }

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: reference.key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        if status == errSecItemNotFound {
            return nil
        }
        guard status == errSecSuccess, let data = result as? Data else {
            throw AppError.storageError("Keychain read failed (status: \(status)).")
        }

        do {
            return try decoder.decode(PlaylistSecret.self, from: data)
        } catch {
            throw AppError.storageError("Failed to decode credential payload.")
        }
    }

    public func deleteSecret(for reference: PlaylistCredentialReference) async throws {
        guard !reference.key.isEmpty else { return }

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: reference.key
        ]

        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw AppError.storageError("Keychain delete failed (status: \(status)).")
        }
    }
}

/// Thread-safe in-memory credential store for deterministic unit testing.
public actor InMemoryCredentialStore: CredentialStore {
    private var storage: [String: PlaylistSecret] = [:]

    public init() {}

    public func saveSecret(_ secret: PlaylistSecret, for reference: PlaylistCredentialReference) async throws {
        guard !reference.key.isEmpty else {
            throw AppError.storageError("Credential reference key cannot be empty.")
        }
        storage[reference.key] = secret
    }

    public func loadSecret(for reference: PlaylistCredentialReference) async throws -> PlaylistSecret? {
        storage[reference.key]
    }

    public func deleteSecret(for reference: PlaylistCredentialReference) async throws {
        storage.removeValue(forKey: reference.key)
    }
}
