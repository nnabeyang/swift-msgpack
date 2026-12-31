#if MSGPACK_SERIALIZATION
import Serialization

/// A MessagePack value of any type, like `AnyCodable` for `MsgPackDecoder`. Use it to read data whose types aren't known in
/// advance, such as maps whose keys aren't strings.
///
/// Integers that fit in `Int64` are `.int`, whatever format they were written in; only larger ones are `.uint`.
/// `.int` is written in the smallest signed format, as `Int64` is, so a uint 8 such as 200 comes back as int 16.
/// float 32 is `.float` and float 64 is `.double`, so each is written back in its own format. Maps are dictionaries, so
/// the order of their pairs isn't kept. Extension types are `.extension`, which `AnyCodable` can't read.
public enum MsgPackValue: Hashable, Sendable {
    case `nil`
    case bool(Bool)
    /// An integer that fits in `Int64`.
    case int(Int64)
    /// An integer larger than `Int64.max`.
    case uint(UInt64)
    case float(Float)
    case double(Double)
    case string(String)
    case binary([UInt8])
    case array([MsgPackValue])
    case map([MsgPackValue: MsgPackValue])
    /// An extension type. Other formats write it as the array `[type, data]`; see `MsgPackExtension`.
    case `extension`(MsgPackExtension)

    /// An integer as `.int` if it fits in `Int64`, otherwise as `.uint`.
    public static func integer(_ value: UInt64) -> MsgPackValue {
        if let value = Int64(exactly: value) {
            return .int(value)
        }
        return .uint(value)
    }
}

extension MsgPackValue: CommonSerializable {
    public func serialize(
        to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable
    ) throws(SerializationError) {
        switch self {
        case .nil:
            try serializer.serializeNil()
        case .bool(let value):
            try serializer.serialize(value)
        case .int(let value):
            try serializer.serialize(value)
        case .uint(let value):
            try serializer.serialize(value)
        case .float(let value):
            try serializer.serialize(value)
        case .double(let value):
            try serializer.serialize(value)
        case .string(let value):
            try serializer.serialize(value)
        case .binary(let value):
            try serializer.serializeBytes(value.span.bytes)
        case .array(let value):
            try serializer.serialize(value)
        case .map(let value):
            var map = try serializer.beginDictionary(pairCount: value.count)
            for (key, value) in value {
                try map.keySerializer().serialize(key)
                try map.valueSerializer().serialize(value)
            }
            try map.finish()
        case .extension(let value):
            try serializer.serialize(value)
        }
    }
}

extension MsgPackValue: CommonDeserializable {
    public static func deserialize(
        from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable
    ) throws(DeserializationError) -> MsgPackValue {
        try deserializer.deserializeAny(Visitor())
    }

    struct Visitor: CommonDeserializationVisitor {
        typealias DeserializedValue = MsgPackValue

        func visit(_ value: Bool) throws(DeserializationError) -> MsgPackValue { .bool(value) }
        func visit(_ value: Int) throws(DeserializationError) -> MsgPackValue { .int(Int64(value)) }
        func visit(_ value: Int8) throws(DeserializationError) -> MsgPackValue { .int(Int64(value)) }
        func visit(_ value: Int16) throws(DeserializationError) -> MsgPackValue { .int(Int64(value)) }
        func visit(_ value: Int32) throws(DeserializationError) -> MsgPackValue { .int(Int64(value)) }
        func visit(_ value: Int64) throws(DeserializationError) -> MsgPackValue { .int(value) }
        func visit(_ value: UInt) throws(DeserializationError) -> MsgPackValue { .integer(UInt64(value)) }
        func visit(_ value: UInt8) throws(DeserializationError) -> MsgPackValue { .int(Int64(value)) }
        func visit(_ value: UInt16) throws(DeserializationError) -> MsgPackValue { .int(Int64(value)) }
        func visit(_ value: UInt32) throws(DeserializationError) -> MsgPackValue { .int(Int64(value)) }
        func visit(_ value: UInt64) throws(DeserializationError) -> MsgPackValue { .integer(value) }

        func visit(_ value: Int128) throws(DeserializationError) -> MsgPackValue {
            if let value = Int64(exactly: value) {
                return .int(value)
            }
            if let value = UInt64(exactly: value) {
                return .uint(value)
            }
            throw .dataCorrupted(message: "Int128 \(value) doesn't fit in 64 bits")
        }

        func visit(_ value: UInt128) throws(DeserializationError) -> MsgPackValue {
            guard let value = UInt64(exactly: value) else {
                throw .dataCorrupted(message: "UInt128 \(value) doesn't fit in 64 bits")
            }
            return .integer(value)
        }

        func visit(_ value: Float) throws(DeserializationError) -> MsgPackValue { .float(value) }
        func visit(_ value: Double) throws(DeserializationError) -> MsgPackValue { .double(value) }
        func visitString(_ value: String) throws(DeserializationError) -> MsgPackValue { .string(value) }

        func visitUTF8Bytes(_ buffer: UTF8Span) throws(DeserializationError) -> MsgPackValue {
            .string(String(copying: buffer))
        }

        func visitBytes(_ span: RawSpan) throws(DeserializationError) -> MsgPackValue {
            .binary(span.withUnsafeBytes { Array($0) })
        }

        func visitNone() throws(DeserializationError) -> MsgPackValue { .nil }

        func visit(
            deserializer: inout some CommonDictionaryDeserializer & ~Copyable & ~Escapable
        ) throws(DeserializationError) -> MsgPackValue {
            var result: [MsgPackValue: MsgPackValue] = [:]
            if let capacity = deserializer.capacityHint {
                result.reserveCapacity(capacity)
            }
            while let key = try deserializer.nextKeyDeserializer() {
                let key = try key.deserialize(MsgPackValue.self)
                result[key] = try deserializer.nextValue().deserialize(MsgPackValue.self)
            }
            return .map(result)
        }

        func visit(
            deserializer: inout some CommonArrayDeserializer & ~Copyable & ~Escapable
        ) throws(DeserializationError) -> MsgPackValue {
            var result: [MsgPackValue] = []
            if let capacity = deserializer.capacityHint {
                result.reserveCapacity(capacity)
            }
            while let element = try deserializer.nextElement() {
                result.append(try element.deserialize(MsgPackValue.self))
            }
            return .array(result)
        }
    }
}

extension MsgPackValue: ExpressibleByNilLiteral {
    public init(nilLiteral: ()) { self = .nil }
}

extension MsgPackValue: ExpressibleByBooleanLiteral {
    public init(booleanLiteral value: Bool) { self = .bool(value) }
}

extension MsgPackValue: ExpressibleByIntegerLiteral {
    public init(integerLiteral value: Int64) { self = .int(value) }
}

extension MsgPackValue: ExpressibleByFloatLiteral {
    public init(floatLiteral value: Double) { self = .double(value) }
}

extension MsgPackValue: ExpressibleByStringLiteral {
    public init(stringLiteral value: String) { self = .string(value) }
}

extension MsgPackValue: ExpressibleByArrayLiteral {
    public init(arrayLiteral elements: MsgPackValue...) { self = .array(elements) }
}

extension MsgPackValue: ExpressibleByDictionaryLiteral {
    public init(dictionaryLiteral elements: (MsgPackValue, MsgPackValue)...) {
        var map: [MsgPackValue: MsgPackValue] = [:]
        for (key, value) in elements {
            map[key] = value
        }
        self = .map(map)
    }
}
#endif
