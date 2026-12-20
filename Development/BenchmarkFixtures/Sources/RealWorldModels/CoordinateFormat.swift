// swift-format-ignore-file
// Copied unchanged from swift-serialization's Benchmarks/Benchmarks/JSON/CoordinateFormat.swift (0.1.0, a2d09835c5b49f0e9ef8232d29ed11c8b853b716).

//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift.org open source project
//
// Copyright (c) 2026 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
// See https://swift.org/CONTRIBUTORS.txt for the list of Swift project authors
//
//===----------------------------------------------------------------------===//


import Serialization
import SerializationJSON

struct CoordinateFormat : Codable, Equatable {
    struct CoordinateDescription : Codable, Equatable {
        struct Coordinate : Codable, Equatable {
            let lat : Double
            let long : Double
            init(lat: Double, long: Double) {
                self.lat = lat
                self.long = long
            }

            init(from decoder: Decoder) throws {
                var container = try decoder.unkeyedContainer()
                lat = try container.decode(Double.self)
                long = try container.decode(Double.self)
            }

            func encode(to encoder: Encoder) throws {
                var container = encoder.unkeyedContainer()
                try container.encode(lat)
                try container.encode(long)
            }
        }

        let coordinateLists : [[Coordinate]]
        init(coordinateLists: [[Coordinate]]) {
            self.coordinateLists = coordinateLists
        }

        init(from decoder: Decoder) throws {
            var container = try decoder.unkeyedContainer()
            var result = [[Coordinate]]()
            while !container.isAtEnd {
                try result.append(container.decode([Coordinate].self))
            }
            self.coordinateLists = result
        }

        func encode(to encoder: Encoder) throws {
            var container = encoder.unkeyedContainer()
            for coordinateList in coordinateLists {
                try container.encode(coordinateList)
            }
        }
    }
    struct CoordinateGeometry : Codable, Equatable {
        let coordinates: CoordinateDescription
        init(coordinates: CoordinateDescription) {
            self.coordinates = coordinates
        }
    }
    struct CoordinateFeature : Codable, Equatable {
        let geometry : CoordinateGeometry
        init(geometry: CoordinateGeometry) {
            self.geometry = geometry
        }
    }

    let features : [CoordinateFeature]
    init(features: [CoordinateFeature]) {
        self.features = features
    }
}

extension CoordinateFormat: JSONDeserializable {
    enum Field: Int, JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
        case features
        case unknown
        
        var staticString: StaticString {
            switch self {
            case .features: "features"
            case .unknown: "unknown"
            }
        }
        
        static func field(for key: UTF8Span) -> Self {
            switch UTF8SpanComparator(key) {
            case "features" : .features
            default: .unknown
            }
        }
    }
    
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        var structDeserializer = try deserializer.beginStruct()
        var features: [CoordinateFeature]? = nil
        
        while let field = try structDeserializer.nextField(Field.self) {
            switch field {
            case .features: features = try structDeserializer.nextValue().deserialize([CoordinateFeature].self)
            default: try structDeserializer.nextValue().skip()
            }
        }
        try structDeserializer.finish()
        guard let features else {
            throw .dataCorrupted(message: "Missing required fields")
        }
        return .init(features: features)
    }
}

extension CoordinateFormat: JSONSerializable {
    func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        var dictSerializer = try serializer.beginDictionary()
        try dictSerializer.serialize(field: Field.features) { valueSerializer throws(SerializationError) in
            try valueSerializer.serialize(features)
        }
        try dictSerializer.finish()
    }
}

extension CoordinateFormat.CoordinateFeature: JSONDeserializable {
    enum Field: Int, JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
        case geometry
        case unknown
        
        var staticString: StaticString {
            switch self {
            case .geometry: "geometry"
            case .unknown: "unknown"
            }
        }
        
        static func field(for key: UTF8Span) -> Self {
            switch UTF8SpanComparator(key) {
            case "geometry" : .geometry
            default: .unknown
            }
        }
    }
    
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        var structDeserializer = try deserializer.beginStruct()
        var geometry: CoordinateFormat.CoordinateGeometry? = nil
        
        while let field = try structDeserializer.nextField(Field.self) {
            switch field {
            case .geometry: geometry = try structDeserializer.nextValue().deserialize(CoordinateFormat.CoordinateGeometry.self)
            default: try structDeserializer.nextValue().skip()
            }
        }
        try structDeserializer.finish()
        guard let geometry else {
            throw .dataCorrupted(message: "Missing required fields")
        }
        return .init(geometry: geometry)
    }
}

extension CoordinateFormat.CoordinateFeature: JSONSerializable {
    func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        var dictSerializer = try serializer.beginDictionary()
        try dictSerializer.serialize(field: Field.geometry) { valueSerializer throws(SerializationError) in
            try valueSerializer.serialize(geometry)
        }
        try dictSerializer.finish()
    }
}

extension CoordinateFormat.CoordinateGeometry: JSONDeserializable {
    enum Field: Int, JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
        case coordinates
        case unknown
        
        var staticString: StaticString {
            switch self {
            case .coordinates: "coordinates"
            case .unknown: "unknown"
            }
        }
        
        static func field(for key: UTF8Span) -> Self {
            switch UTF8SpanComparator(key) {
            case "coordinates" : .coordinates
            default: .unknown
            }
        }
    }
    
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        var structDeserializer = try deserializer.beginStruct()
        var coordinates: CoordinateFormat.CoordinateDescription? = nil
        
        while let field = try structDeserializer.nextField(Field.self) {
            switch field {
            case .coordinates: coordinates = try structDeserializer.nextValue().deserialize(CoordinateFormat.CoordinateDescription.self)
            default: try structDeserializer.nextValue().skip()
            }
        }
        try structDeserializer.finish()
        guard let coordinates else {
            throw .dataCorrupted(message: "Missing required fields")
        }
        return .init(coordinates: coordinates)
    }
}

extension CoordinateFormat.CoordinateGeometry: JSONSerializable {
    func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        var dictSerializer = try serializer.beginDictionary()
        try dictSerializer.serialize(field: Field.coordinates) { valueSerializer throws(SerializationError) in
            try valueSerializer.serialize(coordinates)
        }
        try dictSerializer.finish()
    }
}

extension CoordinateFormat.CoordinateDescription: JSONDeserializable {
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        let coordinateLists = try deserializer.deserialize([[Coordinate]].self)
        return .init(coordinateLists: coordinateLists)
    }
}

extension CoordinateFormat.CoordinateDescription: JSONSerializable {
    func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(coordinateLists)
    }
}

extension CoordinateFormat.CoordinateDescription.Coordinate: JSONDeserializable {
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        let coords = try deserializer.deserialize(InlineArray<2, Double>.self)
        return .init(lat: coords[0], long: coords[1])
    }
}

extension CoordinateFormat.CoordinateDescription.Coordinate: JSONSerializable {
    func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        var arraySerializer = try serializer.beginArray(elementCount: 2)
        try arraySerializer.serialize(lat)
        try arraySerializer.serialize(long)
        try arraySerializer.finish()
    }
}




