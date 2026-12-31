#if MSGPACK_SERIALIZATION
import EmbeddedDate
import Serialization

// With `MsgPackSerializer`, a timestamp is written in the smallest of the 32, 64 and 96-bit formats that holds it, as
// the specification describes. Unlike `MsgPackEncoder`, which traps converting them to 32 bits, seconds from 2^32 up
// to 2^34 with no nanoseconds are written in the 64-bit format, and nanoseconds out of `0...999_999_999` are an error
// when writing and reading.
extension MsgPackTimestamp: MsgPackExtensionCodable {
    public static var extensionType: Int8 { -1 }

    public func extensionData() throws(SerializationError) -> [UInt8] {
        guard Self.nanosecondRange.contains(nanoseconds) else {
            throw .invalidValue("MsgPackTimestamp has \(nanoseconds) nanoseconds, out of \(Self.nanosecondRange)")
        }
        let nanoseconds = UInt32(nanoseconds)
        if seconds >> 34 == 0 {
            let data64 = UInt64(nanoseconds) << 34 | UInt64(seconds)
            if data64 >> 32 == 0 {
                return bigEndianBytes(UInt32(data64))
            }
            return bigEndianBytes(data64)
        }
        return bigEndianBytes(nanoseconds) + bigEndianBytes(seconds)
    }

    public init(extensionData data: [UInt8]) throws(DeserializationError) {
        let nanoseconds: UInt32
        switch data.count {
        case 4:
            seconds = Int64(Self.integer(UInt32.self, data, at: 0))
            nanoseconds = 0
        case 8:
            let data64 = Self.integer(UInt64.self, data, at: 0)
            seconds = Int64(data64 & (1 << 34 - 1))
            nanoseconds = UInt32(data64 >> 34)
        case 12:
            nanoseconds = Self.integer(UInt32.self, data, at: 0)
            seconds = Self.integer(Int64.self, data, at: 4)
        default:
            throw .dataCorrupted(message: "MsgPackTimestamp is 4, 8 or 12 bytes, not \(data.count)")
        }
        guard nanoseconds <= UInt32(Self.nanosecondRange.upperBound) else {
            throw .dataCorrupted(message: "MsgPackTimestamp has \(nanoseconds) nanoseconds, out of \(Self.nanosecondRange)")
        }
        self.nanoseconds = Int32(nanoseconds)
    }

    private static var nanosecondRange: ClosedRange<Int32> { 0 ... 999_999_999 }

    private static func integer<T: FixedWidthInteger>(_: T.Type, _ data: [UInt8], at offset: Int) -> T {
        var value: T = 0
        for byte in data[offset ..< offset + T.bitWidth / 8] {
            value = value << 8 | T(truncatingIfNeeded: byte)
        }
        return value
    }
}

private func bigEndianBytes<T: FixedWidthInteger>(_ value: T) -> [UInt8] {
    (0 ..< T.bitWidth / 8).reversed().map { UInt8(truncatingIfNeeded: value >> ($0 * 8)) }
}

extension MsgPackTimestamp {
    /// Creates a timestamp of the date, rounded to the nearest nanosecond.
    ///
    /// Traps if the date isn't finite or is out of the range of `Int64` seconds, as `Int64(_: Double)` does.
    public init(_ date: Date) {
        // Split the interval since 2001, which `Date` holds, so as not to lose precision.
        let interval = date.timeIntervalSinceReferenceDate
        let whole = interval.rounded(.down)
        var seconds = Int64(whole) + Int64(Date.timeIntervalBetween1970AndReferenceDate)
        var nanoseconds = Int32(((interval - whole) * 1e9).rounded())
        if nanoseconds > Self.nanosecondRange.upperBound {
            seconds += 1
            nanoseconds = 0
        }
        self.init(seconds: seconds, nanoseconds: nanoseconds)
    }

    /// The date of the timestamp. `Date` holds a `Double`, so it may lose some of the nanoseconds.
    public var date: Date {
        Date(
            timeIntervalSinceReferenceDate: Double(seconds) - Date.timeIntervalBetween1970AndReferenceDate
                + Double(nanoseconds) / 1e9)
    }
}
#endif
