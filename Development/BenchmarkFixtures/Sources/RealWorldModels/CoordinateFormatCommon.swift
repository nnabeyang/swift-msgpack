// swift-format-ignore-file
// Copied unchanged from swift-serialization's Benchmarks/Benchmarks/JSON/CoordinateFormatCommon.swift (0.1.0, a2d09835c5b49f0e9ef8232d29ed11c8b853b716).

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

// MARK: - CoordinateFormat

extension CoordinateFormat: CommonDeserializable {
    static func deserialize<D: CommonDeserializer & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> CoordinateFormat {
        var structDeserializer = try deserializer.beginStruct()
        var features: [CoordinateFeature]?
        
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

extension CoordinateFormat: CommonSerializable {
    func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        var structSerializer = try serializer.beginStruct(fieldCount: 1)
        try structSerializer.serialize(field: Field.features, value: features)
        try structSerializer.finish()
    }
}

extension CoordinateFormat.Field: SerializationField {
}

// MARK: - CoordinateFeature

extension CoordinateFormat.CoordinateFeature: CommonDeserializable {
    static func deserialize<D: CommonDeserializer & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        var structDeserializer = try deserializer.beginStruct()
        var geometry: CoordinateFormat.CoordinateGeometry?
        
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

extension CoordinateFormat.CoordinateFeature: CommonSerializable {
    func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        var structSerializer = try serializer.beginStruct(fieldCount: 1)
        try structSerializer.serialize(field: Field.geometry, value: geometry)
        try structSerializer.finish()
    }
}

extension CoordinateFormat.CoordinateFeature.Field: SerializationField {
}

// MARK: - CoordinateGeometry

extension CoordinateFormat.CoordinateGeometry: CommonDeserializable {
    static func deserialize<D: CommonDeserializer & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        var structDeserializer = try deserializer.beginStruct()
        var coordinates: CoordinateFormat.CoordinateDescription?
        
        while let field = try structDeserializer.nextField(Field.self) {
            switch field {
            case .coordinates: coordinates = try structDeserializer.nextValue().deserialize(CoordinateFormat.CoordinateDescription.self)
            default: try structDeserializer.nextValue().skip()
            }
        }
        try structDeserializer.finish()
        guard let coordinates else {
            fatalError("Missing required fields")
        }
        return .init(coordinates: coordinates)
    }
}

extension CoordinateFormat.CoordinateGeometry: CommonSerializable {
    func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        var structSerializer = try serializer.beginStruct(fieldCount: 1)
        try structSerializer.serialize(field: Field.coordinates, value: coordinates)
        try structSerializer.finish()
    }
}

extension CoordinateFormat.CoordinateGeometry.Field: SerializationField {
}

// MARK: - CoordinateDescription

extension CoordinateFormat.CoordinateDescription: CommonDeserializable {
    static func deserialize<D: CommonDeserializer & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        let coordinateLists = try deserializer.deserialize([[Coordinate]].self)
        return .init(coordinateLists: coordinateLists)
    }
}

extension CoordinateFormat.CoordinateDescription: CommonSerializable {
    func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try coordinateLists.serialize(to: serializer)
    }
}

// MARK: - Coordinate

extension CoordinateFormat.CoordinateDescription.Coordinate: CommonDeserializable {
    static func deserialize<D: CommonDeserializer & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        var lat: Double?
        var long: Double?
        
        try deserializer.deserializeArray { arrayDeserializer throws(DeserializationError) in
            lat = try arrayDeserializer.deserializeNext(Double.self)
            long = try arrayDeserializer.deserializeNext(Double.self)
        }
        
        guard let lat, let long else {
            throw .dataCorrupted(message: "Missing required fields")
        }
        return .init(lat: lat, long: long)
    }
}

extension CoordinateFormat.CoordinateDescription.Coordinate: CommonSerializable {
    func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        var arraySerializer = try serializer.beginArray(elementCount: 2)
        try arraySerializer.serialize(lat)
        try arraySerializer.serialize(long)
        try arraySerializer.finish()
    }
}
