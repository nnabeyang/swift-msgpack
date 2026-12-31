#if MSGPACK_SERIALIZATION
import SwiftMsgpack
import Serialization
import Testing

/// Records the `structurePath` of the deserializers of an array of maps whose values are integers.
struct PathRecorder: CommonDeserializable {
    let paths: [String]

    static func deserialize(
        from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable
    ) throws(DeserializationError) -> PathRecorder {
        var paths: [String] = []
        var array = try deserializer.beginArray()
        paths.append(array.structurePath.description)
        while let element = try array.nextElement() {
            paths.append(element.structurePath.description)
            var map = try element.beginDictionary()
            while try map.nextKey() != nil {
                let value = try map.nextValue()
                paths.append(value.structurePath.description)
                _ = try value.deserialize(Int8.self)
            }
            paths.append(map.structurePath.description)
            try map.finish()
        }
        paths.append(array.structurePath.description)
        try array.finish()
        return PathRecorder(paths: paths)
    }
}

/// Hands out a deserializer for each element of an array but deserializes none, so the array skips them.
struct UnreadElements: CommonDeserializable {
    static func deserialize(
        from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable
    ) throws(DeserializationError) -> UnreadElements {
        var array = try deserializer.beginArray()
        while try array.nextElement() != nil {}
        try array.finish()
        return UnreadElements()
    }
}

/// Reads the first element of an array and skips the rest.
struct First: CommonDeserializable {
    let value: Int8

    static func deserialize(
        from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable
    ) throws(DeserializationError) -> First {
        var array = try deserializer.beginArray()
        guard let element = try array.nextElement() else {
            throw .valueNotFound(expected: "an element")
        }
        let value = try element.deserialize(Int8.self)
        try array.finish()
        return First(value: value)
    }
}

/// Arrays of one element nested `levels` deep around `value`.
struct Nest<Value: CommonSerializable>: CommonSerializable {
    let levels: Int
    let value: Value

    func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        guard levels > 0 else {
            try serializer.serialize(value)
            return
        }
        var array = try serializer.beginArray(elementCount: 1)
        try array.serialize(Nest(levels: levels - 1, value: value))
        try array.finish()
    }
}

struct StructurePathTests {
    /// Deserializes `input` as `type`, expecting an error at `path`.
    private func t<X: CommonDeserializable>(
        in input: String, type: X.Type, path: String, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let bytes = [UInt8](hex: input)
        do throws(DeserializationError) {
            let actual = try MsgPackDeserializer().deserialize(type, from: bytes.span.bytes)
            Issue.record("expected an error, got \(actual)", sourceLocation: sourceLocation)
        } catch {
            #expect(error.structurePath?.description == path, "\(error)", sourceLocation: sourceLocation)
        }
    }

    /// Serializes `value`, expecting an error at `path`.
    private func t(in value: some CommonSerializable, path: String, sourceLocation: SourceLocation = #_sourceLocation) {
        do throws(SerializationError) {
            let actual = try MsgPackSerializer().serialize(value) { span in span.withUnsafeBytes { Array($0) } }
            Issue.record("expected an error, got \(actual.hexDescription)", sourceLocation: sourceLocation)
        } catch {
            #expect(error.structurePath?.description == path, "\(error)", sourceLocation: sourceLocation)
        }
    }

    @Test func deserializeErrorsInContainers() {
        // [{"X": 1, "Y": 2}, {"X": "a", "Y": 2}]
        t(in: "9282a15801a15902" + "82a158a161a15902", type: [Pair<Int8>].self, path: "[1].X")
        // {"key": [1, 2, 300]}
        t(in: "81a36b6579930102cd012c", type: [String: [Int8]].self, path: "key[2]")
        // {"pair": {"X": 1, "Y": <missing>}} with "name" first: the input ends inside the nested struct.
        t(in: "82a46e616d65a161a47061697282a15801a159", type: Nested.self, path: "pair.Y")
    }

    @Test func deserializeErrorsUnderKeysOfOtherTypes() {
        // {"map": {-1: 1}}: an integer key.
        t(in: "81a36d617081ff01", type: IntKeys.self, path: "map.-1")
        // {"map": {{"tag": "a"}: {"tag": 1}}}: a map as a key.
        t(in: "81a36d61708181a3746167a16181a374616701", type: StructKeys.self, path: "map.<map>.tag")
        // {bin(01): c1} and {UInt64.max: c1}
        t(in: "81c40101c1", type: MsgPackValue.self, path: "<binary>")
        t(in: "81cfffffffffffffffffc1", type: MsgPackValue.self, path: "18446744073709551615")
    }

    @Test func deserializeErrorsUnderKeysAfterSkippedPairs() {
        // {1: 2, "X" (as str 8): "a", "Y": 2}: the pair with an integer key is skipped before the key "X".
        t(in: "830102d90158a161a15902", type: Pair<Int8>.self, path: "X")
        // [{-1: [1], "X": 1, "Y": "a"}]
        t(in: "9183ff9101a15801a159a161", type: [Pair<Int8>].self, path: "[0].Y")
    }

    @Test func deserializeErrorsOutsideContainers() {
        t(in: "a161", type: Int8.self, path: "")
        t(in: "0101", type: Int8.self, path: "")
        t(in: "9201", type: [Int8].self, path: "[1]")
        // The error is in a key, so it's at the map: [{"X": 1, c1: 2}]
        t(in: "9182a15801c102", type: [Pair<Int8>].self, path: "[0]")
    }

    @Test func deserializeErrorsAfterSkippedValues() {
        // [{"X": 1, "Y": 2, "Z": [1, 2]}, {"X": 1, "Y": "a"}]: "Z" is skipped.
        t(in: "9283a15801a15902a15a920102" + "82a15801a159a161", type: [Pair<Int8>].self, path: "[1].Y")
        // {"a": 1, "b": "x"}: the keys are skipped.
        t(in: "82a16101a162a178", type: ValueSum.self, path: "b")
        // [{"k": [1, c1]}]
        t(in: "9181a16b9201c1", type: MsgPackValue.self, path: "[0].k[1]")
    }

    @Test func deserializeErrorsInSkippedValues() {
        // An array element that is skipped is at the array, like a key: [1, c1]. A struct skips an unknown field through
        // its value deserializer, so that is at the field: {"X": 1, "Z": c1, "Y": 2}.
        t(in: "9201c1", type: UnreadElements.self, path: "")
        t(in: "9201c1", type: [UnreadElements].self, path: "[0]")
        t(in: "83a15801a15ac1a15902", type: Pair<Int8>.self, path: "Z")
        // [1, c1] with only the first element read: finish() skips the second.
        t(in: "9201c1", type: First.self, path: "")
    }

    @Test func errorsDeeperThanTheInitialCapacity() {
        // The path keeps 16 components before it grows.
        let path = String(repeating: "[0]", count: 40)
        t(in: String(repeating: "91", count: 40) + "c1", type: MsgPackValue.self, path: path)
        t(in: Nest(levels: 40, value: Int128.max), path: path)
    }

    @Test func deserializerStructurePath() throws {
        // [{"x": 1}, {"y": 2}]
        let bytes = [UInt8](hex: "9281a1780181a17902")
        let recorder = try MsgPackDeserializer().deserialize(PathRecorder.self, from: bytes.span.bytes)
        #expect(recorder.paths == ["", "[0]", "[0].x", "[0]", "[1]", "[1].y", "[1]", ""])
    }

    @Test func serializeErrorsInContainers() {
        t(in: [Pair<Int128>(X: 1, Y: 1), Pair<Int128>(X: 1, Y: .max)], path: "[1].Y")
        // The element count is wrong for the second array.
        t(in: [ElementSequence<Int8>(elements: [1], elementCount: 1), .init(elements: [1], elementCount: 2)], path: "[1]")
        // A map whose header is inserted at the end.
        t(in: PairSequence(pairs: [("k", [Pair<Int128>(X: .min, Y: 1)])], pairCount: nil), path: "k[0].X")
        t(in: Int128.max, path: "")
    }
}
#endif
