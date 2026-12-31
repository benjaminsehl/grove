import Foundation
import Security

/// Keeps the Spotify sign-in in the Keychain, on this device only.
struct SpotifyKeychain: Sendable {
    private var query: [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: "spotify"]
    }

    func load() -> SpotifyTokens? {
        var result: CFTypeRef?
        let request = query.merging([kSecReturnData: true]) { $1 }
        guard SecItemCopyMatching(request as CFDictionary, &result) == errSecSuccess, let data = result as? Data else {
            return nil
        }
        return try? JSONDecoder().decode(SpotifyTokens.self, from: data)
    }

    /// Replaces the old sign-in, or only removes it.
    func save(_ tokens: SpotifyTokens?) {
        SecItemDelete(query as CFDictionary)
        guard let tokens, let data = try? JSONEncoder().encode(tokens) else { return }
        let item = query.merging([
            kSecValueData: data, kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]) { $1 }
        SecItemAdd(item as CFDictionary, nil)
    }
}
