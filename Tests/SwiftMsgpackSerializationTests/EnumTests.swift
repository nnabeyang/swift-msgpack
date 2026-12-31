#if MSGPACK_SERIALIZATION
import SwiftMsgpack
import Serialization
import Testing

struct EnumTests {
    private func write<T: CommonSerializable>(_ value: T) throws(SerializationError) -> String {
        try MsgPackSerializer().serialize(value) { span in span.withUnsafeBytes { Array($0) } }.hexDescription
    }

    private func read<T: CommonDeserializable>(_: T.Type, _ input: String) throws(DeserializationError) -> T {
        try MsgPackDeserializer().deserialize(T.self, from: [UInt8](hex: input).span.bytes)
    }

    /// Writes `value` as `out`, and reads it back from `out`.
    private func t<T: CommonSerializable & CommonDeserializable & Equatable>(
        _ value: T, out: String, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        do {
            #expect(try write(value) == out, sourceLocation: sourceLocation)
            #expect(try read(T.self, out) == value, sourceLocation: sourceLocation)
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
                #expect(error.structurePath?.description == path, "\(error)", sourceLocation: sourceLocation)
            }
        }
    }

    // The expected bytes are `MsgPackEncoder`'s output for the same values (Codable's synthesized conformances).

    @Test func casesWithoutAssociatedValues() {
        t(Plain.a, out: "81a16180")  // {"a": {}}
        t(Plain.b, out: "81a16280")
        t(Plain.inProgress, out: "81ab696e5f70726f677265737380")  // {"in_progress": {}}
        t(Assoc.none, out: "81a46e6f6e6580")
    }

    @Test func casesWithAssociatedValues() {
        t(Assoc.one(1), out: "81a36f6e6581a25f3001")  // {"one": {"_0": 1}}
        t(Assoc.labeled(x: 2, name: "n"), out: "81a76c6162656c656482a17802a46e616d65a16e")
        t(Assoc.two(3, "s"), out: "81a374776f82a25f3003a25f31a173")  // {"two": {"_0": 3, "_1": "s"}}
        t(Assoc.mixed(4, name: "m"), out: "81a56d6978656482a25f3004a46e616d65a16d")
    }

    @Test func rawValues() {
        t(Raw.b, out: "a162")
        error(in: "a163", type: Raw.self, .dataCorrupted)
    }

    @Test func rawValuesWithTheMacros() {
        t(MacroRaw.a, out: "a161")
        t(MacroRaw.renamed, out: "a163")  // the raw value, not the case name
        t(MacroRawInt.low, out: "01")
        t(MacroRawInt.high, out: "d1012c")
        error(in: "a162", type: MacroRaw.self, .dataCorrupted)
        error(in: "02", type: MacroRawInt.self, .dataCorrupted)
        error(in: "81a16180", type: MacroRaw.self, .typeMismatch)  // not the keyed form
        t(MacroRawHolder(s: .renamed, i: .high), out: "82a173a163a169d1012c")
    }

    @Test func enumsInsideOtherValues() {
        t(
            Task(status: .b, shape: .one(1), raw: .a, next: nil, history: [.none, .two(5, "t")]),
            out: "85a6737461747573" + "81a16280" + "a57368617065" + "81a36f6e6581a25f3001" + "a3726177a161"
                + "a46e657874c0" + "a7686973746f7279" + "92" + "81a46e6f6e6580" + "81a374776f82a25f3005a25f31a174"
        )
        t([Assoc.one(1), .none], out: "92" + "81a36f6e6581a25f3001" + "81a46e6f6e6580")
        t(Assoc?.some(.one(1)), out: "81a36f6e6581a25f3001")
    }

    @Test func readsWhatCodableLeavesOut() throws {
        // `MsgPackEncoder` leaves out a nil field, and the order of the associated values may differ.
        #expect(
            try read(
                Task.self,
                "84a6737461747573" + "81a16280" + "a57368617065" + "81a36f6e6581a25f3001"
                    + "a3726177a161" + "a7686973746f727990")
                == Task(status: .b, shape: .one(1), raw: .a, next: nil, history: [])
        )
        #expect(try read(Assoc.self, "81a76c6162656c656482a46e616d65a16ea17802") == .labeled(x: 2, name: "n"))
    }

    @Test func unknownAssociatedValuesAreErrors() {
        // swift-serialization's macros reject a key that names no associated value, where Codable ignores it
        // (and so `MsgPackDecoder` reads this as `.one(1)`): {"one": {"_0": 1, "x": nil}}
        error(in: "81a36f6e6582a25f3001a178c0", type: Assoc.self, .unknownKey, path: "one.x")
    }

    @Test func invalidCases() {
        error(in: "81a17a80", type: Plain.self, .unknownKey, path: "z")  // {"z": {}}: no such case
        error(in: "80", type: Plain.self, .dataCorrupted)  // {}: no case
        error(in: "82a16180a16280", type: Plain.self, .dataCorrupted)  // {"a": {}, "b": {}}
        error(in: "810180", type: Plain.self, .dataCorrupted)  // {1: {}}: a key that isn't a string is skipped
        error(in: "a161", type: Plain.self, .typeMismatch)  // "a"
        error(in: "81a36f6e6580", type: Assoc.self, .dataCorrupted, path: "one")  // {"one": {}}: a missing value
        error(in: "81a36f6e6581a25f30a178", type: Assoc.self, .typeMismatch, path: "one._0")
    }

    @Test func associatedValueCountMustMatch() {
        #expect(throws: SerializationError.self) { try write(WrongCount(count: 2)) }
        #expect(throws: SerializationError.self) { try write(WrongCount(count: 0)) }
        #expect((try? write(WrongCount(count: 1))) == "81a36f6e6581a25f3001")
    }
}
#endif
