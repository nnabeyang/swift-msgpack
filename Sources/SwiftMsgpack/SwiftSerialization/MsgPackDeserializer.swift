#if MSGPACK_SERIALIZATION
import Serialization

/// Deserializes values from MessagePack.
///
/// Only nil, booleans, integers, floating-point numbers, strings, binary data, arrays and maps are supported so far.
/// A value of any of these types can be read without knowing its type with `MsgPackValue`.
///
/// Arrays and maps, including structs, can be nested at most `maximumDepth` levels deep. Deeper input throws
/// `dataCorrupted` instead of overflowing the stack, which reading nested values recursively would do. Values that
/// aren't read, such as unknown fields, count too, so that the same input is accepted whether a value is read or
/// skipped, although skipping takes no stack.
public struct MsgPackDeserializer {
    /// The deepest nesting of arrays and maps that can be read. A value that isn't an array or a map is at depth 0.
    public let maximumDepth: Int

    /// Creates a deserializer that reads arrays and maps nested at most `maximumDepth` levels deep.
    ///
    /// The default, 256, is lower than the 512 of swift-serialization's JSON so that reading `MsgPackValue`, which
    /// takes stack for each level, fits in the default stack of WebAssembly. Lower it where the stack is smaller, such
    /// as on a microcontroller; raise it only where the stack is known to be large enough.
    public init(maximumDepth: Int = 256) {
        precondition(maximumDepth >= 0, "maximumDepth must not be negative")
        self.maximumDepth = maximumDepth
    }

    /// Deserializes a value of `type` from `bytes`, which must hold exactly one value.
    @inlinable
    public func deserialize<T: CommonDeserializable>(_ type: T.Type, from bytes: RawSpan) throws(DeserializationError) -> T {
        try _deserialize(from: bytes) { deserializer throws(DeserializationError) in
            try deserializer.deserialize(type)
        }
    }

    @usableFromInline
    func _deserialize<T>(
        from bytes: RawSpan,
        _ body: (consuming MsgPackScanningDeserializer) throws(DeserializationError) -> T
    ) throws(DeserializationError) -> T {
        var state = ReadState(maximumDepth: maximumDepth)
        let result: T
        do throws(DeserializationError) {
            result = try body(MsgPackScanningDeserializer(bytes: bytes, state: MutableRef(&state)))
        } catch {
            // An error leaves the path where it was thrown, since the containers it went through didn't finish.
            throw error.settingStructurePathIfAbsent(StructurePath(state.path, in: bytes))
        }
        guard state.offset == bytes.byteCount else {
            throw .dataCorrupted(at: StructurePath([]), message: "Unexpected bytes after the value at offset \(state.offset)")
        }
        return result
    }
}

public struct MsgPackScanningDeserializer: CommonDeserializer, ~Copyable, ~Escapable {
    public typealias StructDeserializer = MsgPackMapDeserializer
    public typealias DictionaryDeserializer = MsgPackMapDeserializer
    public typealias ArrayDeserializer = MsgPackArrayDeserializer
    public typealias FieldDeserializer = MsgPackFieldDeserializer

    /// The whole input. Offsets, including those in the path, count from its start.
    let bytes: RawSpan
    var state: MutableRef<ReadState>
    /// Whether the value is a map key. A key read as an integer may also be a string of decimal digits, as
    /// `MsgPackEncoder` writes the keys of `[Int: V]`.
    let readsKey: Bool

    @_lifetime(copy bytes, copy state)
    init(bytes: RawSpan, state: consuming MutableRef<ReadState>, readsKey: Bool = false) {
        self.bytes = bytes
        self.state = state
        self.readsKey = readsKey
    }

    public var structurePath: StructurePath {
        StructurePath(state.value.path, in: bytes)
    }

    /// Removes the path components of the values inside a container, leaving the first `depth`.
    mutating func truncatePath(to depth: Int) {
        state.value.path.truncate(to: depth)
    }

    /// A deserializer for the value at the current position that shares the read position with `self`.
    @_lifetime(&self)
    mutating func reborrowed(readsKey: Bool = false) -> MsgPackScanningDeserializer {
        MsgPackScanningDeserializer(bytes: bytes, state: MutableRef(&state.value), readsKey: readsKey)
    }

    public consuming func deserialize(_: String.Type) throws(DeserializationError) -> String {
        String(copying: try readString(expected: "String"))
    }

    @_lifetime(copy self)
    public consuming func deserializeString<V: DeserializationStringVisitor & ~Copyable & ~Escapable>(
        _ visitor: borrowing V
    ) throws(DeserializationError) -> V.DeserializedValue {
        let span = try readString(expected: "String")
        return try visitor.visitBorrowedUTF8Bytes(span)
    }

    @_lifetime(copy self)
    public consuming func beginStruct() throws(DeserializationError) -> MsgPackMapDeserializer {
        try beginMap(expected: "struct")
    }

    @_lifetime(copy self)
    public consuming func beginDictionary() throws(DeserializationError) -> MsgPackMapDeserializer {
        try beginMap(expected: "dictionary")
    }

    // Inlined, as are `nextElement()`, `finish()` and `deserialize(Double.self)`, since a call for each of these took
    // a third of the time of reading an array of small arrays of numbers in wasm. What they rarely do, skipping
    // elements that weren't read, is out of line and goes through a deserializer of its own: passing `inner` itself
    // kept the array deserializer in memory, which cost another third.
    @inline(__always)
    @_lifetime(copy self)
    public consuming func beginArray() throws(DeserializationError) -> MsgPackArrayDeserializer {
        let byte = try readByte()
        guard 0x90 ... 0x9F ~= byte || byte == 0xDC || byte == 0xDD else {
            throw Self.error(for: byte, expected: "array")
        }
        let count = try readLength(byte)
        try enterContainer()
        return MsgPackArrayDeserializer(wrapping: self, count: count)
    }

    @_lifetime(copy self)
    private consuming func beginMap(expected: String) throws(DeserializationError) -> MsgPackMapDeserializer {
        let byte = try readByte()
        guard 0x80 ... 0x8F ~= byte || byte == 0xDE || byte == 0xDF else {
            throw Self.error(for: byte, expected: expected)
        }
        let count = try readLength(byte)
        try enterContainer()
        return MsgPackMapDeserializer(wrapping: self, count: count)
    }

    /// Goes one level deeper, into an array or a map, throwing if that's deeper than the maximum.
    private mutating func enterContainer() throws(DeserializationError) {
        try Self.checkDepth(state.value.depth + 1, maximum: state.value.maximumDepth)
        state.value.depth += 1
    }

    private static func checkDepth(_ depth: Int, maximum: Int) throws(DeserializationError) {
        guard depth <= maximum else {
            throw tooDeep(maximum)
        }
    }

    @inline(never)
    private static func tooDeep(_ maximum: Int) -> DeserializationError {
        .dataCorrupted(message: "Arrays and maps nested deeper than \(maximum) levels")
    }

    /// Skips the value at the current position byte by byte, without deserializing it. Any format can be skipped,
    /// including extension types and maps whose keys aren't strings.
    public consuming func skip() throws(DeserializationError) {
        try skipValue()
    }

    /// Skips a value without recursion, so even values nested as deep as allowed use no stack. The arrays and maps
    /// inside it still count against the maximum depth, so that skipping and reading accept the same input.
    mutating func skipValue() throws(DeserializationError) {
        try skipValues(1)
    }

    /// Skips `count` values in a row, such as the pairs of a map that weren't read, as `skipValue()` does each.
    ///
    /// The position is kept in a local variable rather than in the shared state, and a value that isn't an array or a
    /// map is skipped without the stack of `skipContainer(_:at:)`: going through the state and the stack for each value
    /// took most of the time of skipping the pairs of a map. Not inlined, which kept the loops that read arrays of
    /// numbers in wasm a tenth faster.
    @inline(never)
    mutating func skipValues(_ count: Int) throws(DeserializationError) {
        var offset = state.value.offset
        var left = count
        while left > 0 {
            left -= 1
            let byte = try Self.load(UInt8.self, from: bytes, at: offset)
            offset += 1
            switch byte {
            case 0x00 ... 0x7F, 0xE0 ... 0xFF, 0xC0, 0xC2, 0xC3:
                break
            case 0xA0 ... 0xBF:
                offset = try Self.advance(Int(byte & 0x1F), in: bytes, from: offset)
            case 0xCC ... 0xD3:
                // uint 8/16/32/64 and int 8/16/32/64: 1, 2, 4 or 8 bytes.
                offset = try Self.advance(1 << Int((byte - 0xCC) & 0x03), in: bytes, from: offset)
            case 0xCA:
                offset = try Self.advance(4, in: bytes, from: offset)
            case 0xCB:
                offset = try Self.advance(8, in: bytes, from: offset)
            case 0xD4 ... 0xD8:
                // fixext 1/2/4/8/16: the type and 1, 2, 4, 8 or 16 bytes of data.
                offset = try Self.advance(1 + 1 << Int(byte - 0xD4), in: bytes, from: offset)
            case 0xD9, 0xC4, 0xC7:
                // str 8, bin 8 and ext 8, whose length is a byte; ext also has its type.
                let length = Int(try Self.load(UInt8.self, from: bytes, at: offset))
                offset = try Self.advance(length + (byte == 0xC7 ? 1 : 0), in: bytes, from: offset + 1)
            case 0xC1:
                throw Self.error(for: byte, expected: "a value")
            default:
                offset = try skipContainer(byte, at: offset)
            }
        }
        state.value.offset = offset
    }

    /// Skips the value whose first byte, `byte`, is at `offset - 1`: an array, a map, or a string, binary data or an
    /// extension with a length of 2 or 4 bytes. Returns where it ends. Out of line, so that `skipValues(_:)` stays small.
    @inline(never)
    private mutating func skipContainer(_ byte: UInt8, at start: Int) throws(DeserializationError) -> Int {
        state.value.offset = start
        let depth = state.value.depth
        let maximumDepth = state.value.maximumDepth
        // The arrays and maps being skipped that are still open, and the number of values left in each: `left` for the
        // innermost, `outer` for the others, innermost last.
        var open = 0
        var left = 0
        var outer: [Int] = []
        var byte = byte
        while true {
            switch byte {
            case 0x80 ... 0x8F, 0xDE, 0xDF:
                // Each pair takes at least two bytes, which also keeps `count * 2` from overflowing.
                let count = try readLength(byte)
                guard count <= (bytes.byteCount - state.value.offset) / 2 else {
                    throw .valueNotFound(expected: "\(count) pairs", message: "Unexpected end of data")
                }
                try Self.checkDepth(depth + open + 1, maximum: maximumDepth)
                if count > 0 {
                    if open > 0 {
                        outer.append(left)
                    }
                    open += 1
                    left = count * 2
                }
            case 0x90 ... 0x9F, 0xDC, 0xDD:
                let count = try readLength(byte)
                try Self.checkDepth(depth + open + 1, maximum: maximumDepth)
                if count > 0 {
                    if open > 0 {
                        outer.append(left)
                    }
                    open += 1
                    left = count
                }
            case 0xA0 ... 0xBF, 0xD9 ... 0xDB, 0xC4 ... 0xC6:
                _ = try readBytes(try readLength(byte))
            case 0xCC ... 0xD3:
                // uint 8/16/32/64 and int 8/16/32/64: 1, 2, 4 or 8 bytes.
                _ = try readBytes(1 << Int((byte - 0xCC) & 0x03))
            case 0xCA:
                _ = try readBytes(4)
            case 0xCB:
                _ = try readBytes(8)
            case 0xD4 ... 0xD8:
                // fixext 1/2/4/8/16: the type and 1, 2, 4, 8 or 16 bytes of data.
                _ = try readBytes(1 + 1 << Int(byte - 0xD4))
            case 0xC7 ... 0xC9:
                // ext 8/16/32: the length, the type and the data.
                let length = try readLength(byte)
                _ = try readBytes(1 + length)
            case 0x00 ... 0x7F, 0xE0 ... 0xFF, 0xC0, 0xC2, 0xC3:
                break
            default:
                // Only 0xC1, which is never used.
                throw Self.error(for: byte, expected: "a value")
            }
            // Close the arrays and maps whose last value this was.
            while open > 0, left == 0 {
                open -= 1
                if open > 0 {
                    left = outer.removeLast()
                }
            }
            guard open > 0 else {
                return state.value.offset
            }
            left -= 1
            byte = try readByte()
        }
    }

    /// The `T` at `offset` of `bytes`, most significant byte first.
    @inline(__always)
    private static func load<T: FixedWidthInteger & BitwiseCopyable>(
        _: T.Type, from bytes: RawSpan, at offset: Int
    ) throws(DeserializationError) -> T {
        guard MemoryLayout<T>.size <= bytes.byteCount - offset else {
            throw MemoryLayout<T>.size == 1 ? endOfData() : endOfData(MemoryLayout<T>.size)
        }
        return T(bigEndian: bytes.unsafeLoadUnaligned(fromUncheckedByteOffset: offset, as: T.self))
    }

    /// `offset` moved past `count` bytes of `bytes`.
    @inline(__always)
    private static func advance(_ count: Int, in bytes: RawSpan, from offset: Int) throws(DeserializationError) -> Int {
        guard count <= bytes.byteCount - offset else {
            throw endOfData(count)
        }
        return offset + count
    }

    /// Skips a value that a container handed out a deserializer for but that wasn't deserialized: out of line, since
    /// it's rare and `skipValue()` is large, so that moving to the next element or pair stays small enough to inline.
    @inline(never)
    mutating func skipUnreadValue() throws(DeserializationError) {
        try skipValue()
    }

    public var supportsDeserializeAny: Bool { true }

    /// Reads a value of whatever type the input holds and passes it to `visitor`.
    ///
    /// Integers in a signed format (positive and negative fixint, int 8/16/32/64) go to `visit(_: Int64)`, and those in
    /// an unsigned format (uint 8/16/32/64) to `visit(_: UInt64)`. float 32 goes to `visit(_: Float)` and float 64 to
    /// `visit(_: Double)`. Strings go to `visitBorrowedUTF8Bytes(_:)` and binary data to `visitBorrowedBytes(_:)`.
    /// Extension types throw `unsupportedType`, since a visitor has no way to take one. (`MsgPackValue` reads them
    /// through `deserialize(_:)` instead.)
    @_lifetime(copy self)
    public consuming func deserializeAny<V: CommonDeserializationVisitor>(
        _ visitor: V
    ) throws(DeserializationError) -> V.DeserializedValue {
        let byte = try peekByte()
        switch byte {
        case 0x80 ... 0x8F, 0xDE, 0xDF:
            var map = try beginDictionary()
            let result = try visitor.visit(deserializer: &map)
            try map.finish()
            return result
        case 0x90 ... 0x9F, 0xDC, 0xDD:
            var array = try beginArray()
            let result = try visitor.visit(deserializer: &array)
            try array.finish()
            return result
        case 0xA0 ... 0xBF, 0xD9 ... 0xDB:
            return try deserializeString(visitor)
        case 0xC4 ... 0xC6:
            return try deserializeBytes(visitor)
        case 0xC7 ... 0xC9, 0xD4 ... 0xD8:
            throw .unsupportedType("extension")
        default:
            break
        }
        state.value.offset += 1
        switch byte {
        case 0x00 ... 0x7F:
            return try visitor.visit(Int64(byte))
        case 0xE0 ... 0xFF:
            return try visitor.visit(Int64(Int8(bitPattern: byte)))
        case 0xC0:
            return try visitor.visitNone()
        case 0xC2:
            return try visitor.visit(false)
        case 0xC3:
            return try visitor.visit(true)
        case 0xCA:
            return try visitor.visit(Float(bitPattern: try readBigEndian(UInt32.self)))
        case 0xCB:
            return try visitor.visit(Double(bitPattern: try readBigEndian(UInt64.self)))
        case 0xCC:
            return try visitor.visit(UInt64(try readBigEndian(UInt8.self)))
        case 0xCD:
            return try visitor.visit(UInt64(try readBigEndian(UInt16.self)))
        case 0xCE:
            return try visitor.visit(UInt64(try readBigEndian(UInt32.self)))
        case 0xCF:
            return try visitor.visit(try readBigEndian(UInt64.self))
        case 0xD0:
            return try visitor.visit(Int64(try readBigEndian(Int8.self)))
        case 0xD1:
            return try visitor.visit(Int64(try readBigEndian(Int16.self)))
        case 0xD2:
            return try visitor.visit(Int64(try readBigEndian(Int32.self)))
        case 0xD3:
            return try visitor.visit(try readBigEndian(Int64.self))
        default:
            // Only 0xC1, which is never used.
            throw Self.error(for: byte, expected: "a value")
        }
    }

    /// Moves past a nil and returns `true`, or returns `false` without moving if the value isn't nil.
    @_lifetime(self: copy self)
    public mutating func deserializeNil() throws(DeserializationError) -> Bool {
        guard try peekByte() == 0xC0 else {
            return false
        }
        state.value.offset += 1
        return true
    }

    public consuming func deserialize(_: Bool.Type) throws(DeserializationError) -> Bool {
        let byte = try readByte()
        switch byte {
        case 0xC2: return false
        case 0xC3: return true
        default: throw Self.error(for: byte, expected: "Bool")
        }
    }

    public consuming func deserialize(_: Int.Type) throws(DeserializationError) -> Int {
        try deserializeInteger(Int.self, typeName: "Int")
    }

    public consuming func deserialize(_: Int8.Type) throws(DeserializationError) -> Int8 {
        try deserializeInteger(Int8.self, typeName: "Int8")
    }

    public consuming func deserialize(_: Int16.Type) throws(DeserializationError) -> Int16 {
        try deserializeInteger(Int16.self, typeName: "Int16")
    }

    public consuming func deserialize(_: Int32.Type) throws(DeserializationError) -> Int32 {
        try deserializeInteger(Int32.self, typeName: "Int32")
    }

    public consuming func deserialize(_: Int64.Type) throws(DeserializationError) -> Int64 {
        try deserializeInteger(Int64.self, typeName: "Int64")
    }

    public consuming func deserialize(_: UInt.Type) throws(DeserializationError) -> UInt {
        try deserializeInteger(UInt.self, typeName: "UInt")
    }

    public consuming func deserialize(_: UInt8.Type) throws(DeserializationError) -> UInt8 {
        try deserializeInteger(UInt8.self, typeName: "UInt8")
    }

    public consuming func deserialize(_: UInt16.Type) throws(DeserializationError) -> UInt16 {
        try deserializeInteger(UInt16.self, typeName: "UInt16")
    }

    public consuming func deserialize(_: UInt32.Type) throws(DeserializationError) -> UInt32 {
        try deserializeInteger(UInt32.self, typeName: "UInt32")
    }

    public consuming func deserialize(_: UInt64.Type) throws(DeserializationError) -> UInt64 {
        try deserializeInteger(UInt64.self, typeName: "UInt64")
    }

    public consuming func deserialize(_: Int128.Type) throws(DeserializationError) -> Int128 {
        try deserializeInteger(Int128.self, typeName: "Int128")
    }

    public consuming func deserialize(_: UInt128.Type) throws(DeserializationError) -> UInt128 {
        try deserializeInteger(UInt128.self, typeName: "UInt128")
    }

    /// Reads bin 8/16/32, or a string in any format as its UTF-8 bytes, as `MsgPackDecoder` does. The bytes are in the input,
    /// so the visitor gets them with `visitBorrowedBytes(_:)`.
    @_lifetime(copy self)
    public consuming func deserializeBytes<V: DeserializationBytesVisitor & ~Copyable & ~Escapable>(
        _ visitor: borrowing V
    ) throws(DeserializationError) -> V.DeserializedValue {
        let byte = try readByte()
        switch byte {
        case 0xA0 ... 0xBF, 0xD9 ... 0xDB, 0xC4 ... 0xC6:
            return try visitor.visitBorrowedBytes(try readBytes(try readLength(byte)))
        default:
            throw Self.error(for: byte, expected: "bytes")
        }
    }

    /// Reads float 32 or float 64. Like `MsgPackDecoder`, a float 64 that doesn't fit in `Float` becomes infinity.
    public consuming func deserialize(_: Float.Type) throws(DeserializationError) -> Float {
        let byte = try readByte()
        switch byte {
        case 0xCA: return Float(bitPattern: try readBigEndian(UInt32.self))
        case 0xCB: return Float(Double(bitPattern: try readBigEndian(UInt64.self)))
        default: throw Self.error(for: byte, expected: "Float")
        }
    }

    /// Reads float 32 or float 64.
    @inline(__always)
    public consuming func deserialize(_: Double.Type) throws(DeserializationError) -> Double {
        let byte = try readByte()
        switch byte {
        case 0xCA: return Double(Float(bitPattern: try readBigEndian(UInt32.self)))
        case 0xCB: return Double(bitPattern: try readBigEndian(UInt64.self))
        default: throw Self.error(for: byte, expected: "Double")
        }
    }

    /// Reads an integer in any format and converts it to `T`, throwing `dataCorrupted` if it doesn't fit. A map key may
    /// also be a string of decimal digits.
    private consuming func deserializeInteger<T: FixedWidthInteger>(
        _: T.Type,
        typeName: String
    ) throws(DeserializationError) -> T {
        if readsKey, case let byte = try peekByte(), 0xA0 ... 0xBF ~= byte || 0xD9 ... 0xDB ~= byte {
            let text = String(copying: try readString(expected: typeName))
            guard let value = T(text, radix: 10) else {
                throw .dataCorrupted(message: "Key \"\(text)\" is not a \(typeName)")
            }
            return value
        }
        let byte = try readByte()
        let result: T?
        switch byte {
        case 0x00 ... 0x7F:
            result = T(exactly: byte)
        case 0xE0 ... 0xFF:
            result = T(exactly: Int8(bitPattern: byte))
        case 0xCC:
            result = T(exactly: try readBigEndian(UInt8.self))
        case 0xCD:
            result = T(exactly: try readBigEndian(UInt16.self))
        case 0xCE:
            result = T(exactly: try readBigEndian(UInt32.self))
        case 0xCF:
            result = T(exactly: try readBigEndian(UInt64.self))
        case 0xD0:
            result = T(exactly: try readBigEndian(Int8.self))
        case 0xD1:
            result = T(exactly: try readBigEndian(Int16.self))
        case 0xD2:
            result = T(exactly: try readBigEndian(Int32.self))
        case 0xD3:
            result = T(exactly: try readBigEndian(Int64.self))
        default:
            throw Self.error(for: byte, expected: typeName)
        }
        guard let result else {
            throw .dataCorrupted(message: "Number does not fit in \(typeName)")
        }
        return result
    }

    /// Reads an integer of `T`'s width, most significant byte first.
    private mutating func readBigEndian<T: FixedWidthInteger & BitwiseCopyable>(_: T.Type) throws(DeserializationError) -> T {
        let start = state.value.offset
        let count = T.bitWidth / 8
        guard count <= bytes.byteCount - start else {
            throw Self.endOfData(count)
        }
        state.value.offset = start + count
        // One load rather than a shift per byte, which is several times slower in wasm, and no span for the bytes.
        return T(bigEndian: bytes.unsafeLoadUnaligned(fromUncheckedByteOffset: start, as: T.self))
    }

    private mutating func readByte() throws(DeserializationError) -> UInt8 {
        let byte = try peekByte()
        state.value.offset += 1
        return byte
    }

    /// Returns the byte at the current position without moving past it.
    func peekByte() throws(DeserializationError) -> UInt8 {
        let position = state.value.offset
        guard position < bytes.byteCount else {
            throw Self.endOfData()
        }
        return bytes.unsafeLoad(fromUncheckedByteOffset: position, as: UInt8.self)
    }

    /// Reads `count` bytes.
    @_lifetime(copy self)
    mutating func readBytes(_ count: Int) throws(DeserializationError) -> RawSpan {
        let start = state.value.offset
        guard count <= bytes.byteCount - start else {
            throw Self.endOfData(count)
        }
        state.value.offset = start + count
        return bytes.extracting(start ..< (start + count))
    }

    /// Reads `T`, an extension if `T` is `MsgPackExtension`, or the bytes of a value if it's `MsgPackRawValue`: the
    /// counterpart of `MsgPackDirectSerializer.serialize(_:)` for generic `CommonSerializable` values. A `MsgPackValue` that is an
    /// extension is read here too, since `deserializeAny` can't hand one to a visitor.
    ///
    /// Inlinable, so that the caller's module specializes `T.deserialize(from:)` for this deserializer. Otherwise a type
    /// of the app, such as a `@CommonDeserializable` struct, runs its generic code, which calls each method of the
    /// deserializers through a witness table: that took over half the time of reading the fields of a map.
    @inlinable
    public consuming func deserialize<T: CommonDeserializable>(_: T.Type) throws(DeserializationError) -> T {
        if T.self == MsgPackExtension.self || T.self == MsgPackRawValue.self || T.self == MsgPackValue.self {
            return try deserializeCarrier(T.self)
        }
        return try T.deserialize(from: self)
    }

    /// `deserialize(_:)` for the types that carry what only msgpack has.
    @usableFromInline
    consuming func deserializeCarrier<T: CommonDeserializable>(_: T.Type) throws(DeserializationError) -> T {
        if T.self == MsgPackExtension.self {
            // T is MsgPackExtension, so these casts don't change the type.
            return unsafeBitCast(try readExtension(), to: T.self)
        }
        if T.self == MsgPackRawValue.self {
            let start = state.value.offset
            try skipValue()
            let data = bytes.extracting(start ..< state.value.offset).withUnsafeBytes { Array($0) }
            return unsafeBitCast(MsgPackRawValue(data), to: T.self)
        }
        if T.self == MsgPackValue.self, Self.isExtension(try peekByte()) {
            return unsafeBitCast(MsgPackValue.extension(try readExtension()), to: T.self)
        }
        return try T.deserialize(from: self)
    }

    static func isExtension(_ byte: UInt8) -> Bool {
        0xC7 ... 0xC9 ~= byte || 0xD4 ... 0xD8 ~= byte
    }

    /// Reads an extension in any format: fixext 1/2/4/8/16 or ext 8/16/32.
    mutating func readExtension() throws(DeserializationError) -> MsgPackExtension {
        let byte = try readByte()
        let count: Int
        switch byte {
        case 0xD4 ... 0xD8: count = 1 << Int(byte - 0xD4)
        case 0xC7 ... 0xC9: count = try readLength(byte)
        default: throw Self.error(for: byte, expected: "extension")
        }
        let type = Int8(bitPattern: try readByte())
        let data = try readBytes(count).withUnsafeBytes { Array($0) }
        return MsgPackExtension(type: type, data: data)
    }

    /// Reads the length of a string or binary data, or the number of elements of an array, whose first byte is `byte`:
    /// fixstr, str 8/16/32, bin 8/16/32, ext 8/16/32, fixarray, array 16/32, fixmap or map 16/32. For a map it's the
    /// number of pairs; for ext, the length of the data, not counting the type.
    @inline(__always)
    private mutating func readLength(_ byte: UInt8) throws(DeserializationError) -> Int {
        switch byte {
        case 0xA0 ... 0xBF: Int(byte & 0x1F)
        case 0x80 ... 0x8F, 0x90 ... 0x9F: Int(byte & 0x0F)
        default: try readLongLength(byte)
        }
    }

    /// Reads a length that follows `byte` in 1, 2 or 4 bytes: out of line, so that `readLength(_:)` stays small.
    @inline(never)
    private mutating func readLongLength(_ byte: UInt8) throws(DeserializationError) -> Int {
        let length: UInt32
        switch byte {
        case 0xD9, 0xC4, 0xC7: length = UInt32(try readBigEndian(UInt8.self))
        case 0xDA, 0xC5, 0xC8, 0xDC, 0xDE: length = UInt32(try readBigEndian(UInt16.self))
        case 0xDB, 0xC6, 0xC9, 0xDD, 0xDF: length = try readBigEndian(UInt32.self)
        default: preconditionFailure("\(byte) has no length")
        }
        // On 32-bit platforms, a length past Int.max can't be in the data either.
        guard let length = Int(exactly: length) else {
            throw .valueNotFound(expected: "\(length) bytes", message: "Unexpected end of data")
        }
        return length
    }

    /// Reads a string in any format and validates it as UTF-8.
    @_lifetime(copy self)
    mutating func readString(expected: String) throws(DeserializationError) -> UTF8Span {
        let byte = try readByte()
        guard 0xA0 ... 0xBF ~= byte || 0xD9 ... 0xDB ~= byte else {
            throw Self.error(for: byte, expected: expected)
        }
        let span = try readBytes(try readLength(byte))
        let codeUnits = Span<UInt8>(_bytes: span)
        #if arch(wasm32)
        // ASCII is valid UTF-8, and saying so saves `String(copying:)` from scanning the bytes again. Only in wasm,
        // where it made reading strings faster; on the host, validating is fast enough that checking first is slower.
        if Self.isASCII(span) {
            return unsafe UTF8Span(unchecked: codeUnits, isKnownASCII: true)
        }
        #endif
        do throws(UTF8.ValidationError) {
            return try UTF8Span(validating: codeUnits)
        } catch {
            throw .dataCorrupted(message: "Invalid UTF-8 in a string")
        }
    }

    #if arch(wasm32)
    /// Whether `bytes` are all ASCII, checked 8 bytes at a time.
    private static func isASCII(_ bytes: RawSpan) -> Bool {
        let count = bytes.byteCount
        var offset = 0
        var bits: UInt64 = 0
        while offset + 8 <= count {
            bits |= bytes.unsafeLoadUnaligned(fromUncheckedByteOffset: offset, as: UInt64.self)
            offset += 8
        }
        while offset < count {
            bits |= UInt64(bytes.unsafeLoad(fromUncheckedByteOffset: offset, as: UInt8.self))
            offset += 1
        }
        return bits & 0x8080_8080_8080_8080 == 0
    }
    #endif

    /// The error for input that ends before a value. Out of line, like the other errors, so that the code that reads
    /// values stays small enough to inline.
    @inline(never)
    static func endOfData() -> DeserializationError {
        .valueNotFound(expected: "a value", message: "Unexpected end of data")
    }

    /// The error for input that ends before `count` bytes.
    @inline(never)
    static func endOfData(_ count: Int) -> DeserializationError {
        .valueNotFound(expected: "\(count) bytes", message: "Unexpected end of data")
    }

    /// The error for a value whose first byte `byte` isn't what `expected` needs: a type mismatch naming the type found,
    /// or corrupted data if `byte` is never the first byte of a value.
    @inline(never)
    static func error(for byte: UInt8, expected: String) -> DeserializationError {
        guard let found = typeName(of: byte) else {
            return .dataCorrupted(message: "Invalid first byte \(byte)")
        }
        return .typeMismatch(expected: expected, found: found)
    }

    /// The name of the type of a value whose first byte is `byte`, or `nil` if `byte` is never the first byte of a value.
    static func typeName(of byte: UInt8) -> String? {
        switch byte {
        case 0x00 ... 0x7F, 0xCC ... 0xD3, 0xE0 ... 0xFF: "integer"
        case 0x80 ... 0x8F, 0xDE, 0xDF: "map"
        case 0x90 ... 0x9F, 0xDC, 0xDD: "array"
        case 0xA0 ... 0xBF, 0xD9 ... 0xDB: "string"
        case 0xC0: "nil"
        case 0xC2, 0xC3: "boolean"
        case 0xC4 ... 0xC6: "binary"
        case 0xC7 ... 0xC9, 0xD4 ... 0xD8: "extension"
        case 0xCA, 0xCB: "floating-point number"
        default: nil
        }
    }
}

/// Deserializes the elements of an array.
public struct MsgPackArrayDeserializer: CommonArrayDeserializer, ~Copyable, ~Escapable {
    public typealias ElementDeserializer = MsgPackScanningDeserializer

    var inner: MsgPackScanningDeserializer
    /// The number of elements in the array.
    let count: Int
    /// The number of elements not handed out yet.
    var remaining: Int
    /// Where the last element handed out starts, or -1 before the first. If the read position is still there when the
    /// next element is asked for, the element wasn't deserialized and is skipped. No element is empty, so once the
    /// position has moved past it, it never matches again.
    var elementStart = -1
    /// The number of path components outside the array.
    let depth: Int
    /// How deeply the array is nested, counting itself.
    let nestingDepth: Int

    @_lifetime(copy inner)
    init(wrapping inner: consuming MsgPackScanningDeserializer, count: Int) {
        self.depth = inner.state.value.path.count
        self.nestingDepth = inner.state.value.depth
        self.inner = inner
        self.count = count
        self.remaining = count
    }

    /// The number of elements, but no more than the bytes left, since each element takes at least one byte. A corrupt
    /// header then can't make the caller reserve a huge capacity.
    public var capacityHint: Int? {
        min(count, inner.bytes.byteCount - inner.state.value.offset)
    }

    public var structurePath: StructurePath {
        inner.structurePath
    }

    /// Moves past the previous element if its deserializer deserialized nothing.
    @inline(__always)
    private mutating func settlePreviousElement() throws(DeserializationError) {
        inner.truncatePath(to: depth)
        inner.state.value.depth = nestingDepth
        if inner.state.value.offset == elementStart {
            // Through a deserializer of its own, so that the call doesn't take the address of `self`.
            var element = inner.reborrowed()
            try element.skipUnreadValue()
        }
    }

    @inline(__always)
    @_lifetime(&self)
    public mutating func nextElement() throws(DeserializationError) -> MsgPackScanningDeserializer? {
        try settlePreviousElement()
        guard remaining > 0 else {
            return nil
        }
        inner.state.value.path.append(.index(count - remaining))
        remaining -= 1
        elementStart = inner.state.value.offset
        return inner.reborrowed()
    }

    @inline(__always)
    public consuming func finish() throws(DeserializationError) {
        try settlePreviousElement()
        if remaining > 0 {
            var rest = inner.reborrowed()
            try Self.skip(remaining, with: &rest)
        }
        inner.state.value.depth = nestingDepth - 1
    }

    /// Skips the elements that weren't asked for: out of line, so that `finish()` stays small enough to inline.
    @inline(never)
    private static func skip(
        _ count: Int, with deserializer: inout MsgPackScanningDeserializer
    ) throws(DeserializationError) {
        try deserializer.skipValues(count)
    }
}

/// Deserializes the pairs of a map: the fields of a struct, or the entries of a dictionary.
public struct MsgPackMapDeserializer: CommonStructDeserializer, CommonDictionaryDeserializer, ~Copyable, ~Escapable {
    public typealias FieldDeserializer = MsgPackFieldDeserializer
    public typealias ValueDeserializer = MsgPackScanningDeserializer
    public typealias KeyDeserializer = MsgPackScanningDeserializer

    /// What the last call handed out that the map still has to move past.
    enum Pending {
        case nothing
        /// A key was read, but no deserializer was handed out for its value.
        case key
        /// A key deserializer was handed out; `offset` is where its key starts.
        case keyDeserializer(offset: Int)
        /// A value deserializer was handed out; `offset` is where its value starts.
        case value(offset: Int)
    }

    var inner: MsgPackScanningDeserializer
    /// The number of pairs in the map.
    let count: Int
    /// The number of pairs whose keys haven't been read yet.
    var remaining: Int
    var pending = Pending.nothing
    /// The number of path components outside the map.
    let depth: Int
    /// How deeply the map is nested, counting itself.
    let nestingDepth: Int

    @_lifetime(copy inner)
    init(wrapping inner: consuming MsgPackScanningDeserializer, count: Int) {
        self.depth = inner.state.value.path.count
        self.nestingDepth = inner.state.value.depth
        self.inner = inner
        self.count = count
        self.remaining = count
    }

    /// The number of pairs, but no more than half the bytes left, since each pair takes at least two bytes. A corrupt
    /// header then can't make the caller reserve a huge capacity.
    public var capacityHint: Int? {
        min(count, (inner.bytes.byteCount - inner.state.value.offset) / 2)
    }

    public var structurePath: StructurePath {
        inner.structurePath
    }

    /// Adds the key that starts at `start` and ends at the current position to the path.
    private mutating func enterValue(keyStart start: Int) {
        inner.state.value.path.append(.key(start ..< inner.state.value.offset))
    }

    /// Moves past the previous pair's value if it wasn't deserialized, leaving the position at the next key.
    @inline(__always)
    private mutating func settleAfterPreviousPair() throws(DeserializationError) {
        inner.truncatePath(to: depth)
        inner.state.value.depth = nestingDepth
        switch pending {
        case .nothing:
            break
        case .key:
            try inner.skipUnreadValue()
        case .keyDeserializer(let offset):
            if inner.state.value.offset == offset {
                try inner.skipUnreadValue()  // The key deserializer deserialized nothing.
            }
            try inner.skipUnreadValue()
        case .value(let offset):
            if inner.state.value.offset == offset {
                try inner.skipUnreadValue()  // The value deserializer deserialized nothing.
            }
        }
        pending = .nothing
    }

    /// Moves to the next key and returns whether there is one.
    private mutating func advanceToNextKey() throws(DeserializationError) -> Bool {
        try settleAfterPreviousPair()
        guard remaining > 0 else {
            return false
        }
        remaining -= 1
        return true
    }

    /// Skips the pairs whose keys aren't strings, keys and values byte by byte, leaving the position at a string key or
    /// at the end of the map. Structs and string-keyed dictionaries ignore such pairs, as `MsgPackDecoder` does.
    private mutating func skipPairsWithNonStringKeys() throws(DeserializationError) {
        while remaining > 0 {
            let byte = try inner.peekByte()
            if 0xA0 ... 0xBF ~= byte || 0xD9 ... 0xDB ~= byte {
                return
            }
            remaining -= 1
            try inner.skipValue()
            try inner.skipValue()
        }
    }

    /// Moves to the next pair whose key is a string and returns whether there is one.
    private mutating func advanceToNextStringKey() throws(DeserializationError) -> Bool {
        try settleAfterPreviousPair()
        try skipPairsWithNonStringKeys()
        guard remaining > 0 else {
            return false
        }
        remaining -= 1
        return true
    }

    /// Reads the next field name. Pairs whose keys aren't strings are skipped.
    @_lifetime(self: copy self)
    @_lifetime(copy self)
    public mutating func nextField() throws(DeserializationError) -> MsgPackFieldDeserializer? {
        guard try advanceToNextStringKey() else {
            return nil
        }
        let keyStart = inner.state.value.offset
        let key = try inner.readString(expected: "String")
        enterValue(keyStart: keyStart)
        pending = .key
        return MsgPackFieldDeserializer(key: key)
    }

    /// Reads the next key of a string-keyed dictionary. Pairs whose keys aren't strings are skipped.
    @_lifetime(self: copy self)
    public mutating func nextKey() throws(DeserializationError) -> String? {
        guard try advanceToNextStringKey() else {
            return nil
        }
        let keyStart = inner.state.value.offset
        let key = String(copying: try inner.readString(expected: "String"))
        enterValue(keyStart: keyStart)
        pending = .key
        return key
    }

    @_lifetime(&self)
    public mutating func nextKeyDeserializer() throws(DeserializationError) -> MsgPackScanningDeserializer? {
        guard try advanceToNextKey() else {
            return nil
        }
        pending = .keyDeserializer(offset: inner.state.value.offset)
        return inner.reborrowed(readsKey: true)
    }

    @_lifetime(&self)
    public mutating func nextValue() throws(DeserializationError) -> MsgPackScanningDeserializer {
        switch pending {
        case .key:
            break
        case .keyDeserializer(let offset):
            if inner.state.value.offset == offset {
                try inner.skipValue()  // The key deserializer deserialized nothing.
            }
            enterValue(keyStart: offset)
        case .nothing, .value:
            preconditionFailure("nextValue() must follow nextField(), nextKey() or nextKeyDeserializer()")
        }
        pending = .value(offset: inner.state.value.offset)
        return inner.reborrowed()
    }

    /// Returns the deserializer for the next value if its key, a string, matches. Pairs whose keys aren't strings are
    /// skipped.
    @_lifetime(&self)
    public mutating func expectField(
        required: Bool, matchingClosure: (UTF8Span) -> Bool
    ) throws(DeserializationError) -> MsgPackScanningDeserializer? {
        try settleAfterPreviousPair()
        try skipPairsWithNonStringKeys()
        guard remaining > 0 else {
            return nil
        }
        let keyOffset = inner.state.value.offset
        let key = try inner.readString(expected: "String")
        guard matchingClosure(key) else {
            inner.state.value.offset = keyOffset
            return nil
        }
        remaining -= 1
        enterValue(keyStart: keyOffset)
        pending = .value(offset: inner.state.value.offset)
        return inner.reborrowed()
    }

    /// Skips the pairs not read yet, keys included, byte by byte: a key needn't be a string.
    public consuming func finish() throws(DeserializationError) {
        try settleAfterPreviousPair()
        if remaining > 0 {
            // The keys and values in a row, as twice `remaining` values, which could overflow on 32-bit platforms.
            try inner.skipValues(remaining)
            try inner.skipValues(remaining)
            remaining = 0
        }
        inner.state.value.depth = nestingDepth - 1
    }
}

/// The key of a struct field, read from the input.
public struct MsgPackFieldDeserializer: CommonFieldDeserializer, ~Escapable {
    let key: UTF8Span

    @_lifetime(copy key)
    init(key: UTF8Span) {
        self.key = key
    }

    public func deserialize<T: DeserializationField>(_: T.Type) throws(DeserializationError) -> T {
        try T.field(for: key)
    }

    public func matches(_ field: some DeserializationField) -> Bool {
        field.matches(key)
    }
}
#endif
