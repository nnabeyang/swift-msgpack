import Foundation
@_exported import RealWorldModels
@_exported import SwiftMsgpack

/// The working tree's `MsgPackEncoder` and `MsgPackDecoder`, for the models of `RealWorldModels`, which take a codec.
public struct Codec: MsgPackCodec {
    private let encoder = MsgPackEncoder()
    private let decoder: MsgPackDecoder

    /// A codec whose decoder scans the input lazily (`.lazyScan`) or eagerly.
    public init(lazy: Bool) {
        decoder = MsgPackDecoder(options: lazy ? .lazyScan : [])
    }

    public func encode<T: Encodable>(_ value: T) throws -> Data {
        try encoder.encode(value)
    }

    public func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        try decoder.decode(type, from: data)
    }
}
