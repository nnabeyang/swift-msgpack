import Foundation
import SwiftMsgpack

// Keep this file the same as the other version's but for the import and the names.

/// The working tree's swift-msgpack.
public struct Current: BenchmarkSubject {
    public typealias Timestamp = MsgPackTimestamp
    public typealias AnyValue = AnyCodable

    public static let version = "current"

    private let encoder = MsgPackEncoder()
    private let decoder: MsgPackDecoder

    public init(lazy: Bool) {
        decoder = MsgPackDecoder(options: lazy ? .lazyScan : [])
    }

    public func encode<T: Encodable>(_ value: T) throws -> Data {
        try encoder.encode(value)
    }

    public func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        try decoder.decode(type, from: data)
    }

    public static func timestamp(seconds: Int64, nanoseconds: Int32) -> MsgPackTimestamp {
        MsgPackTimestamp(seconds: seconds, nanoseconds: nanoseconds)
    }

    public static func anyValue(_ value: HeterogeneousValue) -> AnyCodable {
        switch value {
        case let .int(value): AnyCodable(value)
        case let .string(value): AnyCodable(value)
        case let .bool(value): AnyCodable(value)
        case let .double(value): AnyCodable(value)
        case let .ints(value): AnyCodable(value)
        }
    }

    public static func mapCount(of value: AnyCodable) -> Int? {
        (value.base as? [AnyCodable: AnyCodable])?.count
    }
}
