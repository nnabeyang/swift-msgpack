#if MSGPACK_SERIALIZATION
import SwiftMsgpack
import Serialization

// Structs that the tests serialize and deserialize, like those of the Codable tests.

@CommonSerializable
@CommonDeserializable
struct Pair<T: CommonSerializable & CommonDeserializable & Equatable>: Equatable {
    let X: T
    let Y: T
}

@CommonSerializable
@CommonDeserializable
struct PairStr: Equatable {
    let X: String
    let Y: String
}

@CommonSerializable
@CommonDeserializable
struct Empty: Equatable {}

@CommonSerializable
@CommonDeserializable
struct Nested: Equatable {
    let name: String
    let pair: Pair<Int8>
}

@CommonSerializable
@CommonDeserializable
struct Options: Equatable {
    let enabled: Bool
    var limit: Int8?
}

/// Holds bytes, which the Codable tests hold in `Data`.
@CommonSerializable
@CommonDeserializable
struct Blob: Equatable {
    @SerializeBy(.bytes)
    let data: [UInt8]
}

/// Serializes `bytes` with `serializeBytes`, giving `byteCount` as the number of bytes, or `nil`.
struct ByteSequence: CommonSerializable {
    let bytes: [UInt8]
    let byteCount: Int?

    func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeBytes(bytes, byteCount: byteCount)
    }
}

/// Serializes X and Y as an array, like `PairArray` of the Codable tests, which uses an unkeyed container.
struct PairArray: CommonSerializable, CommonDeserializable, Equatable {
    let X: UInt8
    let Y: UInt8

    func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        var array = try serializer.beginArray(elementCount: 2)
        try array.serialize(X)
        try array.serialize(Y)
        try array.finish()
    }

    /// Reads the first two elements; `finish()` skips the rest.
    static func deserialize(
        from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable
    ) throws(DeserializationError) -> PairArray {
        var array = try deserializer.beginArray()
        guard let x = try array.nextElement() else {
            throw .dataCorrupted(message: "Missing X")
        }
        let X = try x.deserialize(UInt8.self)
        guard let y = try array.nextElement() else {
            throw .dataCorrupted(message: "Missing Y")
        }
        let Y = try y.deserialize(UInt8.self)
        try array.finish()
        return PairArray(X: X, Y: Y)
    }
}

/// Reads the second element of an array, leaving the first element's deserializer unused.
struct Second: CommonDeserializable, Equatable {
    let value: UInt8

    static func deserialize(
        from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable
    ) throws(DeserializationError) -> Second {
        var array = try deserializer.beginArray()
        _ = try array.nextElement()
        guard let second = try array.nextElement() else {
            throw .dataCorrupted(message: "Missing the second element")
        }
        let value = try second.deserialize(UInt8.self)
        try array.finish()
        return Second(value: value)
    }
}

/// Serializes `elements` as an array, giving `elementCount` as the number of elements, or `nil`.
struct ElementSequence<Element: CommonSerializable>: CommonSerializable {
    let elements: [Element]
    let elementCount: Int?

    func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        var array = try serializer.beginArray(elementCount: elementCount)
        for element in elements {
            try array.serialize(element)
        }
        try array.finish()
    }
}

/// Serializes `pairs` as a map in order, giving `pairCount` as the number of pairs, or `nil`.
struct PairSequence<Value: CommonSerializable>: CommonSerializable {
    let pairs: [(String, Value)]
    let pairCount: Int?

    func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        var map = try serializer.beginDictionary(pairCount: pairCount)
        for (key, value) in pairs {
            try map.serialize(key: key, value: value)
        }
        try map.finish()
    }
}

@CommonSerializable
@CommonDeserializable
struct Strings: Equatable {
    let a: [String]
}

/// Reads the first pair of a map, whose key is a string, and leaves the rest to `finish()`.
struct FirstPair: CommonDeserializable, Equatable {
    let key: String
    let value: UInt8

    static func deserialize(
        from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable
    ) throws(DeserializationError) -> FirstPair {
        var map = try deserializer.beginDictionary()
        guard let key = try map.nextKey() else {
            throw .dataCorrupted(message: "Empty map")
        }
        let value = try map.nextValue().deserialize(UInt8.self)
        try map.finish()
        return FirstPair(key: key, value: value)
    }
}

/// Skips any value with `skip()`.
struct Skipped: CommonDeserializable, Equatable {
    static func deserialize(
        from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable
    ) throws(DeserializationError) -> Skipped {
        try deserializer.skip()
        return Skipped()
    }
}

/// A struct with 16 fields, one more than a fixmap holds.
@CommonSerializable
@CommonDeserializable
struct Sixteen: Equatable {
    var a: Int = 0
    var b: Int = 0
    var c: Int = 0
    var d: Int = 0
    var e: Int = 0
    var f: Int = 0
    var g: Int = 0
    var h: Int = 0
    var i: Int = 0
    var j: Int = 0
    var k: Int = 0
    var l: Int = 0
    var m: Int = 0
    var n: Int = 0
    var o: Int = 0
    var p: Int = 0
}

/// Reads "x" and "y" with `expectField`, which the macros don't use: in the expected order if the input has it, and
/// otherwise by key.
struct Ordered: CommonDeserializable, Equatable {
    let x: Int8
    let y: Int8

    static func deserialize(
        from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable
    ) throws(DeserializationError) -> Ordered {
        var structDeserializer = try deserializer.beginStruct()
        var x: Int8?
        var y: Int8?
        if let value = try structDeserializer.expectField(required: true, matchingClosure: { String(copying: $0) == "x" }) {
            x = try value.deserialize(Int8.self)
            if let value = try structDeserializer.expectField(required: true, matchingClosure: { String(copying: $0) == "y" }) {
                y = try value.deserialize(Int8.self)
            }
        }
        while let key = try structDeserializer.nextKey() {
            switch key {
            case "x": x = try structDeserializer.nextValue().deserialize(Int8.self)
            case "y": y = try structDeserializer.nextValue().deserialize(Int8.self)
            default: break
            }
        }
        try structDeserializer.finish()
        guard let x, let y else {
            throw .dataCorrupted(message: "Missing x or y")
        }
        return Ordered(x: x, y: y)
    }
}

// Maps whose keys aren't strings, written with `@SerializeBy([.pass : .pass])`.

@CommonSerializable
@CommonDeserializable
struct Small: Hashable {
    let tag: String
}

@CommonSerializable
@CommonDeserializable
struct IntKeys: Equatable {
    @SerializeBy([.pass: .pass])
    let map: [Int8: String]
}

@CommonSerializable
@CommonDeserializable
struct StructKeys: Equatable {
    @SerializeBy([.pass: .pass])
    let map: [Small: Small]
}

/// The standard `Dictionary` conformance, which writes the keys as they are like `@SerializeBy([.pass : .pass])`.
@CommonSerializable
@CommonDeserializable
struct StandardKeys: Equatable {
    let map: [Int: String]
}

@CommonSerializable
@CommonDeserializable
struct StandardStructKeys: Equatable {
    let map: [Small: Small]
}

/// Pairs in order, as a map.
@CommonSerializable
@CommonDeserializable
struct PairList {
    @SerializeBy([.pass: .pass])
    let pairs: [(Int8, Bool)]
}

/// Adds up the values of a map without reading its keys.
struct ValueSum: CommonDeserializable, Equatable {
    let sum: Int

    static func deserialize(
        from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable
    ) throws(DeserializationError) -> ValueSum {
        var map = try deserializer.beginDictionary()
        var sum = 0
        while try map.nextKeyDeserializer() != nil {
            sum += Int(try map.nextValue().deserialize(Int8.self))
        }
        try map.finish()
        return ValueSum(sum: sum)
    }
}

/// A struct with one field named "key", as in the Codable testMsgPackKeyedDecodingContainerAllKeys.
@CommonSerializable
@CommonDeserializable
struct KeyOnly: Equatable {
    let key: Int8
}

/// Fields whose types aren't known in advance.
@CommonSerializable
@CommonDeserializable
struct Document: Equatable {
    let id: Int8
    let meta: [String: MsgPackValue]
    let extra: MsgPackValue
}

// Extension types, from the Codable EncodeTests.

struct Opacity: Equatable, MsgPackExtensionCodable {
    let a: UInt8

    static var extensionType: Int8 { 1 }

    func extensionData() throws(SerializationError) -> [UInt8] { [a] }

    init(a: UInt8) { self.a = a }

    init(extensionData: [UInt8]) throws(DeserializationError) {
        guard extensionData.count == 1 else {
            throw .dataCorrupted(message: "Opacity is 1 byte, not \(extensionData.count)")
        }
        a = extensionData[0]
    }
}

struct Position: MsgPackExtensionSerializable {
    let x: UInt8
    let y: UInt8

    static var extensionType: Int8 { 2 }

    func extensionData() throws(SerializationError) -> [UInt8] { [x, y] }
}

struct SS2: MsgPackExtensionSerializable {
    let a: String

    static var extensionType: Int8 { 3 }

    func extensionData() throws(SerializationError) -> [UInt8] { Array(a.utf8) }
}

struct Ext16: MsgPackExtensionSerializable {
    let a: [UInt8]

    static var extensionType: Int8 { 5 }

    func extensionData() throws(SerializationError) -> [UInt8] { a }
}

/// Extensions inside a type that knows nothing about MessagePack.
@CommonSerializable
@CommonDeserializable
struct Layer: Equatable {
    let name: String
    let opacity: Opacity
    let history: [Opacity]
    let mask: Opacity?
    let named: [String: Opacity]
}

/// Picks its own form for each format: an extension of type 1 in MessagePack, and a number elsewhere.
struct Shade: Equatable, CommonSerializable, CommonDeserializable {
    let level: UInt8

    func serialize<S: CommonSerializer & ~Copyable & ~Escapable>(to serializer: consuming S) throws(SerializationError) {
        if S.self == MsgPackDirectSerializer.self {
            try serializer.serialize(MsgPackExtension(type: 1, data: [level]))
        } else {
            try serializer.serialize(level)
        }
    }

    static func deserialize<D: CommonDeserializer & ~Copyable & ~Escapable>(
        from deserializer: consuming D
    ) throws(DeserializationError) -> Shade {
        if D.self == MsgPackScanningDeserializer.self {
            return Shade(level: try deserializer.deserialize(MsgPackExtension.self).data.first ?? 0)
        }
        return Shade(level: try deserializer.deserialize(UInt8.self))
    }
}

@CommonSerializable
@CommonDeserializable
struct Shades: Equatable {
    let shade: Shade
    let shades: [Shade]
}

// Raw values, from the Codable MsgPackRawValueTests.

/// An envelope whose payload is read later, once its kind is known.
@CommonSerializable
@CommonDeserializable
struct Envelope: Equatable {
    let kind: String
    let payload: MsgPackRawValue
}

/// What the Codable tests put in an envelope.
@CommonSerializable
@CommonDeserializable
struct EnvelopeOf<Payload: CommonSerializable & CommonDeserializable & Equatable>: Equatable {
    let kind: String
    let payload: Payload
}

@CommonSerializable
@CommonDeserializable
struct SamplePayload: Equatable {
    let n: Int
    let label: String
}

/// The timestamps of the Codable `All`.
@CommonSerializable
@CommonDeserializable
struct Timestamps: Equatable {
    let time32: MsgPackTimestamp
    let time32_min: MsgPackTimestamp
    let time64: MsgPackTimestamp
    let time64_min: MsgPackTimestamp
    let time96: MsgPackTimestamp
    let time96_min: MsgPackTimestamp
}

// Enums, as `MsgPackEncoder` writes them with Codable's synthesized conformances.

@CommonSerializable
@CommonDeserializable
enum Plain: Equatable {
    case a
    case b
    @SerializedName("in_progress") case inProgress
}

@CommonSerializable
@CommonDeserializable
enum Assoc: Equatable {
    case none
    case one(Int)
    case labeled(x: Int, name: String)
    case two(Int, String)
    case mixed(Int, name: String)
}

/// A raw-value enum without the macros: `RawRepresentable`'s conformance writes the raw value, as Codable does.
enum Raw: String, CommonSerializable, CommonDeserializable {
    case a
    case b
}

/// Raw-value enums with the macros, which also write the raw value (since swift-serialization 0.1.0).
@CommonSerializable
@CommonDeserializable
enum MacroRaw: String, Equatable {
    case a
    case renamed = "c"
}

@CommonSerializable
@CommonDeserializable
enum MacroRawInt: Int, Equatable {
    case low = 1
    case high = 300
}

@CommonSerializable
@CommonDeserializable
struct MacroRawHolder: Equatable {
    let s: MacroRaw
    let i: MacroRawInt
}

@CommonSerializable
@CommonDeserializable
struct Task: Equatable {
    let status: Plain
    let shape: Assoc
    let raw: Raw
    var next: Assoc?
    let history: [Assoc]
}

/// Writes `.one` with the associated value count it is given, whatever it writes.
struct WrongCount: CommonSerializable {
    let count: Int

    func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        var values = try serializer.beginEnumCase("one".utf8Span, associatedValueCount: count)
        try values.serialize(key: "_0", value: 1)
        try values.finish()
    }
}
#endif
