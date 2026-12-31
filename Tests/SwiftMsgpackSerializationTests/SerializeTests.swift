#if MSGPACK_SERIALIZATION
import SwiftMsgpack
import Serialization
import Testing

/// 104 bytes: the alphabet four times, as in the Codable tests.
let alphabet4 = String(repeating: "abcdefghijklmnopqrstuvwxyz", count: 4)
let alphabet4Hex = String(repeating: "6162636465666768696a6b6c6d6e6f707172737475767778797a", count: 4)

/// The pairs ("k00", 0), ("k10", 1), ... ("k41", 14) as written by `PairSequence`.
let fifteenHex = "a36b303000a36b313001a36b323002a36b333003a36b343004a36b353005a36b363006a36b373007a36b383008a36b393009a36b30310aa36b31310ba36b32310ca36b33310da36b34310e"

struct SerializeTests {
    private let serializer = MsgPackSerializer()

    private func t(
        in input: some CommonSerializable, options: MsgPackSerializer.OutputOption = [.str8FormatSupport], out: String,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        do {
            let serializer = MsgPackSerializer(options: options)
            let actual = try serializer.serialize(input) { span in span.withUnsafeBytes { Array($0) } }
            #expect(actual.hexDescription == out, sourceLocation: sourceLocation)
        } catch {
            Issue.record("unexpected error: \(error)", sourceLocation: sourceLocation)
        }
    }

    private func invalid(in input: some CommonSerializable, sourceLocation: SourceLocation = #_sourceLocation) {
        do {
            let actual = try serializer.serialize(input) { span in span.withUnsafeBytes { Array($0) } }
            Issue.record("expected invalidValue, got \(actual.hexDescription)", sourceLocation: sourceLocation)
        } catch {
            guard case .invalidValue = error.kind else {
                Issue.record("expected invalidValue, got \(error)", sourceLocation: sourceLocation)
                return
            }
        }
    }

    // The fixint cases of the Codable EncodeTests.testEncode.
    @Test func serializeFixint() {
        t(in: UInt8(0x59), out: "59")
        t(in: Int8(-0x20), out: "e0")
    }

    @Test func serializeFixintBoundaries() {
        t(in: 0, out: "00")
        t(in: 127, out: "7f")
        t(in: -1, out: "ff")
        t(in: -32, out: "e0")
        t(in: Int8(127), out: "7f")
        t(in: Int16(-32), out: "e0")
        t(in: Int32(-1), out: "ff")
        t(in: Int64(0), out: "00")
        t(in: UInt(127), out: "7f")
        t(in: UInt16(0), out: "00")
        t(in: UInt32(1), out: "01")
        t(in: UInt64(127), out: "7f")
    }

    // The integer cases of the Codable EncodeTests.testEncode.
    @Test func serializeIntegerFormats() {
        t(in: UInt8(0x80), out: "cc80")
        t(in: UInt16(0x4B6B), out: "cd4b6b")
        t(in: UInt32(0x4B6B34), out: "ce004b6b34")
        t(in: UInt64(0x4B_6B34_ABCC), out: "cf0000004b6b34abcc")
        t(in: UInt(0x4B_6B34_ABCC), out: "cf0000004b6b34abcc")
        t(in: Int8(-0x7F), out: "d081")
        t(in: Int16(-0x4B6B), out: "d1b495")
        t(in: Int32(-0x4B6B34), out: "d2ffb494cc")
        t(in: Int64(-0x4B_6B34_ABCC), out: "d3ffffffb494cb5434")
        t(in: -0x4B_6B34_ABCC, out: "d3ffffffb494cb5434")
    }

    // The smallest format that holds the value; signed types use the int formats even for positive values.
    @Test func serializeIntegerFormatBoundaries() {
        t(in: UInt8(128), out: "cc80")
        t(in: UInt8.max, out: "ccff")
        t(in: UInt16(256), out: "cd0100")
        t(in: UInt32(UInt16.max) + 1, out: "ce00010000")
        t(in: UInt64(UInt32.max) + 1, out: "cf0000000100000000")
        t(in: UInt64.max, out: "cfffffffffffffffff")
        t(in: -33, out: "d0df")
        t(in: Int8.min, out: "d080")
        t(in: 128, out: "d10080")
        t(in: Int16(Int8.min) - 1, out: "d1ff7f")
        t(in: Int32(Int16.max) + 1, out: "d200008000")
        t(in: Int64(Int32.min) - 1, out: "d3ffffffff7fffffff")
        t(in: Int64.min, out: "d38000000000000000")
        t(in: Int64.max, out: "d37fffffffffffffff")
    }

    // the Codable EncodeTests.testInt128AndUInt128Encoding.
    @Test func serializeInt128AndUInt128() {
        t(in: Pair<UInt128>(X: UInt128(UInt64.min), Y: UInt128(UInt64.max)), out: "82a15800a159cfffffffffffffffff")
        t(in: UInt128(UInt64.min), out: "00")
        t(in: UInt128(UInt64.max), out: "cfffffffffffffffff")
        t(in: Pair<Int128>(X: Int128(Int64.min), Y: Int128(Int64.max)), out: "82a158d38000000000000000a159d37fffffffffffffff")
        t(in: Int128(Int64.min), out: "d38000000000000000")
        t(in: Int128(Int64.max), out: "d37fffffffffffffff")
        invalid(in: Pair<UInt128>(X: UInt128(UInt64.min), Y: UInt128(UInt64.max) + 1))
        invalid(in: UInt128(UInt64.max) + 1)
        invalid(in: Pair<Int128>(X: Int128(Int64.min) - 1, Y: Int128(Int64.max)))
        invalid(in: Int128(Int64.min) - 1)
        invalid(in: Int128(Int64.max) + 1)
    }

    // The fixstr cases of the Codable EncodeTests.testEncode.
    @Test func serializeFixstr() {
        t(in: "Hello", out: "a548656c6c6f")
        t(in: "", out: "a0")
        t(in: "🎉", out: "a4f09f8e89")
        t(in: "Hello世界", out: "ab48656c6c6fe4b896e7958c")
        t(in: String(repeating: "a", count: 31), out: "bf" + String(repeating: "61", count: 31))
    }

    // `MsgPackEncoder` writes longer strings as str 8 (EncodeTests: "d968..."), which isn't supported yet.
    // The str 8 case of the Codable EncodeTests.testEncode and EncodeStr8UnsupportTests.testEncode.
    @Test func serializeStringFormats() {
        t(in: alphabet4, out: "d968" + alphabet4Hex)
        t(in: alphabet4, options: [], out: "da0068" + alphabet4Hex)
        t(in: "Hello", options: [], out: "a548656c6c6f")
    }

    @Test func serializeStringFormatBoundaries() {
        t(in: String(repeating: "a", count: 32), out: "d920" + String(repeating: "61", count: 32))
        t(in: String(repeating: "a", count: 255), out: "d9ff" + String(repeating: "61", count: 255))
        t(in: String(repeating: "a", count: 256), out: "da0100" + String(repeating: "61", count: 256))
        t(in: String(repeating: "a", count: 65535), out: "daffff" + String(repeating: "61", count: 65535))
        t(in: String(repeating: "a", count: 65536), out: "db00010000" + String(repeating: "61", count: 65536))
        t(in: String(repeating: "a", count: 32), options: [], out: "da0020" + String(repeating: "61", count: 32))
        t(in: String(repeating: "a", count: 255), options: [], out: "da00ff" + String(repeating: "61", count: 255))
    }

    @Test func serializeUnicode() {
        t(in: "👨\u{200D}👩\u{200D}👧", out: "b2f09f91a8e2808df09f91a9e2808df09f91a7")
        t(in: "e\u{0301}", out: "a365cc81")
    }

    // Map keys use the same formats as other strings.
    @Test func serializeLongKeys() {
        let key = String(repeating: "k", count: 32)
        t(in: [key: UInt8(1)], out: "81d920" + String(repeating: "6b", count: 32) + "01")
        t(in: [key: UInt8(1)], options: [], out: "81da0020" + String(repeating: "6b", count: 32) + "01")
    }

    // The fixmap cases of the Codable EncodeTests.testEncode.
    @Test func serializeStruct() {
        t(in: Pair<UInt8>(X: 0x12, Y: 0x34), out: "82a15812a15934")
        t(in: PairStr(X: "abc", Y: "def"), out: "82a158a3616263a159a3646566")
        t(in: Pair<Int8>(X: -0x20, Y: -0x1F), out: "82a158e0a159e1")
        t(in: Empty(), out: "80")
        t(in: Nested(name: "n", pair: Pair(X: 1, Y: 2)), out: "82a46e616d65a16ea47061697282a15801a15902")
    }

    @Test func serializeDictionary() {
        t(in: [String: UInt8](), out: "80")
        t(in: ["X": UInt8(0x12)], out: "81a15812")
    }

    // The nil and Bool cases of the Codable EncodeTests.testEncode.
    @Test func serializeNilAndBool() {
        t(in: Int?.none, out: "c0")
        t(in: [Int8]?.none, out: "c0")
        t(in: false, out: "c2")
        t(in: true, out: "c3")
        t(in: Int8?(5), out: "05")
        t(in: String?("a"), out: "a161")
    }

    @Test func serializeOptionalField() {
        t(in: Options(enabled: true, limit: nil), out: "82a7656e61626c6564c3a56c696d6974c0")
        t(in: Options(enabled: false, limit: -1), out: "82a7656e61626c6564c2a56c696d6974ff")
        t(in: Pair(X: true, Y: false), out: "82a158c3a159c2")
    }

    // The floating-point cases of the Codable EncodeTests.testEncode.
    @Test func serializeFloatingPoint() {
        t(in: Float(3.14), out: "ca4048f5c3")
        t(in: Double(2.34), out: "cb4002b851eb851eb8")
        t(in: Pair<Float>(X: 2.34, Y: 3.14), out: "82a158ca4015c28fa159ca4048f5c3")
    }

    @Test func serializeFloatingPointSpecials() {
        t(in: Float.infinity, out: "ca7f800000")
        t(in: -Float.infinity, out: "caff800000")
        t(in: Float.nan, out: "ca7fc00000")
        t(in: Double.infinity, out: "cb7ff0000000000000")
        t(in: -Double.infinity, out: "cbfff0000000000000")
        t(in: Double.nan, out: "cb7ff8000000000000")
    }

    #if !((os(macOS) || targetEnvironment(macCatalyst)) && arch(x86_64))  // Float16 is unavailable on Intel Macs
    // Float16 uses the protocol's default: it is written as a Float.
    @Test func serializeFloat16() {
        t(in: Float16(1.0), out: "ca3f800000")
    }
    #endif

    // `MsgPackEncoder` writes Data as bin 8/16/32.
    @Test func serializeBinary() {
        t(in: Blob(data: []), out: "81a464617461c400")
        t(in: Blob(data: [0x12, 0x34, 0x56]), out: "81a464617461c403123456")
        t(in: ByteSequence(bytes: [0x12, 0x34, 0x56], byteCount: 3), out: "c403123456")
    }

    @Test func serializeBinaryFormatBoundaries() {
        t(in: ByteSequence(bytes: [UInt8](repeating: 1, count: 255), byteCount: 255), out: "c4ff" + String(repeating: "01", count: 255))
        t(in: ByteSequence(bytes: [UInt8](repeating: 1, count: 256), byteCount: 256), out: "c50100" + String(repeating: "01", count: 256))
        t(in: ByteSequence(bytes: [UInt8](repeating: 1, count: 65535), byteCount: 65535), out: "c5ffff" + String(repeating: "01", count: 65535))
        t(in: ByteSequence(bytes: [UInt8](repeating: 1, count: 65536), byteCount: 65536), out: "c600010000" + String(repeating: "01", count: 65536))
    }

    // the Codable EncodeStr8UnsupportTests.testEncode: without str8FormatSupport, Data is written as a string.
    @Test func serializeBinaryWithoutStr8() {
        t(in: ByteSequence(bytes: [0x12, 0x34, 0x56], byteCount: 3), options: [], out: "a3123456")
        t(in: ByteSequence(bytes: Array(alphabet4.utf8), byteCount: 104), options: [], out: "da0068" + alphabet4Hex)
        t(in: Blob(data: [0x12]), options: [], out: "81a464617461a112")
    }

    // Without byteCount, the bytes are held and written by finish().
    @Test func serializeBinaryWithoutByteCount() {
        t(in: ByteSequence(bytes: [], byteCount: nil), out: "c400")
        t(in: ByteSequence(bytes: [0x12, 0x34, 0x56], byteCount: nil), out: "c403123456")
        t(in: ByteSequence(bytes: [UInt8](repeating: 1, count: 256), byteCount: nil), out: "c50100" + String(repeating: "01", count: 256))
        t(in: ByteSequence(bytes: [0x12, 0x34, 0x56], byteCount: nil), options: [], out: "a3123456")
    }

    @Test func serializeBinaryWithWrongByteCount() {
        invalid(in: ByteSequence(bytes: [0x12, 0x34, 0x56], byteCount: 2))
        invalid(in: ByteSequence(bytes: [0x12, 0x34, 0x56], byteCount: 4))
    }

    // The array cases of the Codable EncodeTests.testEncode.
    @Test func serializeArray() {
        t(in: [UInt8]([0x12, 0x34, 0x56]), out: "93123456")
        t(in: ["abc", "xyz", "ddd"], out: "93a3616263a378797aa3646464")
        t(in: [Int8]([-0x20, -0x1F]), out: "92e0e1")
        t(in: [Float]([2.34, 3.14]), out: "92ca4015c28fca4048f5c3")
        t(in: [false, true], out: "92c2c3")
        t(in: [String](), out: "90")
        t(in: PairArray(X: 0x12, Y: 0x34), out: "921234")
        t(in: [Int8?]([nil, 1]), out: "92c001")
        t(in: [[UInt8]]([[0x12, 0x34], [0x56, 0x78]]), out: "92921234925678")
        t(in: [Pair<UInt8>(X: 0x12, Y: 0x34)], out: "9182a15812a15934")
        t(in: Strings(a: ["abc"]), out: "81a16191a3616263")
    }

    @Test func serializeArrayFormatBoundaries() {
        t(in: [UInt8](repeating: 1, count: 15), out: "9f" + String(repeating: "01", count: 15))
        t(in: [UInt8](repeating: 1, count: 16), out: "dc0010" + String(repeating: "01", count: 16))
        t(in: [UInt8](repeating: 1, count: 65535), out: "dcffff" + String(repeating: "01", count: 65535))
        t(in: [UInt8](repeating: 1, count: 65536), out: "dd00010000" + String(repeating: "01", count: 65536))
    }

    // Without elementCount, finish() inserts the header before the elements.
    @Test func serializeArrayWithoutElementCount() {
        t(in: ElementSequence<UInt8>(elements: [], elementCount: nil), out: "90")
        t(in: ElementSequence<UInt8>(elements: [0x12, 0x34], elementCount: nil), out: "921234")
        t(
            in: ElementSequence<UInt8>(elements: [UInt8](repeating: 1, count: 15), elementCount: nil),
            out: "9f" + String(repeating: "01", count: 15))
        t(
            in: ElementSequence<UInt8>(elements: [UInt8](repeating: 1, count: 16), elementCount: nil),
            out: "dc0010" + String(repeating: "01", count: 16))
        // Nested, after other values.
        t(
            in: ElementSequence(
                elements: [
                    ElementSequence<UInt8>(elements: [1], elementCount: nil),
                    ElementSequence<UInt8>(elements: [2, 3], elementCount: nil),
                ], elementCount: nil),
            out: "929101920203")
        t(in: ["a": ElementSequence<UInt8>(elements: [1, 2], elementCount: nil)], out: "81a161920102")
        // The header moves the elements in the output, which grows as it's written: around its first capacity
        // (256 bytes), and with a header of 5 bytes.
        for count in [250, 252, 253, 254, 255, 256, 300, 65535, 65536] {
            let elements = [UInt8](repeating: 1, count: count)
            let known = try? serializer.serialize(elements) { span in span.withUnsafeBytes { Array($0) } }
            let unknown = try? serializer.serialize(ElementSequence(elements: elements, elementCount: nil)) { span in
                span.withUnsafeBytes { Array($0) }
            }
            #expect(known != nil && unknown == known, "\(count) elements")
        }
    }

    @Test func serializeArrayWithWrongElementCount() {
        invalid(in: ElementSequence<UInt8>(elements: [1, 2, 3], elementCount: 2))
        invalid(in: ElementSequence<UInt8>(elements: [1, 2, 3], elementCount: 4))
    }

    // `MsgPackEncoder` writes a map of more than 15 pairs as map 16/32.
    @Test func serializeMapFormats() {
        t(in: Sixteen(), out: "de0010a16100a16200a16300a16400a16500a16600a16700a16800a16900a16a00a16b00a16c00a16d00a16e00a16f00a17000")
        let fifteen = (0 ..< 15).map { ("k\($0 % 10)\($0 / 10)", UInt8($0)) }
        t(in: PairSequence(pairs: fifteen, pairCount: 15), out: "8f" + fifteenHex)
        t(in: PairSequence(pairs: fifteen + [("zz", 0x7F)], pairCount: 16), out: "de0010" + fifteenHex + "a27a7a7f")
        let many = (0 ..< 65536).map { (String($0), UInt8(0)) }
        let bytes = try? serializer.serialize(PairSequence(pairs: many, pairCount: 65536)) { span in
            span.withUnsafeBytes { Array($0.prefix(5)) }
        }
        #expect(bytes?.hexDescription == "df00010000")
    }

    // Without pairCount, finish() inserts the header before the pairs.
    @Test func serializeMapWithoutPairCount() {
        t(in: PairSequence<UInt8>(pairs: [], pairCount: nil), out: "80")
        t(in: PairSequence<UInt8>(pairs: [("X", 0x12), ("Y", 0x34)], pairCount: nil), out: "82a15812a15934")
        let fifteen = (0 ..< 15).map { ("k\($0 % 10)\($0 / 10)", UInt8($0)) }
        t(in: PairSequence(pairs: fifteen, pairCount: nil), out: "8f" + fifteenHex)
        t(in: PairSequence(pairs: fifteen + [("zz", 0x7F)], pairCount: nil), out: "de0010" + fifteenHex + "a27a7a7f")
        // Nested, after a key.
        t(
            in: PairSequence(pairs: [("a", PairSequence<UInt8>(pairs: [("b", 1)], pairCount: nil))], pairCount: nil),
            out: "81a16181a16201")
        t(in: [PairSequence<UInt8>(pairs: [("b", 1)], pairCount: nil)], out: "9181a16201")
    }

    // Keys that aren't strings, written as they are with @SerializeBy([.pass : .pass]).
    @Test func serializeMapWithNonStringKeys() {
        t(in: IntKeys(map: [1: "a"]), out: "81a36d61708101a161")
        t(in: IntKeys(map: [-32: "a"]), out: "81a36d617081e0a161")
        t(in: IntKeys(map: [.min: "a"]), out: "81a36d617081d080a161")
        t(in: IntKeys(map: [:]), out: "81a36d617080")
        t(
            in: StructKeys(map: [Small(tag: "tag1"): Small(tag: "tag2")]),
            out: "81a36d61708181a3746167a47461673181a3746167a474616732")
        // The pairs keep their order.
        t(in: PairList(pairs: [(1, true), (2, false)]), out: "81a5706169727382" + "01c3" + "02c2")
        t(in: PairList(pairs: [(1, true), (1, false)]), out: "81a5706169727382" + "01c3" + "01c2")
        // The standard conformance writes the keys as they are too, since swift-serialization 36b4f79.
        t(in: StandardKeys(map: [1: "a"]), out: "81a36d61708101a161")
        t(in: StandardKeys(map: [.min: "a"]), out: "81a36d617081d38000000000000000a161")
        t(
            in: StandardStructKeys(map: [Small(tag: "tag1"): Small(tag: "tag2")]),
            out: "81a36d61708181a3746167a47461673181a3746167a474616732")
    }

    @Test func serializeMapWithWrongPairCount() {
        invalid(in: PairSequence<UInt8>(pairs: [("X", 1), ("Y", 2)], pairCount: 1))
        invalid(in: PairSequence<UInt8>(pairs: [("X", 1), ("Y", 2)], pairCount: 3))
    }
}
#endif
