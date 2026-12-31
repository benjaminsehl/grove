import Foundation
import Security

/// The Home Assistant token, from the Mac's Keychain. It is never written anywhere else.
func homeAssistantToken() -> String? {
    if let token = ProcessInfo.processInfo.environment["HA_TOKEN"] { return token }
    var found: CFTypeRef?
    let query: [CFString: Any] = [
        kSecClass: kSecClassGenericPassword, kSecAttrService: "home-assistant-token", kSecReturnData: true,
    ]
    guard SecItemCopyMatching(query as CFDictionary, &found) == errSecSuccess, let data = found as? Data else { return nil }
    return String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
}
