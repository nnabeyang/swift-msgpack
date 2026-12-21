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
