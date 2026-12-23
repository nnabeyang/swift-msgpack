import Foundation
import Serialization
import SwiftMsgpack

// The working tree's SwiftSerialization trait, which only `Current` has: the benchmarks of SerializationDecodeBenchmarks
// compare it with `Current`'s MsgPackDecoder in the same run. The types are inlinable, so that the benchmarks, in another
// module, specialize them as an app specializes its own types.

/// Reads `type` from `data` with the SwiftSerialization trait's `MsgPackDeserializer`. Inlinable, so that `type` is
/// specialized where it's called, as in an app that reads its own types.
@inlinable
public func deserializeWithSerialization<T: CommonDeserializable>(_ type: T.Type, from data: Data) throws -> T {
    try MsgPackDeserializer().deserialize(type, from: data.bytes)
}

/// `PartialPick` for the SwiftSerialization trait: reads the values of `key_0` to `key_<count - 1>` from a map and skips
/// the rest, comparing each key as a `String`.
public struct SerializationPartialPick<Count: PickCount>: CommonDeserializable, Equatable {
    public let entries: [String: String]

    @usableFromInline
    init(entries: [String: String]) {
        self.entries = entries
    }

    @inlinable
    public static func deserialize(
        from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable
    ) throws(DeserializationError) -> Self {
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
            throw .dataCorrupted(message: "\(Count.count - values.count) of the keys are missing")
        }
        return SerializationPartialPick(entries: values)
    }
}

/// `SerializationPartialPick` that matches the keys as bytes (`PickIndex`), without making a `String` of each, as the
/// fields of a `@CommonDeserializable` struct are matched.
public struct SerializationPartialPickFields<Count: PickCount>: CommonDeserializable, Equatable {
    public let entries: [String: String]

    @usableFromInline
    init(entries: [String: String]) {
        self.entries = entries
    }

    @inlinable
    public static func deserialize(
        from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable
    ) throws(DeserializationError) -> Self {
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
            throw .dataCorrupted(message: "\(Count.count - values.count) of the keys are missing")
        }
        return SerializationPartialPickFields(entries: values)
    }
}

/// `SerializationPartialPick` that stops reading keys once it has all it wants and lets `finish()` skip the rest, as
/// `.lazyScan` stops looking for keys once it has found them.
public struct SerializationPartialPickStop<Count: PickCount>: CommonDeserializable, Equatable {
    public let entries: [String: String]

    @usableFromInline
    init(entries: [String: String]) {
        self.entries = entries
    }

    @inlinable
    public static func deserialize(
        from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable
    ) throws(DeserializationError) -> Self {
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
            throw .dataCorrupted(message: "\(Count.count - values.count) of the keys are missing")
        }
        return SerializationPartialPickStop(entries: values)
    }
}

/// `SerializationPartialPickFields` that stops reading keys once it has all it wants and lets `finish()` skip the rest.
public struct SerializationPartialPickFieldsStop<Count: PickCount>: CommonDeserializable, Equatable {
    public let entries: [String: String]

    @usableFromInline
    init(entries: [String: String]) {
        self.entries = entries
    }

    @inlinable
    public static func deserialize(
        from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable
    ) throws(DeserializationError) -> Self {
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
            throw .dataCorrupted(message: "\(Count.count - values.count) of the keys are missing")
        }
        return SerializationPartialPickFieldsStop(entries: values)
    }
}

/// The key `key_<index>` of a map, read from its bytes without making a `String`.
public struct PickIndex: DeserializationField {
    /// The number in the key, or -1 if the key isn't `key_<number>`.
    public let index: Int

    @usableFromInline
    init(index: Int) {
        self.index = index
    }

    @inlinable
    public static func field(for key: UTF8Span) throws(DeserializationError) -> PickIndex {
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

    @inlinable
    public func withUTF8Span<T: ~Copyable, E>(_ closure: (UTF8Span) throws(E) -> T) throws(E) -> T {
        let key = "key_\(index)"
        return try closure(key.utf8Span)
    }
}
