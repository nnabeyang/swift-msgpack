#if Codable
import Foundation
#endif

/// The bytes of one MessagePack value, read and written as they are.
///
/// Use it to put off reading part of the data, such as the payload of an envelope whose kind decides its type: read
/// the envelope with the payload as a `MsgPackRawValue`, then read its bytes as the type the kind names.
///
/// It works with `MsgPackEncoder` and `MsgPackDecoder` (the `Codable` trait), and with `MsgPackSerializer` and
/// `MsgPackDeserializer` (the `SwiftSerialization` trait). Other encoders and serializers can't read or write it.
public struct MsgPackRawValue: Hashable, Sendable {
    #if Codable
    /// The bytes of the value.
    public let data: Data

    public init(_ data: Data) {
        self.data = data
    }

    /// The bytes of the value.
    public var bytes: [UInt8] { [UInt8](data) }

    // Disfavored, so that `MsgPackRawValue(.init())` still means `Data`.
    @_disfavoredOverload
    public init(_ bytes: [UInt8]) {
        self.data = Data(bytes)
    }
    #else
    /// The bytes of the value.
    public let bytes: [UInt8]

    public init(_ bytes: [UInt8]) {
        self.bytes = bytes
    }
    #endif
}

#if Codable
extension MsgPackRawValue: Codable {
    public init(from decoder: Decoder) throws {
        if let decoder = decoder as? _MsgPackDecoder {
            self = try decoder.unwrap(as: Self.self)
            return
        }
        throw DecodingError.dataCorrupted(
            .init(
                codingPath: decoder.codingPath,
                debugDescription: "MsgPackRawValue can only be decoded via MsgPackDecoder."
            ))
    }

    public func encode(to encoder: Encoder) throws {
        if let encoder = encoder as? _MsgPackEncoder {
            try encoder.fill(rawValue: self)
            return
        }
        throw EncodingError.invalidValue(
            self,
            .init(
                codingPath: encoder.codingPath,
                debugDescription: "MsgPackRawValue can only be encoded via MsgPackEncoder."
            ))
    }
}
#endif
