import Foundation

/// Packs requests and replies small enough to send between iPhone and Watch, which allow about 64 KB.
enum WatchMessage {
    /// Where the iPhone puts its news for the Watch face.
    static let glanceKey = "glance"

    static func pack(_ value: some Encodable) throws -> Data {
        let data = try JSONEncoder().encode(value) as NSData
        return try data.compressed(using: .zlib) as Data
    }

    static func unpack<Value: Decodable>(_ type: Value.Type, from data: Data) throws -> Value {
        try JSONDecoder().decode(type, from: (data as NSData).decompressed(using: .zlib) as Data)
    }
}
