import Foundation

/// A way to write and read MessagePack, so that the models, which are internal, can be read and written by any
/// version of swift-msgpack: the benchmarks compare the working tree's version with a baseline.
public protocol MsgPackCodec {
    func encode<T: Encodable>(_ value: T) throws -> Data
    func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T
}
