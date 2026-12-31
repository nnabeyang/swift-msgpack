#if MSGPACK_SERIALIZATION
import SwiftMsgpack
import Serialization
import SerializationJSON
import Testing

struct ExtensionTests {
    private func write<T: CommonSerializable>(_ value: T) throws(SerializationError) -> String {
        try MsgPackSerializer().serialize(value) { span in span.withUnsafeBytes { Array($0) } }.hexDescription
    }

    private func read<T: CommonDeserializable>(_: T.Type, _ input: String) throws(DeserializationError) -> T {
        try MsgPackDeserializer().deserialize(T.self, from: [UInt8](hex: input).span.bytes)
    }

    private func t<T: CommonSerializable>(in value: T, out: String, sourceLocation: SourceLocation = #_sourceLocation) {
        do {
            #expect(try write(value) == out, sourceLocation: sourceLocation)
        } catch {
            Issue.record("unexpected error: \(error)", sourceLocation: sourceLocation)
        }
    }

    private func t<T: CommonDeserializable & Equatable>(
        in input: String, out: T, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        do {
            #expect(try read(T.self, input) == out, sourceLocation: sourceLocation)
        } catch {
            Issue.record("unexpected error: \(error)", sourceLocation: sourceLocation)
        }
    }

    private func error<T: CommonDeserializable>(
        in input: String, type: T.Type, _ expected: DeserializeTests.ExpectedError, path: String? = nil,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        do throws(DeserializationError) {
            let actual = try read(T.self, input)
            Issue.record("expected \(expected), got \(actual)", sourceLocation: sourceLocation)
        } catch {
            #expect(expected.matches(error.kind), "got \(error)", sourceLocation: sourceLocation)
            if let path {
                #expect(error.structurePath?.description == path, sourceLocation: sourceLocation)
            }
        }
    }

    private func roundTrip<T: CommonSerializable & CommonDeserializable & Equatable>(
        _ value: T, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        do {
            #expect(try read(T.self, try write(value)) == value, sourceLocation: sourceLocation)
        } catch {
            Issue.record("unexpected error: \(error)", sourceLocation: sourceLocation)
        }
    }

    private func data(_ count: Int) -> [UInt8] {
        (0 ..< count).map { UInt8(truncatingIfNeeded: $0) }
    }

    // the Codable EncodeTests.testEncode and DecodeTests.testDecode.
    @Test func swiftMsgPackExamples() {
        t(in: Opacity(a: 0x3D), out: "d4013d")
        t(in: Position(x: 0x12, y: 0x34), out: "d5021234")
        t(in: SS2(a: "Hello"), out: "c7050348656c6c6f")
        t(
            in: Ext16(a: [0x01, 0x23, 0x45, 0x67, 0x89, 0xAB, 0xCD, 0xEF, 0x01, 0x23, 0x45, 0x67, 0x89, 0xAB, 0xCD, 0xEF]),
            out: "d8050123456789abcdef0123456789abcdef")
        t(in: "c900000001013d", out: Opacity(a: 0x3D))
        t(in: "d4013d", out: Opacity(a: 0x3D))
    }

    @Test func formats() {
        t(in: MsgPackExtension(type: 7, data: data(1)), out: "d40700")
        t(in: MsgPackExtension(type: 7, data: data(2)), out: "d5070001")
        t(in: MsgPackExtension(type: 7, data: data(4)), out: "d60700010203")
        t(in: MsgPackExtension(type: 7, data: data(8)), out: "d707" + data(8).hexDescription)
        t(in: MsgPackExtension(type: 7, data: data(16)), out: "d807" + data(16).hexDescription)
        t(in: MsgPackExtension(type: -1, data: []), out: "c700ff")
        t(in: MsgPackExtension(type: 7, data: data(3)), out: "c70307000102")
        t(in: MsgPackExtension(type: 7, data: data(17)), out: "c71107" + data(17).hexDescription)
        t(in: MsgPackExtension(type: 7, data: data(255)), out: "c7ff07" + data(255).hexDescription)
        t(in: MsgPackExtension(type: 7, data: data(256)), out: "c8010007" + data(256).hexDescription)
        t(in: MsgPackExtension(type: 7, data: data(65536)), out: "c90001000007" + data(65536).hexDescription)
        for count in [0, 1, 2, 3, 4, 8, 16, 17, 255, 256, 65535, 65536] {
            roundTrip(MsgPackExtension(type: -128, data: data(count)))
        }
        // ext 8/16/32 may hold any length, including those of fixext.
        t(in: "c70107ff", out: MsgPackExtension(type: 7, data: [0xFF]))
        t(in: "c8000107ff", out: MsgPackExtension(type: 7, data: [0xFF]))
        t(in: "c90000000107ff", out: MsgPackExtension(type: 7, data: [0xFF]))
    }

    @Test func errors() {
        // The type number of a different extension.
        error(in: "d4023d", type: Opacity.self, .dataCorrupted)
        // Opacity's own check of the length.
        error(in: "d5013d3d", type: Opacity.self, .dataCorrupted)
        // Not an extension.
        error(in: "01", type: Opacity.self, .typeMismatch)
        error(in: "c4013d", type: MsgPackExtension.self, .typeMismatch)
        error(in: "c1", type: MsgPackExtension.self, .dataCorrupted)
        // Ends early.
        error(in: "d401", type: MsgPackExtension.self, .valueNotFound)
        error(in: "d6010102", type: MsgPackExtension.self, .valueNotFound)
        error(in: "c703010102", type: MsgPackExtension.self, .valueNotFound)
        error(in: "c800", type: MsgPackExtension.self, .valueNotFound)
        // Where.
        error(
            in: "85a46e616d65a161a76f706163697479d4023d", type: Layer.self, .dataCorrupted, path: "opacity")
        error(
            in: "85a46e616d65a161a76f706163697479d4013da7686973746f727992d4013dd4013e"
                + "a46d61736bc0a56e616d656481a178d401",
            type: Layer.self, .valueNotFound, path: "named.x")
    }

    // Extensions inside a @CommonSerializable type, written and read without a MessagePack-specific protocol.
    @Test func insideCommonTypes() {
        let layer = Layer(
            name: "a", opacity: Opacity(a: 0x3D), history: [Opacity(a: 1), Opacity(a: 2)], mask: Opacity(a: 3),
            named: ["x": Opacity(a: 4)])
        t(
            in: layer,
            out: "85a46e616d65a161a76f706163697479d4013da7686973746f727992d40101d40102"
                + "a46d61736bd40103a56e616d656481a178d40104")
        roundTrip(layer)
        roundTrip(Layer(name: "b", opacity: Opacity(a: 0), history: [], mask: nil, named: [:]))
        roundTrip([Opacity(a: 1), Opacity(a: 2)])
        roundTrip(Opacity?.some(Opacity(a: 1)))
        t(in: Shades(shade: Shade(level: 1), shades: [Shade(level: 2)]), out: "82a57368616465d40101a6736861646573" + "91d40102")
        roundTrip(Shades(shade: Shade(level: 1), shades: [Shade(level: 2)]))
        // MsgPackExtension itself as a field and as array elements: the generated code and Array call its
        // serialize(to:) directly rather than the serializer's serialize(_:).
        let ext = MsgPackExtension(type: 1, data: [2])
        t(in: EnvelopeOf(kind: "e", payload: ext), out: "82a46b696e64a165a77061796c6f6164d40102")
        roundTrip(EnvelopeOf(kind: "e", payload: ext))
        t(in: [ext, ext], out: "92d40102d40102")
        roundTrip([ext, ext])
        roundTrip(["k": ext])
        // A field that isn't read is skipped, extension and all.
        t(in: "82a16bd40102a36b657901", out: KeyOnly(key: 1))
    }

    // The same types in JSON: MsgPackExtension is the array [type, data], with the data as an array of numbers.
    @Test func otherFormats() throws {
        let layer = Layer(
            name: "a", opacity: Opacity(a: 0x3D), history: [Opacity(a: 1)], mask: nil, named: ["x": Opacity(a: 4)])
        let json = try JSONSerializer().serialize(layer) { span in
            String(decoding: span.withUnsafeBytes { Array($0) }, as: UTF8.self)
        }
        #expect(json == #"{"name":"a","opacity":[1,[61]],"history":[[1,[1]]],"mask":null,"named":{"x":[1,[4]]}}"#)
        #expect(try JSONDeserializer().deserialize(Layer.self, from: Array(json.utf8).span.bytes) == layer)

        let shades = Shades(shade: Shade(level: 1), shades: [Shade(level: 2)])
        let shadesJSON = try JSONSerializer().serialize(shades) { span in
            String(decoding: span.withUnsafeBytes { Array($0) }, as: UTF8.self)
        }
        #expect(shadesJSON == #"{"shade":1,"shades":[2]}"#)
        #expect(try JSONDeserializer().deserialize(Shades.self, from: Array(shadesJSON.utf8).span.bytes) == shades)
    }

    @Test func values() {
        t(in: "d40102", out: MsgPackValue.extension(MsgPackExtension(type: 1, data: [2])))
        t(in: "c700ff", out: MsgPackValue.extension(MsgPackExtension(type: -1, data: [])))
        t(
            in: "9201d40102",
            out: MsgPackValue.array([.int(1), .extension(MsgPackExtension(type: 1, data: [2]))]))
        t(
            in: "81d40102d5030405",
            out: MsgPackValue.map([
                .extension(MsgPackExtension(type: 1, data: [2])): .extension(MsgPackExtension(type: 3, data: [4, 5]))
            ]))
        t(in: MsgPackValue.extension(MsgPackExtension(type: 1, data: [2])), out: "d40102")
        t(
            in: MsgPackValue.map([
                .extension(MsgPackExtension(type: 1, data: [2])): .extension(MsgPackExtension(type: 3, data: [4, 5]))
            ]),
            out: "81d40102d5030405")
        roundTrip(MsgPackValue.array([.extension(MsgPackExtension(type: 9, data: data(300))), .nil]))
        #expect(
            Set<MsgPackValue>([.extension(MsgPackExtension(type: 1, data: [2])), .binary([2])]).count == 2)
    }
}
#endif
