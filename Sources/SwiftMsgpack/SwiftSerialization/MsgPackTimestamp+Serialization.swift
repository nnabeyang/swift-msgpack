#if MSGPACK_SERIALIZATION
import EmbeddedDate
import Serialization

// Nanoseconds out of `0...999_999_999` are an error when writing and reading, as with `MsgPackEncoder` and
// `MsgPackDecoder`.
extension MsgPackTimestamp: MsgPackExtensionCodable {
    public static var extensionType: Int8 { -1 }

    public func extensionData() throws(SerializationError) -> [UInt8] {
        guard let data = formattedData else {
            throw .invalidValue("MsgPackTimestamp has \(nanoseconds) nanoseconds, out of \(Self.nanosecondRange)")
        }
        return data
    }

    public init(extensionData data: [UInt8]) throws(DeserializationError) {
        guard let (seconds, nanoseconds) = Self.parse(data) else {
            throw .dataCorrupted(message: "MsgPackTimestamp is 4, 8 or 12 bytes, not \(data.count)")
        }
        guard nanoseconds <= UInt32(Self.nanosecondRange.upperBound) else {
            throw .dataCorrupted(message: "MsgPackTimestamp has \(nanoseconds) nanoseconds, out of \(Self.nanosecondRange)")
        }
        self.init(seconds: seconds, nanoseconds: Int32(nanoseconds))
    }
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
