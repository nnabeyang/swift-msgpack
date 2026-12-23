import Foundation

/// A way to write and read MessagePack, so that the caller chooses the options that the models, which are
/// internal, are read and written with.
public protocol MsgPackCodec {
    func encode<T: Encodable>(_ value: T) throws -> Data
    func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T
}
