#if MSGPACK_SERIALIZATION
import SwiftMsgpack
import Serialization
import Testing

struct DeserializeTests {
    private let deserializer = MsgPackDeserializer()

    enum ExpectedError {
        case typeMismatch
        case unsupportedType
        case dataCorrupted
        case valueNotFound
        case unknownKey

        func matches(_ kind: DeserializationError.Kind) -> Bool {
            switch (self, kind) {
            case (.typeMismatch, .typeMismatch), (.unsupportedType, .unsupportedType),
                (.dataCorrupted, .dataCorrupted), (.valueNotFound, .valueNotFound), (.unknownKey, .unknownKey):
                true
            default:
                false
            }
        }
    }

    private func t<X: CommonDeserializable & Equatable>(
        in input: String, type typ: X.Type, out: X, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let bytes = [UInt8](hex: input)
        do {
            let actual = try deserializer.deserialize(typ, from: bytes.span.bytes)
            #expect(actual == out, sourceLocation: sourceLocation)
        } catch {
            Issue.record("unexpected error: \(error)", sourceLocation: sourceLocation)
        }
    }

    private func t<X: CommonDeserializable>(
        in input: String, type typ: X.Type, error expected: ExpectedError, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let bytes = [UInt8](hex: input)
        do {
            let actual = try deserializer.deserialize(typ, from: bytes.span.bytes)
            Issue.record("expected \(expected), got \(actual)", sourceLocation: sourceLocation)
        } catch {
            #expect(expected.matches(error.kind), "expected \(expected), got \(error)", sourceLocation: sourceLocation)
        }
    }

    // The fixint cases of the Codable DecodeTests.testDecode.
    @Test func deserializeFixint() {
        t(in: "01", type: UInt8.self, out: 0x01)
        t(in: "59", type: UInt16.self, out: 0x59)
        t(in: "7f", type: UInt32.self, out: 0x7F)
        t(in: "7f", type: UInt64.self, out: 0x7F)
        t(in: "7f", type: UInt.self, out: 0x7F)
        t(in: "01", type: Int8.self, out: 0x01)
        t(in: "59", type: Int16.self, out: 0x59)
        t(in: "7f", type: Int32.self, out: 0x7F)
        t(in: "7f", type: Int64.self, out: 0x7F)
        t(in: "7f", type: Int.self, out: 0x7F)
        t(in: "e0", type: Int8.self, out: -0x20)
        t(in: "e0", type: Int16.self, out: -0x20)
        t(in: "e0", type: Int32.self, out: -0x20)
        t(in: "e0", type: Int64.self, out: -0x20)
        t(in: "e0", type: Int.self, out: -0x20)
    }

    // The typeMismatch cases of the Codable DecodeTests.testDecode that read integers.
    @Test func deserializeTypeMismatch() {
        t(in: "c3", type: UInt.self, error: .typeMismatch)
        t(in: "c3", type: Int.self, error: .typeMismatch)
        t(in: "a548656c6c6f", type: Int.self, error: .typeMismatch)
        t(in: "c0", type: Int.self, error: .typeMismatch)
    }

    // The integer cases of the Codable DecodeTests.testDecode.
    @Test func deserializeIntegerFormats() {
        t(in: "cc80", type: UInt8.self, out: 0x80)
        t(in: "cd4b6b", type: UInt16.self, out: 0x4B6B)
        t(in: "ce004b6b34", type: UInt32.self, out: 0x4B6B34)
        t(in: "cf0000004b6b34abcc", type: UInt64.self, out: 0x4B_6B34_ABCC)
        t(in: "cf0000004b6b34abcc", type: UInt.self, out: 0x4B_6B34_ABCC)
        t(in: "d081", type: Int8.self, out: -0x7F)
        t(in: "d1b495", type: Int16.self, out: -0x4B6B)
        t(in: "d2ffb494cc", type: Int32.self, out: -0x4B6B34)
        t(in: "d3ffffffb494cb5434", type: Int64.self, out: -0x4B_6B34_ABCC)
        t(in: "d3ffffffb494cb5434", type: Int.self, out: -0x4B_6B34_ABCC)
        t(in: "cc80", type: Int32.self, out: Int32(Int8.max) + 1)
        t(in: "ce80000000", type: Int64.self, out: Int64(Int32.max) + 1)
    }

    // Any integer format can be read as any integer type that holds the value.
    @Test func deserializeIntegerFormatsAsOtherTypes() {
        t(in: "d10080", type: UInt8.self, out: 128)
        t(in: "d3000000000000007f", type: Int8.self, out: 127)
        t(in: "cfffffffffffffffff", type: UInt64.self, out: .max)
        t(in: "d38000000000000000", type: Int64.self, out: .min)
        t(in: "cd0001", type: Int8.self, out: 1)
        t(in: "d0ff", type: Int64.self, out: -1)
    }

    @Test func deserializeIntegerOutOfRange() {
        t(in: "cc80", type: Int8.self, error: .dataCorrupted)
        t(in: "d0ff", type: UInt8.self, error: .dataCorrupted)
        t(in: "cd0100", type: UInt8.self, error: .dataCorrupted)
        t(in: "cfffffffffffffffff", type: Int64.self, error: .dataCorrupted)
        t(in: "d38000000000000000", type: Int32.self, error: .dataCorrupted)
    }

    @Test func deserializeTruncatedInteger() {
        t(in: "cc", type: UInt8.self, error: .valueNotFound)
        t(in: "cd00", type: UInt16.self, error: .valueNotFound)
        t(in: "d3ffffffff", type: Int64.self, error: .valueNotFound)
    }

    // the Codable DecodeTests.testInt128AndUInt128Decoding.
    @Test func deserializeInt128AndUInt128() {
        t(in: "cf0000004b6b34abcc", type: UInt128.self, out: 0x4B_6B34_ABCC)
        t(in: "82a15800a159cfffffffffffffffff", type: Pair<UInt128>.self, out: Pair(X: UInt128(UInt64.min), Y: UInt128(UInt64.max)))
        t(in: "d3ffffffb494cb5434", type: Int128.self, out: -0x4B_6B34_ABCC)
        t(
            in: "82a158d38000000000000000a159d37fffffffffffffff", type: Pair<Int128>.self,
            out: Pair(X: Int128(Int64.min), Y: Int128(Int64.max)))
        t(in: "d0ff", type: UInt128.self, error: .dataCorrupted)
    }

    @Test func deserializeStructSkipsUnknownIntegerFields() {
        // {"X": 0x12, "Z": uint 16, "W": int 64, "Y": 0x34}
        t(in: "84a15812a15acd1234a157d3ffffffffffffffffa15934", type: Pair<UInt8>.self, out: Pair(X: 0x12, Y: 0x34))
    }

    @Test func deserializeInvalidData() {
        t(in: "e0", type: UInt8.self, error: .dataCorrupted)
        t(in: "", type: Int.self, error: .valueNotFound)
        t(in: "0101", type: Int.self, error: .dataCorrupted)
        t(in: "c1", type: Int.self, error: .dataCorrupted)
    }

    // The fixstr cases of the Codable DecodeTests.
    @Test func deserializeFixstr() {
        t(in: "a548656c6c6f", type: String.self, out: "Hello")
        t(in: "a0", type: String.self, out: "")
        t(in: "a4f09f8e89", type: String.self, out: "🎉")
        t(in: "ab48656c6c6fe4b896e7958c", type: String.self, out: "Hello世界")
        t(in: "a365cc81", type: String.self, out: "e\u{0301}")
        // ASCII is checked 8 bytes at a time: non-ASCII in the first 8 bytes, in the last of them, and after them.
        t(in: "abe4b896e7958c48656c6c6f", type: String.self, out: "世界Hello")
        t(in: "a941424344454647c3a9", type: String.self, out: "ABCDEFGé")
        t(in: "ad48656c6c6f2c20e4b896e7958c", type: String.self, out: "Hello, 世界")
        t(in: "a8414243444546474a", type: String.self, out: "ABCDEFGJ")
    }

    @Test func deserializeInvalidString() {
        // Invalid UTF-8.
        t(in: "a2c328", type: String.self, error: .dataCorrupted)
        // Invalid UTF-8 after 8 ASCII bytes, and a lone byte of 0x80 or more at the end.
        t(in: "aa4142434445464748c328", type: String.self, error: .dataCorrupted)
        t(in: "a9414243444546474880", type: String.self, error: .dataCorrupted)
        // Fewer bytes than the length says.
        t(in: "a54865", type: String.self, error: .valueNotFound)
        t(in: "01", type: String.self, error: .typeMismatch)
    }

    // `MsgPackDecoder` reads str 8/16/32 (DecodeTests: "d982...", "da0068...", "db00000003616263"), which isn't supported yet.
    // The str 8/16/32 cases of the Codable DecodeTests.testDecode.
    @Test func deserializeStringFormats() {
        let alphabet5 = String(repeating: "abcdefghijklmnopqrstuvwxyz", count: 5)
        let alphabet5Hex = String(repeating: "6162636465666768696a6b6c6d6e6f707172737475767778797a", count: 5)
        t(in: "d982" + alphabet5Hex, type: String.self, out: alphabet5)
        t(in: "da0068" + alphabet4Hex, type: String.self, out: alphabet4)
        t(in: "da000548656c6c6f", type: String.self, out: "Hello")
        t(in: "db0000000548656c6c6f", type: String.self, out: "Hello")
        t(in: "db00000003616263", type: String.self, out: "abc")
        t(in: "d900", type: String.self, out: "")
        t(in: "d903616263", type: String?.self, out: "abc")
    }

    @Test func deserializeUnicode() {
        t(in: "b2f09f91a8e2808df09f91a9e2808df09f91a7", type: String.self, out: "👨\u{200D}👩\u{200D}👧")
        t(in: "d904f09f8e89", type: String.self, out: "🎉")
    }

    @Test func deserializeInvalidStringFormats() {
        // Invalid UTF-8 in str 8/16.
        t(in: "d902c328", type: String.self, error: .dataCorrupted)
        t(in: "da0001ff", type: String.self, error: .dataCorrupted)
        // Truncated.
        t(in: "d905616263", type: String.self, error: .valueNotFound)
        t(in: "d9", type: String.self, error: .valueNotFound)
        t(in: "da00", type: String.self, error: .valueNotFound)
        t(in: "dbffffffff", type: String.self, error: .valueNotFound)
        t(in: "d903616263", type: Int.self, error: .typeMismatch)
    }

    // Map keys can be in any string format.
    @Test func deserializeLongKeys() {
        let key = String(repeating: "k", count: 32)
        t(in: "81d920" + String(repeating: "6b", count: 32) + "01", type: [String: UInt8].self, out: [key: 1])
        t(in: "82d9015812da00015934", type: Pair<UInt8>.self, out: Pair(X: 0x12, Y: 0x34))
        // {"X": 0x12, "Z": str 8, "W": str 16, "V": str 32, "Y": 0x34}
        t(
            in: "85a15812a15ad903616263a157da0003616263a156db00000003616263a15934", type: Pair<UInt8>.self,
            out: Pair(X: 0x12, Y: 0x34))
    }

    @Test func roundTripStrings() throws {
        for count in [0, 31, 32, 255, 256, 65535, 65536] {
            let value = String(repeating: "あ", count: count / 3 + 1)
            for options: MsgPackSerializer.OutputOption in [[.str8FormatSupport], []] {
                let bytes = try MsgPackSerializer(options: options).serialize(value) { span in
                    span.withUnsafeBytes { Array($0) }
                }
                #expect(try deserializer.deserialize(String.self, from: bytes.span.bytes) == value)
            }
        }
    }

    // The fixmap cases of the Codable DecodeTests.
    @Test func deserializeStruct() {
        t(in: "82a15812a15934", type: Pair<UInt8>.self, out: Pair(X: 0x12, Y: 0x34))
        t(in: "82a158a3616263a159a3646566", type: PairStr.self, out: PairStr(X: "abc", Y: "def"))
        t(in: "80", type: Empty.self, out: Empty())
        t(in: "82a46e616d65a16ea47061697282a15801a15902", type: Nested.self, out: Nested(name: "n", pair: Pair(X: 1, Y: 2)))
    }

    @Test func deserializeStructInAnotherOrder() {
        t(in: "82a15934a15812", type: Pair<UInt8>.self, out: Pair(X: 0x12, Y: 0x34))
    }

    @Test func deserializeStructSkipsUnknownFields() {
        // {"X": 0x12, "Z": "abc", "W": {"V": {}}, "Y": 0x34}
        t(in: "84a15812a15aa3616263a15781a15680a15934", type: Pair<UInt8>.self, out: Pair(X: 0x12, Y: 0x34))
        // {"a": 1}: every field is unknown to Empty.
        t(in: "81a16101", type: Empty.self, out: Empty())
    }

    @Test func deserializeStructSkipsTruncatedUnknownFields() {
        // {"X": 0x12, "Y": 0x34, "Z": <a value cut short>}: skipping "Z" runs past the end. The values are the formats
        // that skipping handles without its stack, and some it doesn't.
        for value in ["", "a3616", "cd00", "cb000000", "d6ff0000", "d9", "d90561", "c4", "c70201", "da00", "dc0001", "81a1"] {
            t(in: "83a15812a15934a15a" + value, type: Pair<UInt8>.self, error: .valueNotFound)
        }
        // {"X": 0x12, "Y": 0x34} and then two pairs that the map says it has but doesn't, which finish() skips.
        t(in: "84a15812a15934", type: Pair<UInt8>.self, error: .valueNotFound)
        // 0xc1, which is never used, can't be skipped either.
        t(in: "83a15812a15934a15ac1", type: Pair<UInt8>.self, error: .dataCorrupted)
        t(in: "83a15812a15934a15a91c1", type: Pair<UInt8>.self, error: .dataCorrupted)
    }

    @Test func deserializeInvalidStruct() {
        // "Y" is missing.
        t(in: "81a15812", type: Pair<UInt8>.self, error: .dataCorrupted)
        // The map says two pairs, but there is one.
        t(in: "82a15812", type: Pair<UInt8>.self, error: .valueNotFound)
        // A pair whose key isn't a string is skipped, so "X" is missing.
        t(in: "820112a15934", type: Pair<UInt8>.self, error: .dataCorrupted)
        t(in: "a15812", type: Pair<UInt8>.self, error: .typeMismatch)
    }

    // The map 16/32 cases of the Codable DecodeTests.testDecode.
    @Test func deserializeMapFormats() {
        t(in: "de0002a15812a15934", type: Pair<UInt8>.self, out: Pair(X: 0x12, Y: 0x34))
        t(in: "de0002a15812a15934", type: [String: UInt8].self, out: ["X": 0x12, "Y": 0x34])
        t(in: "df00000002a15812a15934", type: Pair<UInt8>.self, out: Pair(X: 0x12, Y: 0x34))
        t(in: "df00000002a15812a15934", type: [String: UInt8].self, out: ["X": 0x12, "Y": 0x34])
        t(in: "df00000001a17801", type: [String: UInt8].self, out: ["x": 0x01])
        t(in: "de0010a16100a16200a16300a16400a16500a16600a16700a16800a16900a16a00a16b00a16c00a16d00a16e00a16f00a17000", type: Sixteen.self, out: Sixteen())
        t(in: "81ab656d7074795f617272617990", type: [String: [String]].self, out: ["empty_array": []])
        t(in: "82a16191a3616263a16292a178a179", type: [String: [String]].self, out: ["a": ["abc"], "b": ["x", "y"]])
    }

    @Test func deserializeInvalidMap() {
        t(in: "de00", type: [String: UInt8].self, error: .valueNotFound)
        t(in: "df000000", type: [String: UInt8].self, error: .valueNotFound)
        t(in: "de0002a15812", type: [String: UInt8].self, error: .valueNotFound)
        // A huge count doesn't make the deserializer reserve that much.
        t(in: "dfffffffffa15801", type: [String: UInt8].self, error: .valueNotFound)
        t(in: "de0002a15812a15934", type: [UInt8].self, error: .typeMismatch)
    }

    @Test func deserializeStructSkipsUnknownMapFields() {
        // {"X": 0x12, "Z": map 16 {"a": [1]}, "W": map 32 {}, "Y": 0x34}
        t(in: "84a15812a15ade0001a1619101a157df00000000a15934", type: Pair<UInt8>.self, out: Pair(X: 0x12, Y: 0x34))
    }

    @Test func roundTripMaps() throws {
        for count in [0, 15, 16, 65536] {
            var value: [String: UInt16] = [:]
            for index in 0 ..< count {
                value[String(index)] = UInt16(truncatingIfNeeded: index * 7)
            }
            let bytes = try MsgPackSerializer().serialize(value) { span in span.withUnsafeBytes { Array($0) } }
            #expect(try deserializer.deserialize([String: UInt16].self, from: bytes.span.bytes) == value)
        }
        var sixteen = Sixteen()
        sixteen.p = 1000
        let bytes = try MsgPackSerializer().serialize(sixteen) { span in span.withUnsafeBytes { Array($0) } }
        #expect(try deserializer.deserialize(Sixteen.self, from: bytes.span.bytes) == sixteen)
    }

    // The [String: UInt8] case of the Codable DecodeTests.
    @Test func deserializeDictionary() {
        t(in: "82a15812a15934", type: [String: UInt8].self, out: ["X": 0x12, "Y": 0x34])
        t(in: "80", type: [String: UInt8].self, out: [:])
    }

    @Test func deserializeExpectedFields() {
        t(in: "82a17801a17902", type: Ordered.self, out: Ordered(x: 1, y: 2))
        // expectField finds "y" where it expects "x", so it leaves the key for nextKey.
        t(in: "82a17902a17801", type: Ordered.self, out: Ordered(x: 1, y: 2))
        // An unknown field after the expected ones is skipped by finish.
        t(in: "83a17801a17902a17aa3616263", type: Ordered.self, out: Ordered(x: 1, y: 2))
    }

    // The nil and Bool cases of the Codable DecodeTests.testDecode.
    @Test func deserializeNilAndBool() {
        t(in: "c0", type: Int?.self, out: nil)
        t(in: "c0", type: String?.self, out: nil)
        t(in: "c0", type: [String]?.self, out: nil)
        t(in: "c2", type: Bool.self, out: false)
        t(in: "c3", type: Bool.self, out: true)
        t(in: "05", type: Int8?.self, out: 5)
        t(in: "a161", type: String?.self, out: "a")
        t(in: "c3", type: Bool?.self, out: true)
    }

    @Test func deserializeNilAndBoolTypeMismatch() {
        t(in: "7f", type: Bool.self, error: .typeMismatch)
        t(in: "c0", type: Bool.self, error: .typeMismatch)
        t(in: "c3", type: String.self, error: .typeMismatch)
        t(in: "c3", type: Int8?.self, error: .typeMismatch)
        t(in: "", type: Int?.self, error: .valueNotFound)
        t(in: "", type: Bool.self, error: .valueNotFound)
    }

    @Test func deserializeOptionalField() {
        t(in: "82a7656e61626c6564c3a56c696d6974c0", type: Options.self, out: Options(enabled: true, limit: nil))
        t(in: "82a7656e61626c6564c2a56c696d6974ff", type: Options.self, out: Options(enabled: false, limit: -1))
        // A missing optional field is nil.
        t(in: "81a7656e61626c6564c3", type: Options.self, out: Options(enabled: true, limit: nil))
        // A missing Bool field is an error.
        t(in: "81a56c696d697405", type: Options.self, error: .dataCorrupted)
        t(in: "82a158c3a159c2", type: Pair<Bool>.self, out: Pair(X: true, Y: false))
    }

    @Test func deserializeStructSkipsUnknownNilAndBoolFields() {
        // {"X": 0x12, "Z": nil, "W": true, "V": false, "Y": 0x34}
        t(in: "85a15812a15ac0a157c3a156c2a15934", type: Pair<UInt8>.self, out: Pair(X: 0x12, Y: 0x34))
    }

    // The floating-point cases of the Codable DecodeTests.testDecode.
    @Test func deserializeFloatingPoint() {
        t(in: "ca4015c28f", type: Float.self, out: 2.34)
        t(in: "ca4015c28f", type: Double.self, out: 2.3399999141693115)
        t(in: "cb4002b851eb851eb8", type: Double.self, out: 2.34)
        t(in: "cb4002b851eb851eb8", type: Float.self, out: 2.34)
        t(in: "cb7fefffffffffffff", type: Double.self, out: 1.7976931348623157e+308)
        // Like `MsgPackDecoder`, a float 64 that doesn't fit in Float becomes infinity.
        t(in: "cb7fefffffffffffff", type: Float.self, out: Float.infinity)
        t(in: "82a158ca4015c28fa159ca4048f5c3", type: Pair<Float>.self, out: Pair(X: 2.34, Y: 3.14))
        // The input ends inside the number.
        t(in: "ca4015c2", type: Float.self, error: .valueNotFound)
        t(in: "cb4002b851eb851e", type: Double.self, error: .valueNotFound)
        t(in: "cb", type: Double.self, error: .valueNotFound)
    }

    // the Codable DecodeTests.testDecodeFloatSpecials.
    @Test func deserializeFloatingPointSpecials() throws {
        t(in: "cb7ff0000000000000", type: Double.self, out: .infinity)
        t(in: "cbfff0000000000000", type: Double.self, out: -.infinity)
        t(in: "ca7f800000", type: Float.self, out: .infinity)
        t(in: "caff800000", type: Float.self, out: -.infinity)
        t(in: "ca7f800000", type: Double.self, out: .infinity)
        t(in: "cbfff0000000000000", type: Float.self, out: -.infinity)
        #expect(try deserializer.deserialize(Double.self, from: [UInt8](hex: "cb7ff8000000000000").span.bytes).isNaN)
        #expect(try deserializer.deserialize(Float.self, from: [UInt8](hex: "ca7fc00000").span.bytes).isNaN)
        #expect(try deserializer.deserialize(Float.self, from: [UInt8](hex: "cb7ff8000000000000").span.bytes).isNaN)
        #expect(try deserializer.deserialize(Double.self, from: [UInt8](hex: "ca7fc00000").span.bytes).isNaN)
    }

    // the Codable EncodeTests.testEncodeFloatSpecials.
    @Test func roundTripFloatingPointSpecials() throws {
        for value: Double in [.infinity, -.infinity, .nan] {
            let bytes = try MsgPackSerializer().serialize(value) { span in span.withUnsafeBytes { Array($0) } }
            let actual = try deserializer.deserialize(Double.self, from: bytes.span.bytes)
            #expect(actual == value || (actual.isNaN && value.isNaN))
        }
        for value: Float in [.infinity, -.infinity, .nan] {
            let bytes = try MsgPackSerializer().serialize(value) { span in span.withUnsafeBytes { Array($0) } }
            let actual = try deserializer.deserialize(Float.self, from: bytes.span.bytes)
            #expect(actual == value || (actual.isNaN && value.isNaN))
        }
    }

    @Test func deserializeFloatingPointTypeMismatch() {
        // Like `MsgPackDecoder`, integers aren't read as floating-point numbers.
        t(in: "01", type: Double.self, error: .typeMismatch)
        t(in: "01", type: Float.self, error: .typeMismatch)
        t(in: "c3", type: Double.self, error: .typeMismatch)
        t(in: "ca4048f5c3", type: Int.self, error: .typeMismatch)
        t(in: "cb4002b851eb851eb8", type: String.self, error: .typeMismatch)
        t(in: "ca4048", type: Float.self, error: .valueNotFound)
        t(in: "cb4002b851", type: Double.self, error: .valueNotFound)
    }

    @Test func deserializeStructSkipsUnknownFloatingPointFields() {
        // {"X": 0x12, "Z": float 32, "W": float 64, "Y": 0x34}
        t(in: "84a15812a15aca4048f5c3a157cb4002b851eb851eb8a15934", type: Pair<UInt8>.self, out: Pair(X: 0x12, Y: 0x34))
    }

    #if !((os(macOS) || targetEnvironment(macCatalyst)) && arch(x86_64))  // Float16 is unavailable on Intel Macs
    // Float16 uses the protocol's default: it is read as a Float and converted.
    @Test func deserializeFloat16() {
        t(in: "ca3f800000", type: Float16.self, out: 1.0)
        t(in: "cb3ff0000000000000", type: Float16.self, out: 1.0)
        // 65536 is finite but too large for Float16.
        t(in: "ca47800000", type: Float16.self, error: .dataCorrupted)
    }
    #endif

    // The Data cases of the Codable DecodeTests.testDecode, as the field of a struct.
    @Test func deserializeBinary() {
        let blob = { (hex: String) in "81a464617461" + hex }
        t(in: blob("c403123456"), type: Blob.self, out: Blob(data: [0x12, 0x34, 0x56]))
        t(in: blob("c4826162636465666768696a6b6c6d6e6f707172737475767778797a6162636465666768696a6b6c6d6e6f707172737475767778797a6162636465666768696a6b6c6d6e6f707172737475767778797a6162636465666768696a6b6c6d6e6f707172737475767778797a6162636465666768696a6b6c6d6e6f707172737475767778797a"), type: Blob.self, out: Blob(data: Array(String(repeating: "abcdefghijklmnopqrstuvwxyz", count: 5).utf8)))
        t(in: blob("c50003123456"), type: Blob.self, out: Blob(data: [0x12, 0x34, 0x56]))
        t(in: blob("c600000003123456"), type: Blob.self, out: Blob(data: [0x12, 0x34, 0x56]))
        t(in: blob("c400"), type: Blob.self, out: Blob(data: []))
    }

    // Like `MsgPackDecoder`, bytes can be read from the str formats too.
    @Test func deserializeBinaryFromStrings() {
        let blob = { (hex: String) in "81a464617461" + hex }
        t(in: blob("da0068" + alphabet4Hex), type: Blob.self, out: Blob(data: Array(alphabet4.utf8)))
        t(in: blob("da000548656c6c6f"), type: Blob.self, out: Blob(data: Array("Hello".utf8)))
        t(in: blob("db0000000548656c6c6f"), type: Blob.self, out: Blob(data: Array("Hello".utf8)))
        t(in: blob("d903616263"), type: Blob.self, out: Blob(data: Array("abc".utf8)))
        t(in: blob("a548656c6c6f"), type: Blob.self, out: Blob(data: Array("Hello".utf8)))
        // Invalid UTF-8 is fine as bytes.
        t(in: blob("a2c328"), type: Blob.self, out: Blob(data: [0xC3, 0x28]))
    }

    @Test func deserializeInvalidBinary() {
        // Like `MsgPackDecoder`, bin isn't read as a string.
        t(in: "c403616263", type: String.self, error: .typeMismatch)
        t(in: "81a46461746101", type: Blob.self, error: .typeMismatch)
        t(in: "81a464617461c0", type: Blob.self, error: .typeMismatch)
        t(in: "81a464617461c405010203", type: Blob.self, error: .valueNotFound)
        t(in: "81a464617461c5", type: Blob.self, error: .valueNotFound)
    }

    @Test func deserializeStructSkipsUnknownBinaryFields() {
        // {"X": 0x12, "Z": bin 8, "W": bin 16, "V": bin 32, "Y": 0x34}
        t(
            in: "85a15812a15ac403010203a157c50003010203a156c600000003010203a15934", type: Pair<UInt8>.self,
            out: Pair(X: 0x12, Y: 0x34))
    }

    @Test func roundTripBinary() throws {
        for count in [0, 255, 256, 65536] {
            let value = Blob(data: (0 ..< count).map { UInt8(truncatingIfNeeded: $0) })
            for options: MsgPackSerializer.OutputOption in [[.str8FormatSupport], []] {
                let bytes = try MsgPackSerializer(options: options).serialize(value) { span in
                    span.withUnsafeBytes { Array($0) }
                }
                #expect(try deserializer.deserialize(Blob.self, from: bytes.span.bytes) == value)
            }
        }
    }

    // The array cases of the Codable DecodeTests.testDecode.
    @Test func deserializeArray() {
        t(in: "93123456", type: [UInt8].self, out: [0x12, 0x34, 0x56])
        t(in: "921234", type: PairArray.self, out: PairArray(X: 0x12, Y: 0x34))
        t(in: "93a3616263a378797aa3646464", type: [String].self, out: ["abc", "xyz", "ddd"])
        t(in: "dc00021234", type: PairArray.self, out: PairArray(X: 0x12, Y: 0x34))
        t(in: "dc0003a3616263a378797aa3646464", type: [String].self, out: ["abc", "xyz", "ddd"])
        t(in: "dd00000003a3616263a378797aa3646464", type: [String].self, out: ["abc", "xyz", "ddd"])
        t(in: "dd00000003010203", type: [UInt8].self, out: [0x01, 0x02, 0x03])
        t(in: "92e0e1", type: [Int8].self, out: [-0x20, -0x1F])
        t(in: "92ca4015c28fca4048f5c3", type: [Float].self, out: [2.34, 3.14])
        t(in: "92c2c3", type: [Bool].self, out: [false, true])
        t(in: "90", type: [String].self, out: [])
        t(in: "92921234925678", type: [[UInt8]].self, out: [[0x12, 0x34], [0x56, 0x78]])
        t(
            in: "9282a15812a1593482a15812a15934", type: [Pair<UInt8>].self,
            out: [Pair(X: 0x12, Y: 0x34), Pair(X: 0x12, Y: 0x34)])
        t(in: "92c001", type: [Int8?].self, out: [nil, 1])
        t(in: "c0", type: [String]?.self, out: nil)
        t(in: "91a161", type: [String]?.self, out: ["a"])
        t(in: "81a16193a3616263a378797aa3646464", type: Strings.self, out: Strings(a: ["abc", "xyz", "ddd"]))
    }

    @Test func deserializeArrayLeftovers() {
        // finish() skips the elements that weren't read.
        t(in: "93123456", type: PairArray.self, out: PairArray(X: 0x12, Y: 0x34))
        t(in: "9312349201a161", type: PairArray.self, out: PairArray(X: 0x12, Y: 0x34))
        // An element whose deserializer wasn't used is skipped by nextElement().
        t(in: "9292010234", type: Second.self, out: Second(value: 0x34))
        t(in: "92a361626334", type: Second.self, out: Second(value: 0x34))
        t(in: "91a161", type: Second.self, error: .dataCorrupted)
    }

    @Test func deserializeInvalidArray() {
        t(in: "931234", type: [UInt8].self, error: .valueNotFound)
        t(in: "dc00", type: [UInt8].self, error: .valueNotFound)
        t(in: "a3616263", type: [UInt8].self, error: .typeMismatch)
        t(in: "921234", type: UInt8.self, error: .typeMismatch)
        t(in: "92a161a162", type: [UInt8].self, error: .typeMismatch)
        // A huge count doesn't make the deserializer reserve that much.
        t(in: "ddffffffff01", type: [UInt8].self, error: .valueNotFound)
        t(in: "921234", type: Pair<UInt8>.self, error: .typeMismatch)
    }

    @Test func deserializeStructSkipsUnknownArrayFields() {
        // {"X": 0x12, "Z": [1, [2, "a"]], "W": array 16, "V": array 32, "Y": 0x34}
        t(
            in: "85a15812a15a92019202a161a157dc00020102a156dd000000020102a15934",
            type: Pair<UInt8>.self, out: Pair(X: 0x12, Y: 0x34))
    }

    @Test func roundTripArrays() throws {
        for count in [0, 15, 16, 65536] {
            let value = (0 ..< count).map { UInt16(truncatingIfNeeded: $0 * 7) }
            let bytes = try MsgPackSerializer().serialize(value) { span in span.withUnsafeBytes { Array($0) } }
            #expect(try deserializer.deserialize([UInt16].self, from: bytes.span.bytes) == value)
        }
        let nested: [[Pair<String>]] = [[], [Pair(X: "a", Y: "b")], [Pair(X: "c", Y: "d"), Pair(X: "e", Y: "f")]]
        let bytes = try MsgPackSerializer().serialize(nested) { span in span.withUnsafeBytes { Array($0) } }
        #expect(try deserializer.deserialize([[Pair<String>]].self, from: bytes.span.bytes) == nested)
    }

    @Test func deserializeStructSkipsUnknownExtensionFields() {
        // {"X": 0x12, "Z": <ext>, "Y": 0x34}
        let withZ = { (ext: String) in "83a15812a15a" + ext + "a15934" }
        for ext in [
            "d40101", "d5010102", "d60101020304", "d7010102030405060708",
            "d801" + String(repeating: "ab", count: 16),
            "c70001", "c70301010203", "c8000301010203", "c90000000301010203",
            // Timestamps from the Codable tests.
            "d6ff62b2d940", "d7ffee6b27fc62b2d940", "c70cff3b9ac9ff7fffffffffffffff",
        ] {
            t(in: withZ(ext), type: Pair<UInt8>.self, out: Pair(X: 0x12, Y: 0x34))
        }
    }

    @Test func deserializeStructSkipsMapsWithOtherKeys() {
        // {"X": 0x12, "Z": {1: "a", true: [1], {"k": 1}: nil, <fixext 1>: 2}, "Y": 0x34}
        t(
            in: "83a15812a15a8401a161c39101" + "81a16b01c0" + "d4010102" + "a15934", type: Pair<UInt8>.self,
            out: Pair(X: 0x12, Y: 0x34))
    }

    // finish() skips the pairs not read, whatever their keys are.
    @Test func finishSkipsPairsWithOtherKeys() {
        t(in: "85a1780101a161c3910181a16b01c0d4010102", type: FirstPair.self, out: FirstPair(key: "x", value: 1))
        t(in: "81a17801", type: FirstPair.self, out: FirstPair(key: "x", value: 1))
        t(in: "82a1780101", type: FirstPair.self, error: .valueNotFound)
    }

    @Test func skipAnyValue() {
        for hex in [
            "c0", "7f", "cb4002b851eb851eb8", "a3616263", "c403010203", "93019102a0",
            "8401a161c39101" + "81a16b01c0" + "d4010102",
            "dc0002d6ff62b2d940df00000001a16bc70301010203",
        ] {
            t(in: hex, type: Skipped.self, out: Skipped())
        }
        t(in: "c1", type: Skipped.self, error: .dataCorrupted)
        t(in: "9201c1", type: Skipped.self, error: .dataCorrupted)
        t(in: "92d6ff00", type: Skipped.self, error: .valueNotFound)
        // Truncated extension types.
        t(in: "d6ff0000", type: Skipped.self, error: .valueNotFound)
        t(in: "c705ff01", type: Skipped.self, error: .valueNotFound)
        t(in: "c8ff", type: Skipped.self, error: .valueNotFound)
    }

    @Test func deserializeMapWithNonStringKeys() {
        t(in: "81a36d61708101a161", type: IntKeys.self, out: IntKeys(map: [1: "a"]))
        t(in: "81a36d617082e0a161d080a162", type: IntKeys.self, out: IntKeys(map: [-32: "a", .min: "b"]))
        t(in: "81a36d617080", type: IntKeys.self, out: IntKeys(map: [:]))
        // the Codable DecodeTests reads this map as [Small: Small].
        t(
            in: "81a36d617082"
                + "81a3746167a47461673381a3746167a474616734" + "81a3746167a47461673181a3746167a474616732",
            type: StructKeys.self,
            out: StructKeys(map: [Small(tag: "tag1"): Small(tag: "tag2"), Small(tag: "tag3"): Small(tag: "tag4")]))
        // A key that appears twice: the later value wins.
        t(in: "81a36d61708201a16101a162", type: IntKeys.self, out: IntKeys(map: [1: "b"]))
        // The standard conformance reads the keys as they are, since swift-serialization 36b4f79.
        t(in: "81a36d61708101a161", type: StandardKeys.self, out: StandardKeys(map: [1: "a"]))
        t(
            in: "81a36d61708181a3746167a47461673181a3746167a474616732", type: StandardStructKeys.self,
            out: StandardStructKeys(map: [Small(tag: "tag1"): Small(tag: "tag2")]))
        // Integer keys may also be strings of decimal digits, as `MsgPackEncoder` writes the keys of [Int: V].
        t(in: "81a36d617081a131a161", type: StandardKeys.self, out: StandardKeys(map: [1: "a"]))
        t(in: "81a36d617081a131a161", type: IntKeys.self, out: IntKeys(map: [1: "a"]))
        t(in: "81a36d617081a42d313238a161", type: IntKeys.self, out: IntKeys(map: [-128: "a"]))
        t(
            in: "81a36d617081b4" + "2d39323233333732303336383534373735383038" + "a161", type: StandardKeys.self,
            out: StandardKeys(map: [.min: "a"]))
        t(in: "81a36d617081d903313238a161", type: IntKeys.self, error: .dataCorrupted)  // Too large for Int8.
        t(in: "81a36d617081a178a161", type: IntKeys.self, error: .dataCorrupted)
        t(in: "81a36d617081a0a161", type: IntKeys.self, error: .dataCorrupted)
        // Only keys: a string value isn't read as an integer.
        t(in: "81a161a131", type: [String: Int8].self, error: .typeMismatch)
        t(in: "a131", type: Int8.self, error: .typeMismatch)
        // Keys of the wrong format.
        t(in: "81a36d617081c3a161", type: IntKeys.self, error: .typeMismatch)
        t(in: "8101a161", type: [String: String].self, error: .typeMismatch)
    }

    // Structs skip the pairs whose keys aren't strings, as `MsgPackDecoder`'s keyed containers do.
    @Test func deserializeStructSkipsNonStringKeys() {
        // Before, between and after the fields: integer, float, Bool, nil, map, array and ext keys.
        for key in ["01", "cb400921fb54442eea", "c3", "c0", "81a16b01", "920102", "d6ff62b2d940"] {
            for value in ["7f", "a3616263", "9101"] {
                let other = key + value
                t(in: "83" + other + "a15812a15934", type: Pair<UInt8>.self, out: Pair(X: 0x12, Y: 0x34))
                t(in: "83a15812" + other + "a15934", type: Pair<UInt8>.self, out: Pair(X: 0x12, Y: 0x34))
                t(in: "83a15812a15934" + other, type: Pair<UInt8>.self, out: Pair(X: 0x12, Y: 0x34))
            }
        }
        // the Codable testMsgPackKeyedDecodingContainerAllKeys: {3.14159265359: "pi", "key": 0x34}.
        t(in: "82cb400921fb54442eeaa27069a36b657934", type: KeyOnly.self, out: KeyOnly(key: 0x34))
        // Only keys that aren't strings: the fields are missing.
        t(in: "820112c301", type: Pair<UInt8>.self, error: .dataCorrupted)
        t(in: "820112c301", type: Empty.self, out: Empty())
        // A skipped pair must still be valid.
        t(in: "82c112a15812", type: Pair<UInt8>.self, error: .dataCorrupted)
        t(in: "8201", type: Pair<UInt8>.self, error: .valueNotFound)
        t(in: "82d6ff0000", type: Pair<UInt8>.self, error: .valueNotFound)
    }

    // nextKey() skips them too.
    @Test func nextKeySkipsNonStringKeys() {
        t(in: "830101a1780781a16bc005", type: FirstPair.self, out: FirstPair(key: "x", value: 7))
        t(in: "810101", type: FirstPair.self, error: .dataCorrupted)
    }

    // The standard Dictionary conformance reads its keys with nextKeyDeserializer(), the path that reads keys
    // of any type, so a key that isn't a string is a type mismatch, unlike `MsgPackDecoder`, which skips the pair.
    @Test func deserializeStringKeyedDictionaryWithNonStringKeys() {
        // the Codable testLazyDecodeWithNonStringKeyEntries: {"ok": 7, 99: 88, "alsoOk": 11}.
        t(in: "83a26f6b07635858a6616c736f4f6b0b", type: [String: Int].self, error: .typeMismatch)
    }

    @Test func deserializePairList() throws {
        let bytes = [UInt8](hex: "81a5706169727382" + "01c3" + "02c2")
        let list = try deserializer.deserialize(PairList.self, from: bytes.span.bytes)
        #expect(list.pairs.map(\.0) == [1, 2])
        #expect(list.pairs.map(\.1) == [true, false])
    }

    // Keys handed out but not read are skipped, whatever their format.
    @Test func deserializeMapSkipsUnreadKeys() {
        t(in: "830101a1610481a16bc005", type: ValueSum.self, out: ValueSum(sum: 1 + 4 + 5))
        t(in: "82d6ff62b2d9400192010203", type: ValueSum.self, out: ValueSum(sum: 4))
        t(in: "80", type: ValueSum.self, out: ValueSum(sum: 0))
    }

    @Test func roundTrip() throws {
        let value = Nested(name: "origin", pair: Pair(X: 127, Y: -32))
        let bytes = try MsgPackSerializer().serialize(value) { span in span.withUnsafeBytes { Array($0) } }
        #expect(try deserializer.deserialize(Nested.self, from: bytes.span.bytes) == value)

        for options in [Options(enabled: true, limit: nil), Options(enabled: false, limit: 100)] {
            let bytes = try MsgPackSerializer().serialize(options) { span in span.withUnsafeBytes { Array($0) } }
            #expect(try deserializer.deserialize(Options.self, from: bytes.span.bytes) == options)
        }
    }
}
#endif
