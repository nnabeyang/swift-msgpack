#if Codable
import XCTest
import SwiftMsgpack

final class TimestampTests: XCTestCase {
    private static let allModes: [MsgPackDecoder.DecodingOption] = [[], [.lazyScan]]

    /// Writes the timestamp, and reads it back from the output.
    private func t(seconds: Int64, nanoseconds: Int32, out: String, file: StaticString = #filePath, line: UInt = #line) throws {
        let timestamp = MsgPackTimestamp(seconds: seconds, nanoseconds: nanoseconds)
        let data = try MsgPackEncoder().encode(timestamp)
        XCTAssertEqual(data.hexDescription, out, file: file, line: line)
        for options in Self.allModes {
            XCTAssertEqual(try MsgPackDecoder(options: options).decode(MsgPackTimestamp.self, from: data), timestamp, file: file, line: line)
        }
    }

    private func assertCorrupted(_ input: String, file: StaticString = #filePath, line: UInt = #line) {
        let digits = Array(input)
        let data = Data(stride(from: 0, to: digits.count, by: 2).map { UInt8(String(digits[$0 ... $0 + 1]), radix: 16)! })
        for options in Self.allModes {
            XCTAssertThrowsError(try MsgPackDecoder(options: options).decode(MsgPackTimestamp.self, from: data), file: file, line: line) { error in
                guard case DecodingError.dataCorrupted = error else {
                    return XCTFail("expected dataCorrupted, got \(error)", file: file, line: line)
                }
            }
        }
    }

    func testFormats() throws {
        // The last seconds of the 32-bit format. 2^32 seconds don't fit in it.
        try t(seconds: 4_294_967_295, nanoseconds: 0, out: "d6ffffffffff")
        try t(seconds: 4_294_967_296, nanoseconds: 0, out: "d7ff0000000100000000")
        try t(seconds: 17_179_869_183, nanoseconds: 0, out: "d7ff00000003ffffffff")
        try t(seconds: 17_179_869_183, nanoseconds: 999_999_999, out: "d7ffee6b27ffffffffff")
        // 2^34 seconds and negative seconds need 96 bits.
        try t(seconds: 17_179_869_184, nanoseconds: 0, out: "c70cff000000000000000400000000")
        try t(seconds: -1, nanoseconds: 0, out: "c70cff00000000ffffffffffffffff")
        try t(seconds: -1, nanoseconds: 999_999_999, out: "c70cff3b9ac9ffffffffffffffffff")
    }

    func testEncodeNanosecondsOutOfRange() {
        for nanoseconds: Int32 in [-1, .min, 1_000_000_000, .max] {
            for seconds: Int64 in [0, 1, 17_179_869_184, -1] {
                let timestamp = MsgPackTimestamp(seconds: seconds, nanoseconds: nanoseconds)
                XCTAssertThrowsError(try MsgPackEncoder().encode(["t": timestamp])) { error in
                    guard case EncodingError.invalidValue = error else {
                        return XCTFail("expected invalidValue, got \(error)")
                    }
                }
            }
        }
    }

    func testDecodeNanosecondsOutOfRange() {
        // 1,000,000,000 and the most that the format holds, in the 64-bit and the 96-bit format.
        assertCorrupted("d7ffee6b280000000000")
        assertCorrupted("d7fffffffffc00000001")
        assertCorrupted("c70cff3b9aca000000000000000000")
        assertCorrupted("c70cff800000000000000000000001")
        assertCorrupted("c70cffffffffff0000000000000001")
    }

    func testDecodeOtherLengths() {
        assertCorrupted("d4ff00")
        assertCorrupted("d5ff0000")
        assertCorrupted("c700ff")
        assertCorrupted("d8ff" + String(repeating: "00", count: 16))
    }
}
#endif
