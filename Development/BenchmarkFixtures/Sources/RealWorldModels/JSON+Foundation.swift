// swift-format-ignore-file
// Copied from swift-serialization's Benchmarks/Benchmarks/JSON/JSON+Foundation.swift (0.1.0, a2d09835c5b49f0e9ef8232d29ed11c8b853b716).
// Changed only to mark the conformances of Data and Date @retroactive, which silences the compiler's warnings.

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

import Foundation
import Serialization
import SerializationJSON

internal extension Data {
    init(_copying span: RawSpan) {
        self = span.withUnsafeBytes {
            Data($0)
        }
    }
}

// TODO: Move to Foundation + JSON cross-module import.

extension JSONDeserializer {
    @_alwaysEmitIntoClient
    public func deserialize<T: JSONDeserializable & ~Copyable>(_ type: T.Type, from data: Data) throws(DeserializationError) -> T {
        try self.deserialize(type, from: data.bytes)
    }

    @_disfavoredOverload
    @_alwaysEmitIntoClient
    public func deserialize<T: CommonDeserializable>(_ type: T.Type, from data: Data) throws(DeserializationError) -> T {
        try self.deserialize(type, from: data.bytes)
    }
}

extension JSONSerializer {
    public func serialize(_ value: borrowing some JSONSerializable & ~Copyable) throws(SerializationError) -> Data {
        let bytes: GrowableSerializationBytes = try self.serialize(value)

        let (storage, count) = bytes.deconstruct()
        guard let pointer = storage.baseAddress else { return Data() }
        return Data(bytesNoCopy: pointer, count: count, deallocator: .custom({ptr, _ in ptr.deallocate() }))
    }

    public func serialize(_ value: borrowing some JSONSerializable & CommonSerializable & ~Copyable) throws(SerializationError) -> Data {
        @_transparent func asJSON<TAsJSON: JSONSerializable & ~Copyable>(_ value: borrowing TAsJSON) throws(SerializationError) -> Data {
            try self.serialize(value)
        }
        return try asJSON(value)
    }

    public func serialize(_ value: borrowing some CommonSerializable & ~Copyable) throws(SerializationError) -> Data {
        let bytes: GrowableSerializationBytes = try self.serialize(value)

        let (storage, count) = bytes.deconstruct()
        guard let pointer = storage.baseAddress else { return Data() }
        return Data(bytesNoCopy: pointer, count: count, deallocator: .custom({ptr, _ in ptr.deallocate() }))
    }
}

extension Data: @retroactive JSONDeserializable {
    public static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        try deserializer.deserializeBytes(Visitor())
    }
}

extension Date: @retroactive JSONDeserializable {
    public static func deserialize(from deserializer: consuming some (JSONDeserializerProtocol & ~Copyable & ~Escapable)) throws(DeserializationError) -> Self {
        let interval = try deserializer.deserialize(TimeInterval.self)
        return .init(timeIntervalSinceReferenceDate: interval)
    }
}

extension Data: @retroactive JSONSerializable {
    public func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeBytes(self.bytes)
    }
}

extension Date: @retroactive JSONSerializable {
    public func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self.timeIntervalSinceReferenceDate)
    }
}

// MARK: CommonRoundTrip Adoption

extension Date: @retroactive CommonDeserializable {
    public static func deserialize(from deserializer: consuming some (CommonDeserializer & ~Copyable & ~Escapable)) throws(DeserializationError) -> Self {
        let interval = try deserializer.deserialize(TimeInterval.self)
        return .init(timeIntervalSinceReferenceDate: interval)
    }
}

extension Data: @retroactive CommonDeserializable {
    struct Visitor: DeserializationBytesVisitor {
        typealias DeserializedValue = Data
        func visitBytes(_ span: RawSpan) throws(DeserializationError) -> DeserializedValue {
            span.withUnsafeBytes {
                Data($0)
            }
        }
    }

    public static func deserialize(from deserializer: consuming some (CommonDeserializer & ~Copyable & ~Escapable)) throws(DeserializationError) -> Self {
        try deserializer.deserializeBytes(Visitor())
    }
}

extension Date: @retroactive CommonSerializable {
    public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self.timeIntervalSinceReferenceDate)
    }
}

extension Data: @retroactive CommonSerializable {
    public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeBytes(self.bytes)
    }
}

// Building blocks for Date/Data strategy implementations.

//extension JSONParserDeserializer {
//    internal struct Base64Visitor: DeserializationStringVisitor {
//        public typealias DeserializedValue = Data
//        public func visitString(_ string: String) throws(DeserializationError) -> Data {
//            guard let result = Data(base64Encoded: string) else {
//                throw .dataCorrupted(message: "Invalid base64 serialized string")
//            }
//            return result
//        }
//        public func visitUTF8Bytes(_ buffer: UTF8Span) throws(DeserializationError) -> Data {
//            // TODO: No-copy
//            guard let result = Data(base64Encoded: Data(_copying: buffer.span.bytes)) else {
//                throw .dataCorrupted(message: "Invalid base64 serialized string")
//            }
//            return result
//        }
//        public init() { }
//    }
//
//    internal enum DateNumberVisitor: DeserializationNumberVisitor {
//        typealias DeserializedValue = Date
//
//        case referenceDate
//        case secondsSince1970
//        case msSince1970
//
//        func visit(_ integer: Int64) throws(DeserializationError) -> Date {
//            switch self {
//            case .referenceDate:
//                Date(timeIntervalSinceReferenceDate: TimeInterval(integer))
//            case .secondsSince1970:
//                Date(timeIntervalSince1970: TimeInterval(integer))
//            case .msSince1970:
//                Date(timeIntervalSince1970: TimeInterval(integer) / 1000.0)
//            }
//        }
//        func visit(_ integer: UInt64) throws(DeserializationError) -> Date {
//            switch self {
//            case .referenceDate:
//                Date(timeIntervalSinceReferenceDate: TimeInterval(integer))
//            case .secondsSince1970:
//                Date(timeIntervalSince1970: TimeInterval(integer))
//            case .msSince1970:
//                Date(timeIntervalSince1970: TimeInterval(integer) / 1000.0)
//            }
//        }
//        func visit(_ double: Double) throws(DeserializationError) -> Date {
//            switch self {
//            case .referenceDate:
//                Date(timeIntervalSinceReferenceDate: TimeInterval(double))
//            case .secondsSince1970:
//                Date(timeIntervalSince1970: TimeInterval(double))
//            case .msSince1970:
//                Date(timeIntervalSince1970: TimeInterval(double) / 1000.0)
//            }
//        }
//    }
//
//    internal enum DateStringVistior: DeserializationStringVisitor {
//        typealias DeserializedValue = Date
//
//        case iso8601
//        case formatted(any ParseStrategy)
//
//        // TODO: I'd probably prefer the default to be the other way in this case. Or maybe they both need defaults?
//
//        func visitUTF8Bytes(_ buffer: UTF8Span) throws(DeserializationError) -> Date {
//            // TODO: Inefficient.
//            return try visitString(String(copying: buffer))
//        }
//
//        // TODO: opening the existential here unhappily, since ParseStrategy doesn't have primary associated types.
//        func useParseStrategy<S: ParseStrategy>(_ strategy: S, on input: String) throws(DeserializationError) -> Date {
//            do {
//                return try strategy.parse(input as! S.ParseInput) as! Date
//            } catch {
//                fatalError("TODO: Convert/wrap error")
//            }
//        }
//
//        func visitString(_ string: String) throws(DeserializationError) -> Date {
//            switch self {
//            case .iso8601:
//                guard let date = try? Date.ISO8601FormatStyle().parse(string) else {
//                    throw .dataCorrupted(message: "IS08601 date parsing failed")
//                }
//                return date
//            case .formatted(let parseStrategy):
//                return try self.useParseStrategy(parseStrategy, on: string)
//            }
//        }
//    }
//}
