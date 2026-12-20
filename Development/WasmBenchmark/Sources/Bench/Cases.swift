import JavaScriptKit
import SwiftMsgpack
import Serialization

/// What the page does with one input, for the type it is read as.
struct Case {
    /// Reads the bytes once.
    let decode: ([UInt8]) -> Void
    /// Reads the bytes and keeps the value, for `encode`.
    let prepare: ([UInt8]) -> Void
    /// Writes the kept value once, without copying the bytes out; returns their count.
    let encode: () -> Int
    /// Writes the kept value into a new `Uint8Array`.
    let encodeToJS: () -> JSObject
    /// Reads the bytes, writes the value and reads it back; returns what went wrong, or nil.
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
]
