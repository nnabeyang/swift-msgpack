import SwiftMsgpack
import Serialization

// The types the inputs are read as. `Item` and `MixedPayload` hold what ExportFixtures (in Development/BenchmarkFixtures)
// writes with `MsgPackEncoder`; `ServerMessage` is a message that an app's server could send.

@CommonSerializable
@CommonDeserializable
struct Item: Equatable {
    let id: Int
    let name: String
    let active: Bool
}

@CommonSerializable
@CommonDeserializable
struct MixedPayload: Equatable {
    let optional: Int?
    let bools: [Bool]
    let signed: [Int64]
    let unsigned: [UInt64]
    let floats: [Double]
    let shortASCII: String
    let unicode: String
    let longString: String
    @SerializeBy(.bytes)
    let smallData: [UInt8]
    @SerializeBy(.bytes)
    let largeData: [UInt8]
    let timestamps: [MsgPackTimestamp]
}

@CommonSerializable
@CommonDeserializable
struct ServerMessage: Equatable {
    let id: Int
    let text: String
    let sentAt: MsgPackTimestamp
    let tags: [String]
}

// canada: the model of swift-serialization's benchmarks (Development/BenchmarkFixtures/Sources/RealWorldModels/CoordinateFormat.swift)
// without its Codable and JSON conformances, which Embedded Swift can't compile. The structs use the macros rather
// than upstream's hand-written conformances; `CoordinateDescription`, which writes itself as its array, is the array.

@CommonSerializable
@CommonDeserializable
struct CoordinateFormat: Equatable {
    let features: [CoordinateFeature]
}

@CommonSerializable
@CommonDeserializable
struct CoordinateFeature: Equatable {
    let geometry: CoordinateGeometry
}

@CommonSerializable
@CommonDeserializable
struct CoordinateGeometry: Equatable {
    let coordinates: [[Coordinate]]
}

/// `[lat, long]`, as upstream's `Coordinate`.
struct Coordinate: Equatable, CommonSerializable, CommonDeserializable {
    let lat: Double
    let long: Double

    static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Self {
        var lat: Double?
        var long: Double?
        try deserializer.deserializeArray { array throws(DeserializationError) in
            lat = try array.deserializeNext(Double.self)
            long = try array.deserializeNext(Double.self)
        }
        guard let lat, let long else {
            throw .dataCorrupted(message: "Missing required fields")
        }
        return Coordinate(lat: lat, long: long)
    }

    func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        var array = try serializer.beginArray(elementCount: 2)
        try array.serialize(lat)
        try array.serialize(long)
        try array.finish()
    }
}

// partial-map: the values of `key_0` to `key_<count - 1>` of map-1000, the rest skipped, as the benchmark app's
// `SerializationPartialPick` and `SerializationPartialPickFields` (Development/BenchmarkApp/Packages/BenchmarkSupport)
// read them. They are only read.

protocol PickCount {
    static var count: Int { get }
}

enum Pick3: PickCount { static let count = 3 }
enum Pick30: PickCount { static let count = 30 }
enum Pick100: PickCount { static let count = 100 }

/// Reads the values of `key_0` to `key_<count - 1>` from a map and skips the rest, comparing each key as a `String`.
struct PartialPick<Count: PickCount>: CommonDeserializable {
    let entries: [String: String]

    static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Self {
        var wanted = Set<String>(minimumCapacity: Count.count)
        for index in 0 ..< Count.count {
            wanted.insert("key_\(index)")
        }
        var values: [String: String] = [:]
        values.reserveCapacity(Count.count)
        var map = try deserializer.beginDictionary()
        while let key = try map.nextKey() {
            if wanted.contains(key) {
                values[key] = try map.nextValue().deserialize(String.self)
            } else {
                try map.nextValue().skip()
            }
        }
        try map.finish()
        guard values.count == Count.count else {
            throw .dataCorrupted(message: "Missing keys")
        }
        return PartialPick(entries: values)
    }
}

/// `PartialPick` that matches the keys as bytes (`PickIndex`), as the fields of a `@CommonDeserializable` struct are.
struct PartialPickFields<Count: PickCount>: CommonDeserializable {
    let entries: [String: String]

    static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Self {
        var values: [String: String] = [:]
        values.reserveCapacity(Count.count)
        var fields = try deserializer.beginStruct()
        while let field = try fields.nextField(PickIndex.self) {
            if 0 ..< Count.count ~= field.index {
                values["key_\(field.index)"] = try fields.nextValue().deserialize(String.self)
            } else {
                try fields.nextValue().skip()
            }
        }
        try fields.finish()
        guard values.count == Count.count else {
            throw .dataCorrupted(message: "Missing keys")
        }
        return PartialPickFields(entries: values)
    }
}

/// `PartialPick` that stops reading keys once it has all it wants and lets `finish()` skip the rest.
struct PartialPickStop<Count: PickCount>: CommonDeserializable {
    let entries: [String: String]

    static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Self {
        var wanted = Set<String>(minimumCapacity: Count.count)
        for index in 0 ..< Count.count {
            wanted.insert("key_\(index)")
        }
        var values: [String: String] = [:]
        values.reserveCapacity(Count.count)
        var map = try deserializer.beginDictionary()
        while values.count < Count.count, let key = try map.nextKey() {
            if wanted.contains(key) {
                values[key] = try map.nextValue().deserialize(String.self)
            } else {
                try map.nextValue().skip()
            }
        }
        try map.finish()
        guard values.count == Count.count else {
            throw .dataCorrupted(message: "Missing keys")
        }
        return PartialPickStop(entries: values)
    }
}

/// `PartialPickFields` that stops reading keys once it has all it wants and lets `finish()` skip the rest.
struct PartialPickFieldsStop<Count: PickCount>: CommonDeserializable {
    let entries: [String: String]

    static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Self {
        var values: [String: String] = [:]
        values.reserveCapacity(Count.count)
        var fields = try deserializer.beginStruct()
        while values.count < Count.count, let field = try fields.nextField(PickIndex.self) {
            if 0 ..< Count.count ~= field.index {
                values["key_\(field.index)"] = try fields.nextValue().deserialize(String.self)
            } else {
                try fields.nextValue().skip()
            }
        }
        try fields.finish()
        guard values.count == Count.count else {
            throw .dataCorrupted(message: "Missing keys")
        }
        return PartialPickFieldsStop(entries: values)
    }
}

/// The key `key_<index>` of a map, read from its bytes without making a `String`.
struct PickIndex: DeserializationField {
    /// The number in the key, or -1 if the key isn't `key_<number>`.
    let index: Int

    static func field(for key: UTF8Span) throws(DeserializationError) -> PickIndex {
        let bytes = key.span
        // "key_"
        guard bytes.count > 4, bytes[0] == 0x6B, bytes[1] == 0x65, bytes[2] == 0x79, bytes[3] == 0x5F else {
            return PickIndex(index: -1)
        }
        var index = 0
        for i in 4 ..< bytes.count {
            let digit = Int(bytes[i]) - 0x30
            guard 0 ... 9 ~= digit else {
                return PickIndex(index: -1)
            }
            index = index * 10 + digit
        }
        return PickIndex(index: index)
    }

    func withUTF8Span<T: ~Copyable, E>(_ closure: (UTF8Span) throws(E) -> T) throws(E) -> T {
        let key = "key_\(index)"
        return try closure(key.utf8Span)
    }
}
