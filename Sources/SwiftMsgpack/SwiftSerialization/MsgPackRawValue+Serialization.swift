#if MSGPACK_SERIALIZATION
import Serialization

// `MsgPackDeserializer` copies the bytes of the value, whatever its type. `MsgPackSerializer` writes `bytes` as they
// are, after checking that they're exactly one well-formed value (`MsgPackEncoder` only checks that they aren't
// empty). Like `MsgPackExtension`, the type is picked out by the serializer and the deserializer (see
// `MsgPackExtension`), so it works inside `@CommonSerializable` types.
extension MsgPackRawValue: CommonSerializable {
    /// Hands the value to `MsgPackDirectSerializer`, which writes its bytes; throws `invalidValue` in other formats.
    public func serialize<S: CommonSerializer & ~Copyable & ~Escapable>(
        to serializer: consuming S
    ) throws(SerializationError) {
        // Struct fields and array elements may come here rather than through the serializer's `serialize(_:)`.
        if S.self == MsgPackDirectSerializer.self {
            try serializer.serialize(self)
            return
        }
        throw .invalidValue("MsgPackRawValue can only be serialized by MsgPackSerializer")
    }
}

extension MsgPackRawValue: CommonDeserializable {
    /// Lets `MsgPackScanningDeserializer` read the bytes of a value; throws `dataCorrupted` in other formats.
    public static func deserialize<D: CommonDeserializer & ~Copyable & ~Escapable>(
        from deserializer: consuming D
    ) throws(DeserializationError) -> MsgPackRawValue {
        if D.self == MsgPackScanningDeserializer.self {
            return try deserializer.deserialize(MsgPackRawValue.self)
        }
        throw .dataCorrupted(message: "MsgPackRawValue can only be deserialized by MsgPackDeserializer")
    }
}
#endif
