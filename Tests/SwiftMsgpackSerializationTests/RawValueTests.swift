#if MSGPACK_SERIALIZATION
import SwiftMsgpack
import Serialization
import SerializationJSON
import Testing

// the Codable MsgPackRawValueTests, without the lazy mode, superDecoder/superEncoder and
// DecodableWithConfiguration, which this library doesn't have.
struct RawValueTests {
    private func write<T: CommonSerializable>(_ value: T) throws(SerializationError) -> [UInt8] {
        try MsgPackSerializer().serialize(value) { span in span.withUnsafeBytes { Array($0) } }
    }

    private func read<T: CommonDeserializable>(
        _: T.Type, _ bytes: [UInt8], maximumDepth: Int = 256
    ) throws(DeserializationError) -> T {
        try MsgPackDeserializer(maximumDepth: maximumDepth).deserialize(T.self, from: bytes.span.bytes)
    }

    private func invalid<T: CommonSerializable>(_ value: T, sourceLocation: SourceLocation = #_sourceLocation) {
        do throws(SerializationError) {
            let bytes = try write(value)
            Issue.record("expected invalidValue, got \(bytes.hexDescription)", sourceLocation: sourceLocation)
        } catch {
            guard case .invalidValue = error.kind else {
                Issue.record("expected invalidValue, got \(error)", sourceLocation: sourceLocation)
                return
            }
        }
    }

    private func error<T: CommonDeserializable>(
        in input: String, type: T.Type, _ expected: DeserializeTests.ExpectedError, path: String? = nil,
        maximumDepth: Int = 256, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        do throws(DeserializationError) {
            let actual = try read(T.self, [UInt8](hex: input), maximumDepth: maximumDepth)
            Issue.record("expected \(expected), got \(actual)", sourceLocation: sourceLocation)
        } catch {
            #expect(expected.matches(error.kind), "got \(error)", sourceLocation: sourceLocation)
            if let path {
                #expect(error.structurePath?.description == path, sourceLocation: sourceLocation)
            }
        }
    }

    // MARK: - Decoding

    @Test func decodeTopLevel() throws {
        #expect(try read(MsgPackRawValue.self, [UInt8](hex: "c3")).bytes == [0xC3])
        #expect(try read(MsgPackRawValue.self, [UInt8](hex: "82a15812a15934")).bytes == [UInt8](hex: "82a15812a15934"))
    }

    @Test func decodePayloadInEnvelope() throws {
        let envelope = try read(Envelope.self, [UInt8](hex: "82a46b696e64a3666f6fa77061796c6f61642a"))
        #expect(envelope.kind == "foo")
        #expect(envelope.payload.bytes == [0x2A])

        let string = try read(Envelope.self, try write(EnvelopeOf(kind: "s", payload: "hello")))
        #expect(string.payload.bytes == (try write("hello")))

        let array = try read(Envelope.self, try write(EnvelopeOf(kind: "a", payload: [1, 2, 3])))
        #expect(array.payload.bytes == (try write([1, 2, 3])))

        let map: [String: Int] = ["x": 1, "y": 2]
        let mapEnvelope = try read(Envelope.self, try write(EnvelopeOf(kind: "m", payload: map)))
        #expect(mapEnvelope.payload.bytes == (try write(map)))
        #expect(try read([String: Int].self, mapEnvelope.payload.bytes) == map)

        let ext = MsgPackExtension(type: -1, data: [0, 0, 0, 1])
        let extEnvelope = try read(Envelope.self, try write(EnvelopeOf(kind: "t", payload: ext)))
        #expect(extEnvelope.payload.bytes == [UInt8](hex: "d6ff00000001"))
        #expect(try read(MsgPackExtension.self, extEnvelope.payload.bytes) == ext)
    }

    @Test func decodeArrayAndMapOfRawValues() throws {
        #expect(
            try read([MsgPackRawValue].self, [UInt8](hex: "93c3c0a3666f6f")).map(\.bytes)
                == [[0xC3], [0xC0], [0xA3, 0x66, 0x6F, 0x6F]])
        #expect(try read([String: MsgPackRawValue].self, [UInt8](hex: "81a16bc3"))["k"]?.bytes == [0xC3])
    }

    @Test func decodeAdjacentValuesKeepsExactRanges() throws {
        let values = try read(
            [MsgPackRawValue].self, [UInt8](hex: "952ad903666f6fc40300ff7f92c381a16bc081a17893010203"))
        #expect(
            values.map(\.bytes) == [
                [UInt8](hex: "2a"), [UInt8](hex: "d903666f6f"), [UInt8](hex: "c40300ff7f"),
                [UInt8](hex: "92c381a16bc0"), [UInt8](hex: "81a17893010203"),
            ])
    }

    @Test func decodeErrors() {
        // Ends early.
        error(in: "82a46b696e64a3666f6fa77061796c6f616492c3", type: Envelope.self, .valueNotFound, path: "payload")
        error(in: "d903666f", type: MsgPackRawValue.self, .valueNotFound)
        error(in: "c1", type: MsgPackRawValue.self, .dataCorrupted)
        // The depth limit counts the arrays inside a raw value.
        error(in: "919190", type: MsgPackRawValue.self, .dataCorrupted, maximumDepth: 2)
        #expect((try? read(MsgPackRawValue.self, [UInt8](hex: "9190"), maximumDepth: 2))?.bytes == [0x91, 0x90])
    }

    // MARK: - Encoding

    @Test func encode() throws {
        #expect(try write(MsgPackRawValue([0xC3])) == [0xC3])
        #expect(try write([MsgPackRawValue([0xC3]), MsgPackRawValue([0xC2])]) == [0x92, 0xC3, 0xC2])
        let envelope = Envelope(kind: "foo", payload: MsgPackRawValue([0x2A]))
        #expect(try write(envelope) == [UInt8](hex: "82a46b696e64a3666f6fa77061796c6f61642a"))
        #expect(try read(Envelope.self, try write(envelope)) == envelope)
    }

    @Test func encodeInvalidData() {
        invalid(MsgPackRawValue([]))
        invalid(Envelope(kind: "foo", payload: MsgPackRawValue([])))
        // Not exactly one well-formed value: `MsgPackSerializer` checks, `MsgPackEncoder` doesn't.
        invalid(MsgPackRawValue([0xC1]))
        invalid(MsgPackRawValue([0x92, 0xC3]))
        invalid(MsgPackRawValue([0xC3, 0xC3]))
    }

    // MARK: - Other formats

    @Test func otherFormatsFail() {
        do {
            _ = try JSONSerializer().serialize(Envelope(kind: "foo", payload: MsgPackRawValue([0x2A]))) { $0.byteCount }
            Issue.record("expected invalidValue")
        } catch {
            guard case .invalidValue = error.kind else {
                Issue.record("expected invalidValue, got \(error)")
                return
            }
        }
        do {
            _ = try JSONDeserializer().deserialize(MsgPackRawValue.self, from: Array("42".utf8).span.bytes)
            Issue.record("expected dataCorrupted")
        } catch {
            #expect(DeserializeTests.ExpectedError.dataCorrupted.matches(error.kind), "got \(error)")
        }
    }

    // MARK: - Round trip

    @Test func roundTripInjectedPayload() throws {
        let original = SamplePayload(n: 7, label: "lucky")
        let envelope = Envelope(kind: "sample", payload: MsgPackRawValue(try write(original)))
        let back = try read(Envelope.self, try write(envelope))
        #expect(back.kind == "sample")
        #expect(try read(SamplePayload.self, back.payload.bytes) == original)
    }
}
#endif
