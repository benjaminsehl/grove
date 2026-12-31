import Foundation
import Security

/// Keeps the server address and its token in the Keychain, on this device only, where the widgets can read them too.
struct ServerKeychain: Sendable {
    private var query: [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: "home-assistant-server"]
    }

    /// The Keychain items that the widgets can read as well.
    private var shared: [CFString: Any] { query.merging([kSecAttrAccessGroup: AppGroup.id]) { $1 } }

    func load() -> Server? {
        if let server = load(shared) { return server }
        // Sign-ins from before there were widgets are where only the app can read them.
        guard let server = load(query) else { return nil }
        try? add(server)
        return server
    }

    /// Replaces what is there, wherever it was kept.
    func save(_ server: Server) throws {
        delete()
        try add(server)
    }

    func delete() {
        SecItemDelete(query as CFDictionary)
    }

    private func load(_ query: [CFString: Any]) -> Server? {
        var result: CFTypeRef?
        let request = query.merging([kSecReturnData: true]) { $1 }
        guard SecItemCopyMatching(request as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data
        else { return nil }
        return try? JSONDecoder().decode(Server.self, from: data)
    }

    private func add(_ server: Server) throws {
        let item = shared.merging([
            kSecValueData: try JSONEncoder().encode(server),
            kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]) { $1 }
        let status = SecItemAdd(item as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
    }
}
