import JavaScriptKit
import SwiftMsgpack
import Serialization

/// What the page does with one input, for the type it is read as.
struct Case {
    /// Reads the bytes once.
    let decode: ([UInt8]) -> Void
    /// Reads the bytes and keeps the value, for `encode`.
    let prepare: ([UInt8]) -> Void
    /// Writes the kept value once, without copying the bytes out; returns their count. Nil for an input that is only
    /// read.
    let encode: (() -> Int)?
    /// Writes the kept value into a new `Uint8Array`. Nil for an input that is only read.
    let encodeToJS: (() -> JSObject)?
    /// Reads the bytes, writes the value and reads it back; returns what went wrong, or nil. For an input that is only
    /// read, checks what was read.
    let check: ([UInt8]) -> String?
}

/// Holds the value a case writes.
final class Box<T> {
    var value: T?
}

/// Keeps the optimizer from dropping a result.
@inline(never)
func sink<T>(_ value: T) {
    withExtendedLifetime(value) {}
}

func makeCase<T: CommonSerializable & CommonDeserializable & Equatable>(_: T.Type) -> Case {
    let box = Box<T>()
    func read(_ bytes: [UInt8]) throws(DeserializationError) -> T {
        try MsgPackDeserializer().deserialize(T.self, from: bytes.span.bytes)
    }
    return Case(
        decode: { bytes in sink(try! read(bytes)) },
        prepare: { bytes in box.value = try! read(bytes) },
        encode: {
            try! MsgPackSerializer().serialize(box.value!) { span in span.byteCount }
        },
        encodeToJS: {
            try! MsgPackSerializer().serialize(box.value!) { span in
                span.withUnsafeBytes { raw in
                    JSTypedArray<UInt8>(buffer: raw.assumingMemoryBound(to: UInt8.self)).jsObject
                }
            }
        },
        check: { bytes in
            // Compared as values: a dictionary is written in another order than it was read in.
            do throws(DeserializationError) {
                let value = try read(bytes)
                let written: [UInt8]
                do throws(SerializationError) {
                    written = try MsgPackSerializer().serialize(value) { span in span.withUnsafeBytes { Array($0) } }
                } catch {
                    return "can't write: \(error)"
                }
                return try read(written) == value ? nil : "reads back as another value"
            } catch {
                return "can't read: \(error)"
            }
        }
    )
}

/// A case that only reads `T`, such as part of a map; `check` returns what is wrong with the value read, or nil.
func makeDecodeCase<T: CommonDeserializable>(_: T.Type, check: @escaping (T) -> String?) -> Case {
    func read(_ bytes: [UInt8]) throws(DeserializationError) -> T {
        try MsgPackDeserializer().deserialize(T.self, from: bytes.span.bytes)
    }
    return Case(
        decode: { bytes in sink(try! read(bytes)) },
        prepare: { _ in },
        encode: nil,
        encodeToJS: nil,
        check: { bytes in
            do throws(DeserializationError) {
                return check(try read(bytes))
            } catch {
                return "can't read: \(error)"
            }
        }
    )
}

/// Checks that `entries` are `key_0` to `key_<count - 1>` of map-1000, each with its value.
func checkPicked(_ entries: [String: String], count: Int) -> String? {
    guard entries.count == count else {
        return "read \(entries.count) entries rather than \(count)"
    }
    for index in 0 ..< count where entries["key_\(index)"] != "value_\(index)" {
        return "key_\(index) has another value"
    }
    return nil
}

/// A partial-map case: the keys compared as `String`s or, with `fields`, as bytes; with `stop`, the keys after the
/// last one wanted are skipped by `finish()`.
func makePickCase<Count: PickCount>(_: Count.Type, fields: Bool, stop: Bool = false) -> Case {
    switch (fields, stop) {
    case (false, false): makeDecodeCase(PartialPick<Count>.self) { checkPicked($0.entries, count: Count.count) }
    case (true, false): makeDecodeCase(PartialPickFields<Count>.self) { checkPicked($0.entries, count: Count.count) }
    case (false, true): makeDecodeCase(PartialPickStop<Count>.self) { checkPicked($0.entries, count: Count.count) }
    case (true, true): makeDecodeCase(PartialPickFieldsStop<Count>.self) { checkPicked($0.entries, count: Count.count) }
    }
}

/// The inputs and their names: the files ExportFixtures writes, and `message`, which the page writes with
/// @msgpack/msgpack. The page refers to them by their index.
let cases: [(name: String, case: Case)] = [
    ("message", makeCase(ServerMessage.self)),
    ("item-array-10", makeCase([Item].self)),
    ("item-array-100", makeCase([Item].self)),
    ("item-array-1000", makeCase([Item].self)),
    ("map-10", makeCase([String: String].self)),
    ("map-1000", makeCase([String: String].self)),
    ("nested-map-100x5", makeCase([String: [String: String]].self)),
    ("mixed-payload", makeCase(MixedPayload.self)),
    ("any-map-100", makeCase(MsgPackValue.self)),
    ("twitter", makeCase(Twitter.self)),
    ("twitter-any", makeCase(MsgPackValue.self)),
    ("canada", makeCase(CoordinateFormat.self)),
    // Only read: part of map-1000, the keys compared as `String`s or, with `fields`, as bytes.
    ("partial-map-3-of-1000", makePickCase(Pick3.self, fields: false)),
    ("partial-map-30-of-1000", makePickCase(Pick30.self, fields: false)),
    ("partial-map-100-of-1000", makePickCase(Pick100.self, fields: false)),
    ("partial-map-fields-3-of-1000", makePickCase(Pick3.self, fields: true)),
    ("partial-map-fields-30-of-1000", makePickCase(Pick30.self, fields: true)),
    ("partial-map-fields-100-of-1000", makePickCase(Pick100.self, fields: true)),
    // The same, but they stop reading keys once they have all they want.
    ("partial-map-stop-3-of-1000", makePickCase(Pick3.self, fields: false, stop: true)),
    ("partial-map-stop-30-of-1000", makePickCase(Pick30.self, fields: false, stop: true)),
    ("partial-map-stop-100-of-1000", makePickCase(Pick100.self, fields: false, stop: true)),
    ("partial-map-fields-stop-3-of-1000", makePickCase(Pick3.self, fields: true, stop: true)),
    ("partial-map-fields-stop-30-of-1000", makePickCase(Pick30.self, fields: true, stop: true)),
    ("partial-map-fields-stop-100-of-1000", makePickCase(Pick100.self, fields: true, stop: true)),
]
