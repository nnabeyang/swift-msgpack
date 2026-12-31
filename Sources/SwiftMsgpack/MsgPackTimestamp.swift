#if Codable
import Foundation
#endif

/// A MessagePack Timestamp (extension type -1): seconds and nanoseconds since 1970-01-01 00:00:00 UTC.
public struct MsgPackTimestamp: Hashable, Sendable {
    /// Seconds since 1970-01-01 00:00:00 UTC.
    public var seconds: Int64
    /// Nanoseconds in the second, `0...999_999_999`.
    public var nanoseconds: Int32

    public init(seconds: Int64, nanoseconds: Int32) {
        self.seconds = seconds
        self.nanoseconds = nanoseconds
    }
}

// The formats of the data, which both traits write and read.
extension MsgPackTimestamp {
    static var nanosecondRange: ClosedRange<Int32> { 0 ... 999_999_999 }

    /// The data in the smallest of the 32, 64 and 96-bit formats that holds the timestamp, as the specification
    /// describes, or `nil` if the nanoseconds are out of `nanosecondRange`.
    var formattedData: [UInt8]? {
        guard Self.nanosecondRange.contains(nanoseconds) else { return nil }
        let nanoseconds = UInt32(nanoseconds)
        if seconds >> 34 == 0 {
            let data64 = UInt64(nanoseconds) << 34 | UInt64(seconds)
            if data64 >> 32 == 0 {
                return Self.bytes(UInt32(data64))
            }
            return Self.bytes(data64)
        }
        return Self.bytes(nanoseconds) + Self.bytes(seconds)
    }

    /// The seconds and the nanoseconds in `data`, or `nil` if its length is of no format. The nanoseconds may be out of
    /// `nanosecondRange`, which the caller checks.
    static func parse(_ data: [UInt8]) -> (seconds: Int64, nanoseconds: UInt32)? {
        switch data.count {
        case 4:
            return (Int64(integer(UInt32.self, data, at: 0)), 0)
        case 8:
            let data64 = integer(UInt64.self, data, at: 0)
            return (Int64(data64 & (1 << 34 - 1)), UInt32(data64 >> 34))
        case 12:
            return (integer(Int64.self, data, at: 4), integer(UInt32.self, data, at: 0))
        default:
            return nil
        }
    }

    private static func integer<T: FixedWidthInteger>(_: T.Type, _ data: [UInt8], at offset: Int) -> T {
        var value: T = 0
        for byte in data[offset ..< offset + T.bitWidth / 8] {
            value = value << 8 | T(truncatingIfNeeded: byte)
        }
        return value
    }

    private static func bytes<T: FixedWidthInteger>(_ value: T) -> [UInt8] {
        (0 ..< T.bitWidth / 8).reversed().map { UInt8(truncatingIfNeeded: value >> ($0 * 8)) }
    }
}

#if Codable
extension MsgPackTimestamp {
    enum CodingKeys: CodingKey {
        case seconds
        case nanoseconds
    }
}

extension MsgPackTimestamp: MsgPackCodable {
    public init(msgPack data: Data) throws {
        guard let (seconds, nanoseconds) = Self.parse([UInt8](data)),
            let nanoseconds = Int32(exactly: nanoseconds), Self.nanosecondRange.contains(nanoseconds)
        else {
            throw MsgPackDecodingError.dataCorrupted
        }
        self.init(seconds: seconds, nanoseconds: nanoseconds)
    }

    public var type: Int8 { -1 }
    public func encodeMsgPack() throws -> [UInt8] {
        guard let data = formattedData else {
            throw EncodingError.invalidValue(
                self,
                EncodingError.Context(codingPath: [], debugDescription: "MsgPackTimestamp has \(nanoseconds) nanoseconds, out of \(Self.nanosecondRange)"))
        }
        return data
    }
}
#endif
