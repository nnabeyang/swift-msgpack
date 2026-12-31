#if MSGPACK_SERIALIZATION
import Serialization

/// Serializes `[UInt8]` as bytes rather than as an array of integers: bin 8/16/32 in MessagePack, and whatever
/// representation another format uses for bytes. It deserializes bytes into `[UInt8]`.
///
/// Use it on a field of a struct with the macros:
///
///     @CommonSerializable
///     @CommonDeserializable
///     struct Image {
///         @SerializeBy(.bytes)
///         let pixels: [UInt8]
///     }
///
/// It can't be used on a `[UInt8]?` field, whose value isn't `[UInt8]`.
public struct BytesSerializationStrategy: CommonSerializationStrategy, CommonDeserializationStrategy {
    public typealias Value = [UInt8]

    public init() {}

    public func serialize(
        _ value: borrowing [UInt8],
        to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable
    ) throws(SerializationError) {
        try serializer.serializeBytes(value.span.bytes)
    }

    public func deserialize(
        from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable
    ) throws(DeserializationError) -> [UInt8] {
        try deserializer.deserializeBytes(Visitor())
    }

    struct Visitor: DeserializationBytesVisitor {
        typealias DeserializedValue = [UInt8]

        func visitBytes(_ span: RawSpan) throws(DeserializationError) -> [UInt8] {
            span.withUnsafeBytes { Array($0) }
        }
    }
}

extension CommonSerializationStrategy where Self == BytesSerializationStrategy {
    /// Serializes `[UInt8]` as bytes. See `BytesSerializationStrategy`.
    public static var bytes: BytesSerializationStrategy { .init() }
}

extension CommonDeserializationStrategy where Self == BytesSerializationStrategy {
    /// Deserializes bytes into `[UInt8]`. See `BytesSerializationStrategy`.
    public static var bytes: BytesSerializationStrategy { .init() }
}

extension SerializationStrategySyntax {
    /// Serializes `[UInt8]` as bytes rather than as an array of integers. See `BytesSerializationStrategy`.
    public static var bytes: SerializationStrategySyntax { .init() }
}
#endif
