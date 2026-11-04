import Foundation
import Security

/// Minimal Keychain wrapper for storing OAuth tokens as generic passwords.
enum KeychainHelper {

    static func save(key: String, value: String) {
        let data = Data(value.utf8)
        // Delete any existing item first (update via delete+add avoids errSecDuplicateItem)
        delete(key: key)
        let query: [CFString: Any] = [
            kSecClass:       kSecClassGenericPassword,
            kSecAttrService: "com.glidex.app",
            kSecAttrAccount: key,
            kSecValueData:   data,
            // Accessible after first unlock — survives sleep, survives reboot
            kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        SecItemAdd(query as CFDictionary, nil)
    }

    static func load(key: String) -> String? {
        let query: [CFString: Any] = [
            kSecClass:            kSecClassGenericPassword,
            kSecAttrService:      "com.glidex.app",
            kSecAttrAccount:      key,
            kSecReturnData:       true,
            kSecMatchLimit:       kSecMatchLimitOne,
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func delete(key: String) {
        let query: [CFString: Any] = [
            kSecClass:       kSecClassGenericPassword,
            kSecAttrService: "com.glidex.app",
            kSecAttrAccount: key,
        ]
        SecItemDelete(query as CFDictionary)
    }
}
