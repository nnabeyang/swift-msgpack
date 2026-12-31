import SwiftMsgpack
import Serialization

func hexString(_ bytes: [UInt8]) -> String {
    let digits: [Character] = ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "a", "b", "c", "d", "e", "f"]
    var hex = ""
    for byte in bytes {
        hex.append(digits[Int(byte >> 4)])
        hex.append(digits[Int(byte & 0x0F)])
    }
    return hex
}

func roundTrip<T: FixedWidthInteger & CommonSerializable & CommonDeserializable>(_ value: T) {
    let bytes: [UInt8]
    do throws(SerializationError) {
        bytes = try MsgPackSerializer().serialize(value) { span in span.withUnsafeBytes { Array($0) } }
    } catch {
        print("\(value): serialization failed: \(error)")
        return
    }
    let deserialized: T
    do throws(DeserializationError) {
        deserialized = try MsgPackDeserializer().deserialize(T.self, from: bytes.span.bytes)
    } catch {
        print("\(value): deserialization failed: \(error)")
        return
    }
    print("\(value) -> \(hexString(bytes)) -> \(deserialized)")
}

/// Keys that aren't strings, written as they are by the standard `Dictionary` conformance.
@CommonSerializable
@CommonDeserializable
struct Tagged: Hashable {
    let tag: String
}

@CommonSerializable
@CommonDeserializable
struct Lookup: Equatable {
    let codes: [Int8: String]
    let links: [Tagged: Tagged]
}

@CommonSerializable
@CommonDeserializable
struct Point: Equatable {
    let x: Int8
    let y: Int8
    let name: String
}

func roundTrip(_ point: Point) {
    let bytes: [UInt8]
    do throws(SerializationError) {
        bytes = try MsgPackSerializer().serialize(point) { span in span.withUnsafeBytes { Array($0) } }
    } catch {
        print("\(point.name): serialization failed: \(error)")
        return
    }
    print("\(point.name) -> \(hexString(bytes))")
    deserializePoint(from: bytes)
}

func deserializePoint(from bytes: [UInt8]) {
    let point: Point
    do throws(DeserializationError) {
        point = try MsgPackDeserializer().deserialize(Point.self, from: bytes.span.bytes)
    } catch {
        print("\(hexString(bytes)): deserialization failed: \(error)")
        return
    }
    print("\(hexString(bytes)) -> Point(x: \(point.x), y: \(point.y), name: \(point.name))")
}

/// Serializes `value` and returns the bytes as hex, or the error.
func serializedHex(_ value: some CommonSerializable) -> String {
    do throws(SerializationError) {
        return hexString(try MsgPackSerializer().serialize(value) { span in span.withUnsafeBytes { Array($0) } })
    } catch {
        return "serialization failed: \(error)"
    }
}

func roundTrip(_ value: Bool) {
    let hex = serializedHex(value)
    do throws(DeserializationError) {
        let deserialized = try MsgPackDeserializer().deserialize(Bool.self, from: [UInt8](hexString: hex).span.bytes)
        print("\(value) -> \(hex) -> \(deserialized)")
    } catch {
        print("\(hex): deserialization failed: \(error)")
    }
}

func describe(_ value: Int8?) -> String {
    if let value { "\(value)" } else { "nil" }
}

func roundTrip(_ value: Int8?) {
    let hex = serializedHex(value)
    do throws(DeserializationError) {
        let deserialized = try MsgPackDeserializer().deserialize(Int8?.self, from: [UInt8](hexString: hex).span.bytes)
        print("\(describe(value)) -> \(hex) -> \(describe(deserialized))")
    } catch {
        print("\(hex): deserialization failed: \(error)")
    }
}

@CommonSerializable
@CommonDeserializable
struct Options {
    let enabled: Bool
    var limit: Int8?
}

func deserializeOptions(from hex: String) {
    do throws(DeserializationError) {
        let options = try MsgPackDeserializer().deserialize(Options.self, from: [UInt8](hexString: hex).span.bytes)
        print("\(hex) -> Options(enabled: \(options.enabled), limit: \(describe(options.limit)))")
    } catch {
        print("\(hex): deserialization failed: \(error)")
    }
}

extension [UInt8] {
    init(hexString: String) {
        self = []
        var high: UInt8?
        for byte in hexString.utf8 {
            let digit = byte <= 0x39 ? byte - 0x30 : byte - 0x61 + 10
            if let h = high {
                append(h << 4 | digit)
                high = nil
            } else {
                high = digit
            }
        }
    }
}

func roundTrip(_ value: Float) {
    let hex = serializedHex(value)
    do throws(DeserializationError) {
        let bytes = [UInt8](hexString: hex)
        let float = try MsgPackDeserializer().deserialize(Float.self, from: bytes.span.bytes)
        let double = try MsgPackDeserializer().deserialize(Double.self, from: bytes.span.bytes)
        print("\(value) -> \(hex) -> Float \(float), Double \(double)")
    } catch {
        print("\(hex): deserialization failed: \(error)")
    }
}

func roundTrip(_ value: Double) {
    let hex = serializedHex(value)
    do throws(DeserializationError) {
        let bytes = [UInt8](hexString: hex)
        let double = try MsgPackDeserializer().deserialize(Double.self, from: bytes.span.bytes)
        let float = try MsgPackDeserializer().deserialize(Float.self, from: bytes.span.bytes)
        print("\(value) -> \(hex) -> Double \(double), Float \(float)")
    } catch {
        print("\(hex): deserialization failed: \(error)")
    }
}

func roundTrip(_ value: Float16) {
    let hex = serializedHex(value)
    do throws(DeserializationError) {
        let float16 = try MsgPackDeserializer().deserialize(Float16.self, from: [UInt8](hexString: hex).span.bytes)
        print("Float16 \(Float(value)) -> \(hex) -> Float16 \(Float(float16))")
    } catch {
        print("\(hex): deserialization failed: \(error)")
    }
}

/// Round-trips `string` and prints the first bytes of the output, which hold the format and the length.
func roundTrip(_ string: String, options: MsgPackSerializer.OutputOption = [.str8FormatSupport]) {
    let bytes: [UInt8]
    do throws(SerializationError) {
        bytes = try MsgPackSerializer(options: options).serialize(string) { span in span.withUnsafeBytes { Array($0) } }
    } catch {
        print("string of \(string.utf8.count) bytes: serialization failed: \(error)")
        return
    }
    let head = hexString(Array(bytes.prefix(bytes.count > 16 ? 5 : bytes.count)))
    do throws(DeserializationError) {
        let deserialized = try MsgPackDeserializer().deserialize(String.self, from: bytes.span.bytes)
        let shown = deserialized.utf8.count > 16 ? "\(deserialized.utf8.count) bytes" : deserialized
        print("string of \(string.utf8.count) bytes -> \(head)\(bytes.count > 16 ? "..." : "") -> \(shown)")
    } catch {
        print("\(head)...: deserialization failed: \(error)")
    }
}

func roundTrip(_ dictionary: [String: Int8]) {
    let hex = serializedHex(dictionary)
    do throws(DeserializationError) {
        let deserialized = try MsgPackDeserializer().deserialize(
            [String: Int8].self, from: [UInt8](hexString: hex).span.bytes)
        print("\(hex) -> equal: \(deserialized == dictionary)")
    } catch {
        print("\(hex): deserialization failed: \(error)")
    }
}

@CommonSerializable
@CommonDeserializable
struct Image {
    let name: String
    @SerializeBy(.bytes)
    let pixels: [UInt8]
}

func roundTrip(_ image: Image, options: MsgPackSerializer.OutputOption = [.str8FormatSupport]) {
    let bytes: [UInt8]
    do throws(SerializationError) {
        bytes = try MsgPackSerializer(options: options).serialize(image) { span in span.withUnsafeBytes { Array($0) } }
    } catch {
        print("\(image.name): serialization failed: \(error)")
        return
    }
    let hex = hexString(bytes)
    let shown = hex.utf8.count > 52 ? String(hex.prefix(52)) + "..." : hex
    do throws(DeserializationError) {
        let deserialized = try MsgPackDeserializer().deserialize(Image.self, from: bytes.span.bytes)
        print("\(image.name) -> \(shown) -> \(deserialized.pixels.count) bytes, equal: \(deserialized.pixels == image.pixels)")
    } catch {
        print("\(shown): deserialization failed: \(error)")
    }
}

/// Serializes its bytes without giving their number, so the serializer holds them until the end.
struct Countless: CommonSerializable {
    let bytes: [UInt8]

    func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeBytes(bytes)
    }
}

/// Round-trips `value` and prints the start of the output and whether the result is equal.
func roundTrip<T: CommonSerializable & CommonDeserializable & Equatable>(_ label: String, _ value: T) {
    let hex = serializedHex(value)
    let shown = hex.utf8.count > 52 ? String(hex.prefix(52)) + "..." : hex
    do throws(DeserializationError) {
        let deserialized = try MsgPackDeserializer().deserialize(T.self, from: [UInt8](hexString: hex).span.bytes)
        print("\(label) -> \(shown) -> equal: \(deserialized == value)")
    } catch {
        print("\(label): deserialization failed: \(error)")
    }
}

/// Serializes its elements without giving their number, so the serializer inserts the header at the end.
struct Uncounted: CommonSerializable {
    let elements: [Int8]

    func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        var array = try serializer.beginArray(elementCount: nil)
        for element in elements {
            try array.serialize(element)
        }
        try array.finish()
    }
}

@CommonSerializable
@CommonDeserializable
struct Settings: Equatable {
    var a: Int8 = 0
    var b: Int8 = 1
    var c: Int8 = 2
    var d: Int8 = 3
    var e: Int8 = 4
    var f: Int8 = 5
    var g: Int8 = 6
    var h: Int8 = 7
    var i: Int8 = 8
    var j: Int8 = 9
    var k: Int8 = 10
    var l: Int8 = 11
    var m: Int8 = 12
    var n: Int8 = 13
    var o: Int8 = 14
    var p: Int8 = 15
}

/// Serializes its pairs without giving their number, so the serializer inserts the header at the end.
struct UncountedMap: CommonSerializable {
    let pairs: [(String, Int8)]

    func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        var map = try serializer.beginDictionary(pairCount: nil)
        for (key, value) in pairs {
            try map.serialize(key: key, value: value)
        }
        try map.finish()
    }
}

/// An extension type of the app, like swift-msgpack's `MsgPackCodable`.
struct Opacity: Equatable, MsgPackExtensionCodable {
    let alpha: UInt8

    static var extensionType: Int8 { 1 }

    init(alpha: UInt8) { self.alpha = alpha }

    func extensionData() throws(SerializationError) -> [UInt8] { [alpha] }

    init(extensionData: [UInt8]) throws(DeserializationError) {
        guard extensionData.count == 1 else { throw .dataCorrupted(message: "Opacity is 1 byte") }
        alpha = extensionData[0]
    }
}

/// Extensions inside a type that knows nothing about MessagePack.
@CommonSerializable
@CommonDeserializable
struct Layer: Equatable {
    let name: String
    let opacity: Opacity
    let history: [Opacity]
    let mask: Opacity?
}

/// An envelope whose payload is read once its kind is known.
@CommonSerializable
@CommonDeserializable
struct Envelope: Equatable {
    let kind: String
    let payload: MsgPackRawValue
}

func openEnvelope(_ bytes: [UInt8]) {
    do throws(DeserializationError) {
        let envelope = try MsgPackDeserializer().deserialize(Envelope.self, from: bytes.span.bytes)
        switch envelope.kind {
        case "point":
            let point = try MsgPackDeserializer().deserialize(Point.self, from: envelope.payload.bytes.span.bytes)
            print("envelope of point -> x: \(point.x), y: \(point.y), name: \(point.name)")
        default:
            print("envelope of \(envelope.kind) -> \(hexString(envelope.payload.bytes))")
        }
    } catch {
        print("envelope: deserialization failed: \(error)")
    }
}

func run() {
    roundTrip(Point(x: 1, y: -2, name: "origin"))
    // Fields in another order, with an unknown field {"z": {"w": "?"}} that is skipped.
    deserializePoint(from: [
        0x84, 0xA4, 0x6E, 0x61, 0x6D, 0x65, 0xA1, 0x70, 0xA1, 0x7A, 0x81, 0xA1, 0x77, 0xA1, 0x3F,
        0xA1, 0x79, 0x03, 0xA1, 0x78, 0x7F,
    ])
    // Unknown fields {"t": <Timestamp ext>, "m": {1: "a"}} are skipped byte by byte.
    deserializePoint(from: [UInt8](hexString: "85a17801a17902a46e616d65a170a174d6ff62b2d940a16d8101a161"))
    // The pair {1: "one"}, whose key isn't a string, is skipped.
    deserializePoint(from: [UInt8](hexString: "8401a36f6e65a17801a17902a46e616d65a170"))

    roundTrip(Int8(0))
    roundTrip(Int8(127))
    roundTrip(Int8(-32))
    roundTrip(Int8(-33))
    roundTrip(UInt8(0x80))
    roundTrip(Int16(-0x4B6B))
    roundTrip(UInt32(0x4B6B34))
    roundTrip(Int64.min)
    roundTrip(UInt64.max)
    roundTrip(Int128(Int64.min))
    roundTrip(UInt128(UInt64.max))
    // Doesn't fit in 64 bits: invalidValue.
    roundTrip(UInt128(UInt64.max) + 1)

    roundTrip(true)
    roundTrip(false)
    roundTrip(Int8?.none)
    roundTrip(Int8?(5))
    deserializeOptions(from: serializedHex(Options(enabled: true, limit: nil)))
    deserializeOptions(from: serializedHex(Options(enabled: false, limit: -1)))
    // The optional field is missing: nil.
    deserializeOptions(from: "81a7656e61626c6564c3")

    roundTrip(Float(3.14))
    roundTrip(Double(2.34))
    // Too large for Float: infinity, like swift-msgpack.
    roundTrip(Double.greatestFiniteMagnitude)
    roundTrip(-Double.infinity)
    roundTrip(Float.nan)
    roundTrip(Float16(1.5))

    roundTrip(String(repeating: "a", count: 32))
    roundTrip(String(repeating: "a", count: 300))
    roundTrip(String(repeating: "a", count: 70000))
    // Without str8FormatSupport, str 16 instead of str 8.
    roundTrip(String(repeating: "a", count: 32), options: [])
    roundTrip("👨\u{200D}👩\u{200D}👧")
    roundTrip("e\u{0301}")
    roundTrip([String(repeating: "k", count: 40): 1])

    roundTrip(Image(name: "small", pixels: [1, 2, 3]))
    // Without str8FormatSupport, binary data is written in the str formats.
    roundTrip(Image(name: "small", pixels: [1, 2, 3]), options: [])
    roundTrip(Image(name: "large", pixels: [UInt8](repeating: 0xFF, count: 300)))
    print("bytes without a count -> \(serializedHex(Countless(bytes: [0xCA, 0xFE])))")

    roundTrip("[Int8]", [Int8]([1, -1, 127]))
    roundTrip("[[UInt8]]", [[UInt8]]([[0x12, 0x34], [], [0x56]]))
    roundTrip("[String] x 16", [String](repeating: "a", count: 16))
    roundTrip("[Point]", [Point(x: 1, y: 2, name: "a"), Point(x: -3, y: 4, name: "b")])
    roundTrip("[Int8?]", [Int8?]([nil, 1]))
    print("array without a count -> \(serializedHex(Uncounted(elements: [1, 2, 3])))")

    roundTrip("struct with 16 fields", Settings())
    var dictionary: [String: Int8] = [:]
    for index in 0 ..< 16 {
        dictionary["key\(index)"] = Int8(index)
    }
    roundTrip("[String: Int8] x 16", dictionary)
    roundTrip("[String: [String]]", ["empty_array": [], "letters": ["a", "b"]])
    roundTrip("integer keys", Lookup(codes: [-1: "minus one"], links: [:]))
    roundTrip("struct keys", Lookup(codes: [:], links: [Tagged(tag: "from"): Tagged(tag: "to")]))
    // Integer keys written as strings, as swift-msgpack writes the keys of [Int: V]: {"-1": "minus one"}
    do throws(DeserializationError) {
        let hex = "81a22d31a96d696e7573206f6e65"
        let codes = try MsgPackDeserializer().deserialize([Int8: String].self, from: [UInt8](hexString: hex).span.bytes)
        print("\(hex) -> [Int8: String] with -1: \(codes[-1] ?? "missing")")
    } catch {
        print("integer keys as strings: deserialization failed: \(error)")
    }
    print("map without a count -> \(serializedHex(UncountedMap(pairs: [("x", 1), ("y", 2)])))")

    // Values whose types aren't known in advance.
    let value: MsgPackValue = [
        "name": "p", 1: [1.5, .float(2.5), nil], .binary([0xCA, 0xFE]): [["nested": true]: .uint(.max)],
    ]
    roundTrip("MsgPackValue", value)
    deserializeValue(from: "9281a3746167a47461673181a3746167a474616732")
    deserializeValue(from: "82cb400921fb54442eeaa27069c4036b657934")
    deserializeValue(from: "92d40102c700ff")

    // Extension types, written as extensions inside a @CommonSerializable struct.
    roundTrip("extensions", Layer(name: "a", opacity: Opacity(alpha: 0x3D), history: [Opacity(alpha: 1)], mask: nil))
    roundTrip("MsgPackExtension", MsgPackExtension(type: -1, data: [UInt8](repeating: 0, count: 12)))

    // Raw values: a payload read later, and one written as it is.
    do throws(SerializationError) {
        let payload = try MsgPackSerializer().serialize(Point(x: 1, y: 2, name: "p")) { span in
            span.withUnsafeBytes { Array($0) }
        }
        openEnvelope(
            try MsgPackSerializer().serialize(Envelope(kind: "point", payload: MsgPackRawValue(payload))) { span in
                span.withUnsafeBytes { Array($0) }
            })
        openEnvelope(
            try MsgPackSerializer().serialize(Envelope(kind: "other", payload: MsgPackRawValue([0x92, 0xC3, 0xC2]))) {
                span in span.withUnsafeBytes { Array($0) }
            })
        _ = try MsgPackSerializer().serialize(MsgPackRawValue([0xC3, 0xC3])) { span in span.byteCount }
    } catch {
        print("raw value -> \(error)")
    }

    // Errors say where they occurred.
    do throws(DeserializationError) {
        // [{"x": 1, "y": 2, "name": "a"}, {"x": "1", ...}]
        let hex = "9283a17801a17902a46e616d65a161" + "83a178a131a17902a46e616d65a162"
        _ = try MsgPackDeserializer().deserialize([Point].self, from: [UInt8](hexString: hex).span.bytes)
    } catch {
        print("deserialization error at \(describe(error.structurePath)): \(error)")
    }
    do throws(SerializationError) {
        _ = try MsgPackSerializer().serialize(["big": [Int128(1), Int128.max]]) { span in span.byteCount }
    } catch {
        print("serialization error at \(describe(error.structurePath)): \(error)")
    }
    deserializeDeeplyNested()
    useDates()
    useTimestamps()
    useEnums()
}

/// `Date` is Foundation's on the host, and the copy in EmbeddedDate in Embedded Swift.
func useDates() {
    let epoch = Date(timeIntervalSince1970: 0)
    print("date: 1970 since 2001 -> \(epoch.timeIntervalSinceReferenceDate)")
    let later = epoch + 90
    print("date: +90 -> \(later.timeIntervalSince1970), <: \(epoch < later), >=: \(later >= epoch), ==: \(epoch == later - 90)")
    print("date: distance -> \(epoch.distance(to: later))")
    // 1 January 2026, to check that the current time is read.
    print("date: now is after 2026 -> \(Date.now.timeIntervalSince1970 > 1_767_225_600)")
}

/// Timestamps in the 32, 64 and 96-bit formats, and converted from and to `Date`.
func useTimestamps() {
    roundTrip("timestamp 32", MsgPackTimestamp(seconds: 1_655_888_192, nanoseconds: 0))
    roundTrip("timestamp 64", MsgPackTimestamp(seconds: 1_655_888_192, nanoseconds: 999_999_999))
    roundTrip("timestamp 96", MsgPackTimestamp(seconds: -1, nanoseconds: 500_000_000))
    let date = Date(timeIntervalSince1970: 1_655_888_192.5)
    let timestamp = MsgPackTimestamp(date)
    print("timestamp of date -> \(timestamp.seconds) s \(timestamp.nanoseconds) ns, back: \(timestamp.date == date)")
    roundTrip("timestamp now", MsgPackTimestamp(Date.now))
}

@CommonSerializable
@CommonDeserializable
enum Shape: Equatable {
    case point
    case circle(radius: Double)
    case rectangle(Int, Int)
}

/// A raw-value enum adopts the protocols without the macros, so it's written as its raw value.
enum Level: String, CommonSerializable, CommonDeserializable {
    case low
    case high
}

/// With the macros, a raw-value enum is written as its raw value too.
@CommonSerializable
@CommonDeserializable
enum Priority: Int, Equatable {
    case normal = 1
    case urgent = 2
}

@CommonSerializable
@CommonDeserializable
struct Drawing: Equatable {
    let shapes: [Shape]
    let level: Level
}

func useEnums() {
    roundTrip("enum case", Shape.point)
    roundTrip("enum case with a label", Shape.circle(radius: 1.5))
    roundTrip("enum case without labels", Shape.rectangle(2, 3))
    roundTrip("raw-value enum", Level.high)
    roundTrip("raw-value enum with the macros", Priority.urgent)
    roundTrip("enums in a struct", Drawing(shapes: [.point, .rectangle(4, 5)], level: .low))
}

/// Reads arrays nested as deep as the default maximum allows, and one level deeper.
func deserializeDeeplyNested() {
    func nested(_ levels: Int) -> [UInt8] {
        var bytes = [UInt8](repeating: 0x91, count: levels - 1)
        bytes.append(0x90)
        return bytes
    }
    do throws(DeserializationError) {
        var value = try MsgPackDeserializer().deserialize(MsgPackValue.self, from: nested(256).span.bytes)
        var levels = 1
        while case .array(let elements) = value, let first = elements.first {
            levels += 1
            value = first
        }
        print("256 nested arrays as MsgPackValue -> \(levels) levels")
        // {"x": 1, "y": 2, "name": "p", "z": <255 nested arrays>}: "z" is skipped.
        var bytes = [UInt8](hexString: "84a17801a17902a46e616d65a170a17a")
        bytes.append(contentsOf: nested(255))
        let point = try MsgPackDeserializer().deserialize(Point.self, from: bytes.span.bytes)
        print("Point with 255 nested arrays skipped -> x: \(point.x), y: \(point.y), name: \(point.name)")
    } catch {
        print("nested arrays: deserialization failed: \(error)")
    }
    do throws(DeserializationError) {
        _ = try MsgPackDeserializer().deserialize(MsgPackValue.self, from: nested(257).span.bytes)
        print("257 nested arrays: no error")
    } catch {
        print("257 nested arrays -> \(error.kind) at depth \(error.structurePath?.components.count ?? -1)")
    }
}

func describe(_ path: StructurePath?) -> String {
    guard let path else { return "(no path)" }
    return path.description
}

func deserializeValue(from hex: String) {
    do throws(DeserializationError) {
        let value = try MsgPackDeserializer().deserialize(MsgPackValue.self, from: [UInt8](hexString: hex).span.bytes)
        print("\(hex) -> \(describe(value))")
    } catch {
        print("\(hex): deserialization failed: \(error)")
    }
}

/// Embedded Swift has no reflection, so the cases are described by hand. Map pairs are sorted to make the output stable.
func describe(_ value: MsgPackValue) -> String {
    switch value {
    case .nil: return "nil"
    case .bool(let value): return "\(value)"
    case .int(let value): return "\(value)"
    case .uint(let value): return "\(value)"
    case .float(let value): return "\(value)"
    case .double(let value): return "\(value)"
    case .string(let value): return "\"\(value)\""
    case .binary(let value): return "bin(\(hexString(value)))"
    case .array(let value):
        var parts: [String] = []
        for element in value { parts.append(describe(element)) }
        return "[" + join(parts) + "]"
    case .map(let value):
        var parts: [String] = []
        for (key, value) in value { parts.append(describe(key) + ": " + describe(value)) }
        parts.sort()
        return "{" + join(parts) + "}"
    case .extension(let value): return "ext(\(value.type), \(hexString(value.data)))"
    }
}

func join(_ parts: [String]) -> String {
    var result = ""
    for part in parts {
        if !result.isEmpty { result += ", " }
        result += part
    }
    return result
}

run()
