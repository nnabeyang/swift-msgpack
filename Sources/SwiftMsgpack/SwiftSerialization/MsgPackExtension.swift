#if MSGPACK_SERIALIZATION
import Serialization

/// A MessagePack extension type: a type number and the data that goes with it.
///
/// `MsgPackSerializer` writes this value as fixext 1/2/4/8/16 or ext 8/16/32, and `MsgPackDeserializer` reads it
/// from any of them. Other formats write it as the array `[type, data]`, with `data` as bytes (SerializationJSON writes them as an array of numbers).
///
/// This type carries a format-specific value through the common layer. The MessagePack serializer and deserializer
/// implement the `CommonSerializer`/`CommonDeserializer` requirements that take a generic `CommonSerializable`
/// (`CommonDeserializable`) value, and treat a value as an extension when its type is `MsgPackExtension`. So a type
/// with an extension field needs only `@CommonSerializable`, as with Codable, and also works with other formats.
/// The cost, compared with format-specific protocols and macros like SerializationJSON's `@JSONSerializable`:
///
/// - Only the carrier types of this library reach MessagePack-specific operations.
/// - A serializer that wraps this library's serializer gets the array instead of an extension, without an error.
/// - Struct keys don't get a format-specific fast path.
public struct MsgPackExtension: Hashable, Sendable {
    /// The extension type number. Negative numbers are reserved by the MessagePack specification (-1 is Timestamp).
    public var type: Int8
    public var data: [UInt8]

    public init(type: Int8, data: [UInt8]) {
        self.type = type
        self.data = data
    }
}

extension MsgPackExtension: CommonSerializable {
    /// Hands the value to `MsgPackDirectSerializer`, which writes an extension; writes the array `[type, data]` in
    /// other formats.
    public func serialize<S: CommonSerializer & ~Copyable & ~Escapable>(
        to serializer: consuming S
    ) throws(SerializationError) {
        // Struct fields and array elements may come here rather than through the serializer's `serialize(_:)`.
        if S.self == MsgPackDirectSerializer.self {
            try serializer.serialize(self)
            return
        }
        var array = try serializer.beginArray(elementCount: 2)
        try array.elementSerializer().serialize(type)
        try array.elementSerializer().serializeBytes(data.span.bytes)
        try array.finish()
    }
}

extension MsgPackExtension: CommonDeserializable {
    /// Lets `MsgPackScanningDeserializer` read an extension; reads the array `[type, data]` in other formats.
    public static func deserialize<D: CommonDeserializer & ~Copyable & ~Escapable>(
        from deserializer: consuming D
    ) throws(DeserializationError) -> MsgPackExtension {
        if D.self == MsgPackScanningDeserializer.self {
            return try deserializer.deserialize(MsgPackExtension.self)
        }
        var array = try deserializer.beginArray()
        let type = try array.deserializeRequiredNext(Int8.self)
        let data = try array.deserializeRequiredNext { element throws(DeserializationError) in
            try element.deserializeBytes(BytesSerializationStrategy.Visitor())
        }
        try array.finish()
        return MsgPackExtension(type: type, data: data)
    }
}

/// A type written as a MessagePack extension, like `MsgPackEncodable` for `MsgPackEncoder`.
///
/// Conforming types get `serialize(to:)`, which writes a `MsgPackExtension`: an extension in MessagePack, and the array
/// `[type, data]` in other formats. To write something else in other formats, implement `serialize(to:)` and check
/// the serializer's type: `S.self == MsgPackDirectSerializer.self` in MessagePack.
public protocol MsgPackExtensionSerializable: CommonSerializable {
    /// The extension type number.
    static var extensionType: Int8 { get }

    /// The data of the extension, without the type number.
    func extensionData() throws(SerializationError) -> [UInt8]
}

extension MsgPackExtensionSerializable {
    public func serialize(
        to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable
    ) throws(SerializationError) {
        try serializer.serialize(MsgPackExtension(type: Self.extensionType, data: try extensionData()))
    }
}

/// A type read from a MessagePack extension, like `MsgPackDecodable` for `MsgPackDecoder`.
///
/// Conforming types get `deserialize(from:)`, which reads a `MsgPackExtension` and throws `dataCorrupted` if its type
/// number isn't `extensionType`.
public protocol MsgPackExtensionDeserializable: CommonDeserializable {
    /// The extension type number.
    static var extensionType: Int8 { get }

    /// Creates a value from the data of the extension, without the type number.
    init(extensionData: [UInt8]) throws(DeserializationError)
}

extension MsgPackExtensionDeserializable {
    public static func deserialize(
        from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable
    ) throws(DeserializationError) -> Self {
        let value = try deserializer.deserialize(MsgPackExtension.self)
        guard value.type == extensionType else {
            throw .dataCorrupted(message: "Extension type \(value.type) isn't \(extensionType)")
        }
        return try Self(extensionData: value.data)
    }
}

public typealias MsgPackExtensionCodable = MsgPackExtensionSerializable & MsgPackExtensionDeserializable
#endif
