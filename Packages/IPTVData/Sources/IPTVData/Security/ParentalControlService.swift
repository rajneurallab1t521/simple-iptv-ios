import CryptoKit
import Foundation
import Security

/// Manages parental-control PIN hashing (salted SHA-256 stored in Keychain) and locked category names.
public actor ParentalControlService {
    private let service: String
    private let account = "parental_pin_hash_v1"
    private let defaults: UserDefaults
    private let lockedCategoriesKey = "simpleiptv.parental.lockedCategories"

    private struct PinRecord: Codable {
        let saltHex: String
        let hashHex: String
    }

    public init(
        service: String = "com.simpleiptv.player.parental",
        defaults: UserDefaults = .standard
    ) {
        self.service = service
        self.defaults = defaults
    }

    public func isPinConfigured() -> Bool {
        loadPinRecord() != nil
    }

    public func setPin(_ pin: String) -> Bool {
        let trimmed = pin.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 4 else { return false }

        var saltBytes = [UInt8](repeating: 0, count: 16)
        let status = SecRandomCopyBytes(kSecRandomDefault, saltBytes.count, &saltBytes)
        guard status == errSecSuccess else { return false }

        let saltData = Data(saltBytes)
        let hashData = Self.hash(pin: trimmed, salt: saltData)
        let record = PinRecord(
            saltHex: saltData.map { String(format: "%02x", $0) }.joined(),
            hashHex: hashData.map { String(format: "%02x", $0) }.joined()
        )
        return savePinRecord(record)
    }

    public func verifyPin(_ pin: String) -> Bool {
        guard let record = loadPinRecord(),
              let saltData = Self.dataFromHex(record.saltHex) else {
            return false
        }
        let candidateHex = Self.hash(pin: pin.trimmingCharacters(in: .whitespacesAndNewlines), salt: saltData)
            .map { String(format: "%02x", $0) }
            .joined()
        return candidateHex == record.hashHex
    }

    public func clearPin() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }

    public func lockedCategories() -> Set<String> {
        let arr = defaults.stringArray(forKey: lockedCategoriesKey) ?? []
        return Set(arr)
    }

    public func setCategoryLocked(_ categoryName: String, locked: Bool) {
        var current = lockedCategories()
        if locked {
            current.insert(categoryName)
        } else {
            current.remove(categoryName)
        }
        defaults.set(Array(current).sorted(), forKey: lockedCategoriesKey)
    }

    // MARK: - Helpers

    private static func hash(pin: String, salt: Data) -> Data {
        var input = salt
        input.append(Data(pin.utf8))
        // Key-stretching rounds to slow down offline guessing.
        var digest = Data(SHA256.hash(data: input))
        for _ in 0..<10_000 {
            var roundInput = salt
            roundInput.append(digest)
            digest = Data(SHA256.hash(data: roundInput))
        }
        return digest
    }

    private static func dataFromHex(_ hex: String) -> Data? {
        var data = Data()
        var idx = hex.startIndex
        while idx < hex.endIndex {
            let nextIdx = hex.index(idx, offsetBy: 2, limitedBy: hex.endIndex) ?? hex.endIndex
            guard nextIdx <= hex.endIndex,
                  let byte = UInt8(hex[idx..<nextIdx], radix: 16) else {
                return nil
            }
            data.append(byte)
            idx = nextIdx
        }
        return data
    }

    private func savePinRecord(_ record: PinRecord) -> Bool {
        guard let data = try? JSONEncoder().encode(record) else { return false }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let attrs: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        let updateStatus = SecItemUpdate(query as CFDictionary, attrs as CFDictionary)
        if updateStatus == errSecSuccess { return true }
        if updateStatus == errSecItemNotFound {
            var addQuery = query
            addQuery[kSecValueData as String] = data
            addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            return SecItemAdd(addQuery as CFDictionary, nil) == errSecSuccess
        }
        return false
    }

    private func loadPinRecord() -> PinRecord? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else {
            return nil
        }
        return try? JSONDecoder().decode(PinRecord.self, from: data)
    }
}
