#if Codable
import SwiftMsgpack
import XCTest

/// Input that ends early or isn't MessagePack must throw a `DecodingError`, and never trap or read outside the data.
/// Run with `--sanitize=address` to check the reads too.
final class MalformedInputTests: XCTestCase {
    private static let allModes: [MsgPackDecoder.DecodingOption] = [[], [.lazyScan]]

    private struct Child<T: Decodable>: Decodable {
        let a: T
    }

    private func decode<T: Decodable>(_: T.Type, _ bytes: [UInt8], _ options: MsgPackDecoder.DecodingOption) throws -> T {
        try MsgPackDecoder(options: options).decode(T.self, from: Data(bytes))
    }

    private func assertCorrupted<T: Decodable>(
        _: T.Type, _ bytes: [UInt8], file: StaticString = #filePath, line: UInt = #line
    ) {
        for options in Self.allModes {
            XCTAssertThrowsError(try decode(T.self, bytes, options), "\(bytes.prefix(16))", file: file, line: line) { error in
                guard case DecodingError.dataCorrupted = error else {
                    return XCTFail("expected dataCorrupted, got \(error)", file: file, line: line)
                }
            }
        }
    }

    private func nestedArrays(_ depth: Int) -> [UInt8] {
        [UInt8](repeating: 0x91, count: depth) + [0x01]
    }

    /// One value of each format, by its bytes.
    private static let formats: [[UInt8]] = [
        [0x01], [0xE0], [0xC0], [0xC2], [0xC3],
        [0xCC, 0x80], [0xCD, 1, 2], [0xCE, 1, 2, 3, 4], [0xCF, 1, 2, 3, 4, 5, 6, 7, 8],
        [0xD0, 0x80], [0xD1, 0x80, 2], [0xD2, 0x80, 2, 3, 4], [0xD3, 0x80, 2, 3, 4, 5, 6, 7, 8],
        [0xCA, 0x3F, 0x80, 0, 0], [0xCB, 0x3F, 0xF0, 0, 0, 0, 0, 0, 0],
        [0xA3, 0x61, 0x62, 0x63], [0xD9, 2, 0x61, 0x62], [0xDA, 0, 2, 0x61, 0x62], [0xDB, 0, 0, 0, 2, 0x61, 0x62],
        [0xC4, 2, 1, 2], [0xC5, 0, 2, 1, 2], [0xC6, 0, 0, 0, 2, 1, 2],
        [0xD4, 5, 1], [0xD5, 5, 1, 2], [0xD6, 5, 1, 2, 3, 4], [0xD7, 5, 1, 2, 3, 4, 5, 6, 7, 8],
        [0xD8, 5] + [UInt8](1 ... 16),
        [0xC7, 3, 5, 1, 2, 3], [0xC8, 0, 3, 5, 1, 2, 3], [0xC9, 0, 0, 0, 3, 5, 1, 2, 3],
        [0x92, 1, 2], [0xDC, 0, 2, 1, 2], [0xDD, 0, 0, 0, 2, 1, 2],
        [0x81, 0xA1, 0x61, 1], [0xDE, 0, 1, 0xA1, 0x61, 1], [0xDF, 0, 0, 0, 1, 0xA1, 0x61, 1],
        [0x90], [0x80], [0x92, 0x81, 0xA1, 0x61, 0x91, 0xC0, 0xCD, 1, 2],
    ]

    func testLengthsOverTheInput() {
        assertCorrupted(UInt32.self, [0xCE, 0x01])
        assertCorrupted([UInt64?].self, [0xDC, 0x00, 0x26] + [UInt8](repeating: 0xC0, count: 36) + [0xCF])
        assertCorrupted(Data.self, [0xC4, 0xC8] + [UInt8](repeating: 0x41, count: 40))
        assertCorrupted(String.self, [0xD9, 0xC8] + [UInt8](repeating: 0x41, count: 40))
        assertCorrupted(Data.self, [0xC6, 0xFF, 0xFF, 0xFF, 0xFF, 0x41])
        assertCorrupted(MsgPackRawValue.self, [0xC9, 0xFF, 0xFF, 0xFF, 0xFF, 0x05, 0x41])
        assertCorrupted(Int.self, [])
        XCTAssertThrowsError(try MsgPackDecoder().decode(Int.self, from: Data()))
    }

    func testCountsOverTheInput() {
        assertCorrupted([Int].self, [0xDD, 0xFF, 0xFF, 0xFF, 0xFF])
        assertCorrupted([String: Int].self, [0xDF, 0xFF, 0xFF, 0xFF, 0xFF])
        assertCorrupted([Int].self, [0x93, 1, 2])
        assertCorrupted([String: Int].self, [0x82, 0xA1, 0x61, 1])
        // The bytes left are enough for the inner array alone, but not for the rest of the outer one too.
        assertCorrupted([[Int]].self, [0x93, 0x93, 1, 2, 3, 0x90])
        // Every array claims all the bytes that are left. Reserving memory for each would take 256 times too much.
        let count: UInt32 = 1_000_000
        let header = [0xDD] + withUnsafeBytes(of: count.bigEndian) { [UInt8]($0) }
        assertCorrupted([AnyCodable].self, [UInt8]((0 ..< 256).map { _ in header }.joined()) + [UInt8](repeating: 0xC0, count: Int(count)))
    }

    func testNeverUsedByte() {
        assertCorrupted(Int.self, [0xC1])
        assertCorrupted(AnyCodable.self, [0x92, 0x01, 0xC1])
        assertCorrupted(Child<Int>.self, [0x82, 0xA1, 0x61, 0x01, 0xA1, 0x62, 0xC1])
    }

    func testTruncatedValues() throws {
        for format in Self.formats {
            for options in Self.allModes {
                XCTAssertEqual(try decode(MsgPackRawValue.self, format, options).bytes, format)
            }
            // Alone, in an array and in a map that is skipped over.
            for bytes in [format, [0x92, 0x01] + format, [0x81, 0xA1, 0x62] + format] {
                for count in 0 ..< bytes.count {
                    assertCorrupted(MsgPackRawValue.self, [UInt8](bytes.prefix(count)))
                    assertCorrupted(AnyCodable.self, [UInt8](bytes.prefix(count)))
                }
            }
        }
    }

    func testDepth() throws {
        for options in Self.allModes {
            XCTAssertEqual(try decode(MsgPackRawValue.self, nestedArrays(256), options).bytes, nestedArrays(256))
            // The depth goes back after each array.
            let siblings = [0xDC, 0x01, 0x2C] + [UInt8](repeating: 0x90, count: 300)
            XCTAssertEqual(try decode([[Int]].self, siblings, options).count, 300)
        }
        assertCorrupted(MsgPackRawValue.self, nestedArrays(257))
        assertCorrupted(Int.self, nestedArrays(1_000_000))
        assertCorrupted(Int.self, [UInt8](repeating: 0x81, count: 1_000_000) + [0x01])
        assertCorrupted(Child<Int>.self, [0x82, 0xA1, 0x61, 0x01, 0xA1, 0x62] + nestedArrays(256))
    }

    func testChangedBytes() {
        var random = SplitMix64(state: 42)
        let valid = [0xDC, 0, UInt8(Self.formats.count)] + Self.formats.joined()
        for _ in 0 ..< 3000 {
            var bytes = valid
            for _ in 0 ..< Int.random(in: 1 ... 4, using: &random) {
                bytes[Int.random(in: bytes.indices, using: &random)] = .random(in: 0 ... 255, using: &random)
            }
            // Both modes accept the same input, and find the same end of the value.
            let ends = Self.allModes.map { options -> Int? in
                do {
                    let value = try decode(MsgPackRawValue.self, bytes, options)
                    _ = try? decode(AnyCodable.self, bytes, options)
                    return value.bytes.count
                } catch {
                    XCTAssertTrue(error is DecodingError, "\(error)")
                    return nil
                }
            }
            XCTAssertEqual(ends[0], ends[1], "\(bytes)")
        }
    }

    private func assertThrows<T: Decodable>(
        _: T.Type, _ value: [UInt8], file: StaticString = #filePath, line: UInt = #line, _ matches: (DecodingError) -> Bool
    ) {
        for options in Self.allModes {
            for body in [
                { _ = try self.decode(T.self, value, options) },
                { _ = try self.decode([T].self, [0x91] + value, options) },
                { _ = try self.decode(Child<T>.self, [0x81, 0xA1, 0x61] + value, options) },
                { _ = try self.decode(Unkeyed<T>.self, [0x91] + value, options) },
            ] {
                XCTAssertThrowsError(try body(), file: file, line: line) { error in
                    XCTAssertTrue((error as? DecodingError).map(matches) ?? false, "\(error)", file: file, line: line)
                }
            }
        }
    }

    /// Reads its element with the method for the type itself, which `Array` doesn't.
    private struct Unkeyed<T: Decodable>: Decodable {
        init(from decoder: Decoder) throws {
            var container = try decoder.unkeyedContainer()
            switch T.self {
            case is Bool.Type: _ = try container.decode(Bool.self)
            case is String.Type: _ = try container.decode(String.self)
            case is Float.Type: _ = try container.decode(Float.self)
            case is Double.Type: _ = try container.decode(Double.self)
            default: XCTFail("\(T.self)")
            }
        }
    }

    func testNilForNonOptional() throws {
        func isValueNotFound(_ error: DecodingError) -> Bool {
            if case .valueNotFound = error { return true }
            return false
        }
        assertThrows(Bool.self, [0xC0], isValueNotFound)
        assertThrows(String.self, [0xC0], isValueNotFound)
        assertThrows(Float.self, [0xC0], isValueNotFound)
        assertThrows(Double.self, [0xC0], isValueNotFound)
        for options in Self.allModes {
            XCTAssertEqual(try decode([String?].self, [0x92, 0xC0, 0xA1, 0x61], options), [nil, "a"])
            XCTAssertNil(try decode(Child<Double?>.self, [0x81, 0xA1, 0x61, 0xC0], options).a)
        }
    }

    func testInvalidUTF8() throws {
        assertThrows(String.self, [0xA2, 0xFF, 0xFE]) { error in
            if case .dataCorrupted = error { return true }
            return false
        }
        for options in Self.allModes {
            // A key that isn't valid UTF-8 is skipped.
            XCTAssertEqual(try decode(Child<Int>.self, [0x82, 0xA1, 0xFF, 0x01, 0xA1, 0x61, 0x02], options).a, 2)
        }
    }
}

/// A generator with a seed, so that every run changes the same bytes.
private struct SplitMix64: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
#endif
