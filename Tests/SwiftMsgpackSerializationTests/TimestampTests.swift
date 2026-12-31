#if MSGPACK_SERIALIZATION
import SwiftMsgpack
import Serialization
import SerializationJSON
import Testing

struct TimestampTests {
    private func write<T: CommonSerializable>(_ value: T) throws(SerializationError) -> String {
        try MsgPackSerializer().serialize(value) { span in span.withUnsafeBytes { Array($0) } }.hexDescription
    }

    private func read<T: CommonDeserializable>(_: T.Type, _ input: String) throws(DeserializationError) -> T {
        try MsgPackDeserializer().deserialize(T.self, from: [UInt8](hex: input).span.bytes)
    }

    /// Writes the value, and reads it back from the output.
    private func t(seconds: Int64, nanoseconds: Int32, out: String, sourceLocation: SourceLocation = #_sourceLocation) {
        let value = MsgPackTimestamp(seconds: seconds, nanoseconds: nanoseconds)
        do {
            #expect(try write(value) == out, sourceLocation: sourceLocation)
            #expect(try read(MsgPackTimestamp.self, out) == value, sourceLocation: sourceLocation)
        } catch {
            Issue.record("unexpected error: \(error)", sourceLocation: sourceLocation)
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

    private func error(
        in input: String, _ expected: DeserializeTests.ExpectedError,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        do throws(DeserializationError) {
            let actual = try read(MsgPackTimestamp.self, input)
            Issue.record("expected \(expected), got \(actual)", sourceLocation: sourceLocation)
        } catch {
            #expect(expected.matches(error.kind), "got \(error)", sourceLocation: sourceLocation)
        }
    }

    // the Codable EncodeTests.testEncode.
    @Test func swiftMsgPackExamples() {
        t(seconds: 1_655_888_192, nanoseconds: 0, out: "d6ff62b2d940")
        t(seconds: 4_294_967_295, nanoseconds: 0, out: "d6ffffffffff")
        t(seconds: 0, nanoseconds: 0, out: "d6ff00000000")
        t(seconds: 1_655_888_192, nanoseconds: 999_999_999, out: "d7ffee6b27fc62b2d940")
        t(seconds: 17_179_869_183, nanoseconds: 999_999_999, out: "d7ffee6b27ffffffffff")
        t(seconds: 0, nanoseconds: 1, out: "d7ff0000000400000000")
        t(seconds: 9_223_372_036_854_775_807, nanoseconds: 999_999_999, out: "c70cff3b9ac9ff7fffffffffffffff")
        t(seconds: -9_223_372_036_854_775_808, nanoseconds: 0, out: "c70cff000000008000000000000000")
    }

    @Test func formats() {
        // 2^32 seconds don't fit in 32 bits; `MsgPackEncoder` traps here.
        t(seconds: 4_294_967_296, nanoseconds: 0, out: "d7ff0000000100000000")
        t(seconds: 17_179_869_183, nanoseconds: 0, out: "d7ff00000003ffffffff")
        // 2^34 seconds and negative seconds need 96 bits.
        t(seconds: 17_179_869_184, nanoseconds: 0, out: "c70cff000000000000000400000000")
        t(seconds: -1, nanoseconds: 0, out: "c70cff00000000ffffffffffffffff")
        t(seconds: -1, nanoseconds: 500_000_000, out: "c70cff1dcd6500ffffffffffffffff")
    }

    @Test func errors() {
        // Nanoseconds over 999,999,999 in the 64-bit format (30 bits) and the 96-bit format.
        error(in: "d7ffee6b2800" + "00000000", .dataCorrupted)
        error(in: "c70cff3b9aca00" + "0000000000000000", .dataCorrupted)
        // Lengths that aren't 4, 8 or 12.
        error(in: "d4ff00", .dataCorrupted)
        error(in: "d5ff0000", .dataCorrupted)
        error(in: "d8ff" + String(repeating: "00", count: 16), .dataCorrupted)
        // Another extension type.
        error(in: "d60100000000", .dataCorrupted)
        // Ends early.
        error(in: "d6ff0000", .valueNotFound)

        // Nanoseconds out of 0...999_999_999, which `nanoseconds: Int32` can hold.
        for nanoseconds: Int32 in [1_000_000_000, -1] {
            do throws(SerializationError) {
                let bytes = try write(MsgPackTimestamp(seconds: 0, nanoseconds: nanoseconds))
                Issue.record("expected invalidValue, got \(bytes)")
            } catch {
                guard case .invalidValue = error.kind else {
                    Issue.record("expected invalidValue, got \(error)")
                    continue
                }
            }
        }
    }

    // the Codable All, and its MsgPackRawValueTests.testDecodePayloadInEnvelopeForExt.
    @Test func insideCommonTypes() throws {
        let timestamps = Timestamps(
            time32: MsgPackTimestamp(seconds: 1_655_888_192, nanoseconds: 0),
            time32_min: MsgPackTimestamp(seconds: 0, nanoseconds: 0),
            time64: MsgPackTimestamp(seconds: 1_655_888_192, nanoseconds: 999_999_999),
            time64_min: MsgPackTimestamp(seconds: 0, nanoseconds: 1),
            time96: MsgPackTimestamp(seconds: 9_223_372_036_854_775_807, nanoseconds: 999_999_999),
            time96_min: MsgPackTimestamp(seconds: -9_223_372_036_854_775_808, nanoseconds: 0))
        roundTrip(timestamps)
        let array = [MsgPackTimestamp(seconds: 1, nanoseconds: 0), MsgPackTimestamp(seconds: 1, nanoseconds: 1)]
        #expect(try write(array) == "92d6ff00000001d7ff0000000400000001")
        roundTrip(array)

        let timestamp = MsgPackTimestamp(seconds: 1, nanoseconds: 0)
        let envelope = try read(Envelope.self, try write(EnvelopeOf(kind: "t", payload: timestamp)))
        #expect(envelope.payload.bytes.hexDescription == "d6ff00000001")
        #expect(try MsgPackDeserializer().deserialize(MsgPackTimestamp.self, from: envelope.payload.bytes.span.bytes) == timestamp)
    }

    // In JSON, the array [-1, data].
    @Test func otherFormats() throws {
        let timestamp = MsgPackTimestamp(seconds: 1, nanoseconds: 0)
        let json = try JSONSerializer().serialize(timestamp) { span in
            String(decoding: span.withUnsafeBytes { Array($0) }, as: UTF8.self)
        }
        #expect(json == "[-1,[0,0,0,1]]")
        #expect(try JSONDeserializer().deserialize(MsgPackTimestamp.self, from: Array(json.utf8).span.bytes) == timestamp)
    }

    @Test func dates() {
        let date = Date(timeIntervalSince1970: 1_655_888_192.5)
        #expect(MsgPackTimestamp(date) == MsgPackTimestamp(seconds: 1_655_888_192, nanoseconds: 500_000_000))
        #expect(MsgPackTimestamp(date).date == date)
        // Before 1970, the nanoseconds still count forward.
        let before = Date(timeIntervalSince1970: -1.25)
        #expect(MsgPackTimestamp(before) == MsgPackTimestamp(seconds: -2, nanoseconds: 750_000_000))
        #expect(MsgPackTimestamp(before).date == before)
        // Nanoseconds that round up to a whole second.
        let almost = Date(timeIntervalSinceReferenceDate: 0.999_999_999_9)
        #expect(MsgPackTimestamp(almost) == MsgPackTimestamp(seconds: 978_307_201, nanoseconds: 0))
        #expect(MsgPackTimestamp(seconds: 0, nanoseconds: 0).date == Date(timeIntervalSince1970: 0))
    }
}
#endif
