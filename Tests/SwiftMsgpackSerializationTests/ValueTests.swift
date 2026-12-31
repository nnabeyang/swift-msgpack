#if MSGPACK_SERIALIZATION
import SwiftMsgpack
import Serialization
import Testing

struct ValueTests {
    private func read<T: CommonDeserializable>(
        _: T.Type, _ input: String
    ) throws(DeserializationError) -> T {
        let bytes = [UInt8](hex: input)
        return try MsgPackDeserializer().deserialize(T.self, from: bytes.span.bytes)
    }

    private func t(in input: String, out: MsgPackValue, sourceLocation: SourceLocation = #_sourceLocation) {
        do {
            #expect(try read(MsgPackValue.self, input) == out, sourceLocation: sourceLocation)
        } catch {
            Issue.record("unexpected error: \(error)", sourceLocation: sourceLocation)
        }
    }

    private func error(
        in input: String, _ expected: DeserializeTests.ExpectedError, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        do throws(DeserializationError) {
            let actual = try read(MsgPackValue.self, input)
            Issue.record("expected \(expected), got \(actual)", sourceLocation: sourceLocation)
        } catch {
            #expect(expected.matches(error.kind), "got \(error)", sourceLocation: sourceLocation)
        }
    }

    /// Writes `value`, checks the bytes if `out` is given, and reads them back.
    private func roundTrip<T: CommonSerializable & CommonDeserializable & Equatable>(
        _ value: T, out: String? = nil, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        do {
            let bytes = try MsgPackSerializer().serialize(value) { span in span.withUnsafeBytes { Array($0) } }
            if let out {
                #expect(bytes.hexDescription == out, sourceLocation: sourceLocation)
            }
            let actual = try MsgPackDeserializer().deserialize(T.self, from: bytes.span.bytes)
            #expect(actual == value, sourceLocation: sourceLocation)
        } catch {
            Issue.record("unexpected error: \(error)", sourceLocation: sourceLocation)
        }
    }

    @Test func deserializeScalars() {
        t(in: "c0", out: .nil)
        t(in: "c2", out: false)
        t(in: "c3", out: true)
        t(in: "00", out: 0)
        t(in: "7f", out: 127)
        t(in: "ff", out: -1)
        t(in: "e0", out: -32)
        t(in: "ccff", out: 255)
        t(in: "cdffff", out: 65535)
        t(in: "ceffffffff", out: 4_294_967_295)
        t(in: "cf7fffffffffffffff", out: .int(.max))
        t(in: "cfffffffffffffffff", out: .uint(.max))
        t(in: "cf8000000000000000", out: .uint(UInt64(Int64.max) + 1))
        t(in: "d080", out: -128)
        t(in: "d18000", out: -32768)
        t(in: "d280000000", out: .int(Int64(Int32.min)))
        t(in: "d38000000000000000", out: .int(.min))
    }

    @Test func deserializeFloats() {
        t(in: "ca3fc00000", out: .float(1.5))
        t(in: "cb3ff8000000000000", out: .double(1.5))
        t(in: "cb400921fb54442eea", out: 3.14159265359)
    }

    @Test func deserializeStringsAndBinary() {
        t(in: "a0", out: "")
        t(in: "a3616263", out: "abc")
        t(in: "d903616263", out: "abc")
        t(in: "da0003616263", out: "abc")
        t(in: "db00000003616263", out: "abc")
        t(in: "c403616263", out: .binary([0x61, 0x62, 0x63]))
        t(in: "c50003616263", out: .binary([0x61, 0x62, 0x63]))
        t(in: "c600000003616263", out: .binary([0x61, 0x62, 0x63]))
        t(in: "c400", out: .binary([]))
    }

    @Test func deserializeContainers() {
        t(in: "90", out: [])
        t(in: "9301a161c0", out: [1, "a", nil])
        t(in: "dc000201c3", out: [1, true])
        t(in: "dd0000000201c3", out: [1, true])
        t(in: "80", out: [:])
        t(in: "82a1610101a162", out: ["a": 1, 1: "b"])
        t(in: "de0001c0c0", out: [nil: nil])
        t(in: "df0000000191019101", out: [[1]: [1]])
        t(in: "81a16191810102", out: ["a": [[1: 2]]])
    }

    @Test func deserializeAnyCodableExamples() {
        // the Codable DecodeTests: an array of maps, and maps as keys.
        t(
            in: "9481a3746167a47461673181a3746167a47461673281a3746167a47461673381a3746167a474616734",
            out: [["tag": "tag1"], ["tag": "tag2"], ["tag": "tag3"], ["tag": "tag4"]])
        t(
            in: "8281a3746167a47461673181a3746167a47461673281a3746167a47461673381a3746167a474616734",
            out: [["tag": "tag1"]: ["tag": "tag2"], ["tag": "tag3"]: ["tag": "tag4"]])
    }

    @Test func roundTripAnyCodableExamples() {
        // the Codable testAnyCodable.
        let key: MsgPackValue = .binary(Array("key".utf8))
        roundTrip(MsgPackValue.map([3.14159265359: "pi", key: 0x34]))
        roundTrip(MsgPackValue.map([3.14159265359: ["one", "two", "three"], key: 0x34]))
        let m: MsgPackValue = [3.14159265359: "pi", key: 0x34]
        roundTrip(MsgPackValue.map([12: 12.0, key: m]))
    }

    @Test func serializeValues() {
        roundTrip(MsgPackValue.nil, out: "c0")
        roundTrip(MsgPackValue.bool(true), out: "c3")
        roundTrip(MsgPackValue.int(-1), out: "ff")
        roundTrip(MsgPackValue.int(200), out: "d100c8")
        roundTrip(MsgPackValue.int(.min), out: "d38000000000000000")
        roundTrip(MsgPackValue.uint(.max), out: "cfffffffffffffffff")
        roundTrip(MsgPackValue.float(1.5), out: "ca3fc00000")
        roundTrip(MsgPackValue.double(1.5), out: "cb3ff8000000000000")
        roundTrip(MsgPackValue.string("abc"), out: "a3616263")
        roundTrip(MsgPackValue.binary([1, 2]), out: "c4020102")
        roundTrip(MsgPackValue.array([1, "a", nil]), out: "9301a161c0")
        roundTrip(MsgPackValue.map([1: [2: 3]]), out: "8101810203")
    }

    @Test func valuesInStructs() {
        roundTrip(Document(id: 1, meta: ["a": [1, 2], "b": [nil: true]], extra: .binary([0xFF])))
        roundTrip(Document(id: 2, meta: [:], extra: .nil))
        #expect(
            (try? read(Document.self, "83a2696403a46d65746181a17801a5657874726192c3c2"))
                == Document(id: 3, meta: ["x": 1], extra: [true, false]))
    }

    @Test func deserializeErrors() {
        // Extension types that end early.
        error(in: "d401", .valueNotFound)
        error(in: "c70201ff", .valueNotFound)
        error(in: "c1", .dataCorrupted)
        error(in: "92c1", .dataCorrupted)
        error(in: "", .valueNotFound)
        error(in: "92", .valueNotFound)
        error(in: "81a161", .valueNotFound)
        error(in: "a3", .valueNotFound)
        error(in: "cd01", .valueNotFound)
        // An extension type in a field that isn't read is still skipped.
        #expect((try? read(KeyOnly.self, "82a16bd40102a36b657901")) == KeyOnly(key: 1))
    }
}
#endif
