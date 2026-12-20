import Foundation
import SwiftMsgpack

// The models are internal, as upstream has them, so this file hands out what is done with each corpus instead of
// the types.

/// One of swift-serialization's real-world corpora, with the model that reads it.
public struct RealWorldCorpus: Sendable {
    /// The name of the files without the extension: `twitter`, `citm_catalog` or `canada`.
    public let name: String
    /// Reads the JSON into the model, and writes the value as swift-msgpack's `MsgPackEncoder` writes it.
    public let msgpack: @Sendable (_ json: Data) throws -> Data
    /// Throws unless swift-msgpack reads `msgpack` as the value that `JSONDecoder` reads from `json`.
    public let check: @Sendable (_ json: Data, _ msgpack: Data) throws -> Void

    public static let all: [RealWorldCorpus] = [
        corpus("twitter", Twitter.self),
        corpus("citm_catalog", Catalog.self),
        corpus("canada", CoordinateFormat.self),
    ]
}

public struct RealWorldCorpusMismatch: Error, CustomStringConvertible {
    public let description: String
}

private func corpus<T: Codable>(_ name: String, _: T.Type) -> RealWorldCorpus {
    RealWorldCorpus(
        name: name,
        msgpack: { json in
            try MsgPackEncoder().encode(JSONDecoder().decode(T.self, from: json))
        },
        check: { json, msgpack in
            let expected = try JSONDecoder().decode(T.self, from: json)
            let read = try MsgPackDecoder().decode(T.self, from: msgpack)
            guard try same(read, expected) else {
                throw RealWorldCorpusMismatch(description: "\(name): swift-msgpack reads the msgpack as another value")
            }
        }
    )
}

/// Whether two values are the same, compared as JSON with sorted keys: Twitter isn't Equatable, and the order of a
/// dictionary's pairs isn't fixed.
private func same<T: Encodable>(_ a: T, _ b: T) throws -> Bool {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    return try encoder.encode(a) == encoder.encode(b)
}
