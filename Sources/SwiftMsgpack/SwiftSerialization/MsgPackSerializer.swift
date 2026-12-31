#if MSGPACK_SERIALIZATION
import Serialization

/// Serializes values to MessagePack.
///
/// Only nil, booleans, integers, floating-point numbers, strings, binary data, arrays and maps with string keys are
/// supported so far.
public struct MsgPackSerializer {
    /// Options for the output, like those of `MsgPackEncoder`.
    public struct OutputOption: OptionSet, Sendable {
        public let rawValue: UInt

        public init(rawValue: UInt) {
            self.rawValue = rawValue
        }

        /// Writes strings of 32 to 255 bytes as str 8, and binary data as bin 8/16/32. Without it, strings are written
        /// as str 16 and binary data in the str formats, for readers that predate str 8 and bin.
        public static let str8FormatSupport = OutputOption(rawValue: 1 << 0)
    }

    let options: OutputOption

    public init(options: OutputOption = [.str8FormatSupport]) {
        self.options = options
    }

    /// Serializes `value` and passes the bytes to `resultSpanClosure`.
    @inlinable
    public func serialize<T: ~Copyable>(
        _ value: borrowing some CommonSerializable & ~Copyable,
        _ resultSpanClosure: (RawSpan) throws(SerializationError) -> T
    ) throws(SerializationError) -> T {
        try _serializeWithRootSerializer(
            { serializer throws(SerializationError) in try value.serialize(to: serializer) },
            resultSpanClosure
        )
    }

    /// The overload for copyable values, which hands `value` to the serializer so that a `MsgPackExtension` is written
    /// as an extension (see `MsgPackDirectSerializer.serialize(_:)`).
    @inlinable
    public func serialize<T: ~Copyable>(
        _ value: some CommonSerializable,
        _ resultSpanClosure: (RawSpan) throws(SerializationError) -> T
    ) throws(SerializationError) -> T {
        try _serializeWithRootSerializer(
            { serializer throws(SerializationError) in try serializer.serialize(value) },
            resultSpanClosure
        )
    }

    /// Runs `body` with the root serializer and passes the bytes it wrote to `resultSpanClosure`, without copying them.
    @usableFromInline
    func _serializeWithRootSerializer<T: ~Copyable>(
        _ body: (consuming MsgPackDirectSerializer) throws(SerializationError) -> Void,
        _ resultSpanClosure: (RawSpan) throws(SerializationError) -> T
    ) throws(SerializationError) -> T {
        var state = MsgPackDirectSerializer.State(options: options)
        do throws(SerializationError) {
            try body(MsgPackDirectSerializer(stateRef: MutableRef(&state)))
        } catch {
            // An error leaves the path where it was thrown, since the containers it went through didn't finish.
            throw error.settingStructurePathIfAbsent(state.structurePath)
        }
        return try resultSpanClosure(state.bytes.bytes)
    }
}

public struct MsgPackDirectSerializer: CommonSerializer, ~Copyable, ~Escapable {
    public typealias ArraySerializer = MsgPackArraySerializer
    public typealias DictionarySerializer = MsgPackMapSerializer
    public typealias StructSerializer = MsgPackMapSerializer
    public typealias BytesSerializer = MsgPackBytesSerializer

    struct State: ~Copyable {
        var bytes = OutputBuffer()
        /// The containers the value being written is in, outermost first. Keys are ranges of `bytes`.
        var path = PathStack()
        let options: MsgPackSerializer.OutputOption

        init(options: MsgPackSerializer.OutputOption) {
            self.options = options
        }

        /// Appends a signed integer in the smallest format that holds it: fixint, then int 8/16/32/64. Positive values
        /// also use the int formats, as `MsgPackEncoder` does.
        mutating func appendSigned(_ value: some SignedInteger & FixedWidthInteger) {
            if -32 <= value, value <= 127 {
                // Positive fixint is the value itself; negative fixint is its two's complement byte (0xE0...0xFF).
                bytes.append(UInt8(truncatingIfNeeded: value))
            } else if let value = Int8(exactly: value) {
                bytes.append(0xD0, bigEndian: value)
            } else if let value = Int16(exactly: value) {
                bytes.append(0xD1, bigEndian: value)
            } else if let value = Int32(exactly: value) {
                bytes.append(0xD2, bigEndian: value)
            } else {
                bytes.append(0xD3, bigEndian: Int64(value))
            }
        }

        /// Appends an unsigned integer in the smallest format that holds it: positive fixint, then uint 8/16/32/64.
        mutating func appendUnsigned(_ value: some UnsignedInteger & FixedWidthInteger) {
            if value <= 127 {
                bytes.append(UInt8(value))
            } else if let value = UInt8(exactly: value) {
                bytes.append(0xCC, bigEndian: value)
            } else if let value = UInt16(exactly: value) {
                bytes.append(0xCD, bigEndian: value)
            } else if let value = UInt32(exactly: value) {
                bytes.append(0xCE, bigEndian: value)
            } else {
                bytes.append(0xCF, bigEndian: UInt64(value))
            }
        }

        /// Appends `string` in the smallest format that holds it: fixstr, str 8 (only with `str8FormatSupport`),
        /// str 16, then str 32.
        @inline(__always)
        mutating func appendString(_ string: UTF8Span) throws(SerializationError) {
            // Keys and most values are fixstr: that case is inlined, the others aren't.
            if string.count <= 31 {
                bytes.append(0xA0 | UInt8(string.count))
            } else {
                try appendLongStringHeader(count: string.count)
            }
            bytes.append(string.span.bytes)
        }

        @inline(never)
        mutating func appendLongStringHeader(count: Int) throws(SerializationError) {
            try appendStringHeader(count: count)
        }

        /// Appends the header of a string of `count` bytes: fixstr, str 8 (only with `str8FormatSupport`), str 16, then
        /// str 32.
        mutating func appendStringHeader(count: Int) throws(SerializationError) {
            if count <= 31 {
                bytes.append(0xA0 | UInt8(count))
            } else if count <= UInt8.max, options.contains(.str8FormatSupport) {
                bytes.append(0xD9, bigEndian: UInt8(count))
            } else if let count = UInt16(exactly: count) {
                bytes.append(0xDA, bigEndian: count)
            } else if let count = UInt32(exactly: count) {
                bytes.append(0xDB, bigEndian: count)
            } else {
                throw .invalidValue("A string of \(count) bytes doesn't fit in str 32")
            }
        }

        /// Appends the header of binary data of `count` bytes. With `str8FormatSupport` it is bin 8/16/32; without it,
        /// the str formats, as `MsgPackEncoder` does.
        mutating func appendBinaryHeader(count: Int) throws(SerializationError) {
            guard options.contains(.str8FormatSupport) else {
                try appendStringHeader(count: count)
                return
            }
            if let count = UInt8(exactly: count) {
                bytes.append(0xC4, bigEndian: count)
            } else if let count = UInt16(exactly: count) {
                bytes.append(0xC5, bigEndian: count)
            } else if let count = UInt32(exactly: count) {
                bytes.append(0xC6, bigEndian: count)
            } else {
                throw .invalidValue("Binary data of \(count) bytes doesn't fit in bin 32")
            }
        }

        /// Appends an extension: fixext 1/2/4/8/16 when the data has one of those lengths, else ext 8/16/32, as
        /// `MsgPackEncoder` does.
        mutating func appendExtension(_ value: MsgPackExtension) throws(SerializationError) {
            let count = value.data.count
            switch count {
            case 1: bytes.append(0xD4)
            case 2: bytes.append(0xD5)
            case 4: bytes.append(0xD6)
            case 8: bytes.append(0xD7)
            case 16: bytes.append(0xD8)
            default:
                if let count = UInt8(exactly: count) {
                    bytes.append(0xC7, bigEndian: count)
                } else if let count = UInt16(exactly: count) {
                    bytes.append(0xC8, bigEndian: count)
                } else if let count = UInt32(exactly: count) {
                    bytes.append(0xC9, bigEndian: count)
                } else {
                    throw .invalidValue("Extension data of \(count) bytes doesn't fit in ext 32")
                }
            }
            bytes.append(UInt8(bitPattern: value.type))
            bytes.append(value.data.span.bytes)
        }

        /// Appends the bytes of a raw value, which must be exactly one well-formed value: anything else would leave the
        /// output with a count of elements or pairs that doesn't match. There is no depth limit, as when writing.
        mutating func appendRawValue(_ value: MsgPackRawValue) throws(SerializationError) {
            guard !value.bytes.isEmpty else {
                throw .invalidValue("MsgPackRawValue has empty data")
            }
            var state = ReadState(maximumDepth: .max)
            do throws(DeserializationError) {
                var reader = MsgPackScanningDeserializer(bytes: value.bytes.span.bytes, state: MutableRef(&state))
                try reader.skipValue()
            } catch {
                throw .invalidValue("MsgPackRawValue isn't a MessagePack value: \(error)")
            }
            guard state.offset == value.bytes.count else {
                throw .invalidValue("MsgPackRawValue has \(value.bytes.count - state.offset) bytes after its value")
            }
            bytes.append(value.bytes.span.bytes)
        }

        /// Appends the header of an array of `count` elements: fixarray, array 16, then array 32.
        mutating func appendArrayHeader(count: Int) throws(SerializationError) {
            if count <= 15 {
                bytes.append(0x90 | UInt8(count))
            } else if let count = UInt16(exactly: count) {
                bytes.append(0xDC, bigEndian: count)
            } else if let count = UInt32(exactly: count) {
                bytes.append(0xDD, bigEndian: count)
            } else {
                throw .invalidValue("An array of \(count) elements doesn't fit in array 32")
            }
        }

        /// Appends the header of a map of `count` pairs: fixmap, map 16, then map 32.
        mutating func appendMapHeader(count: Int) throws(SerializationError) {
            if count <= 15 {
                bytes.append(0x80 | UInt8(count))
            } else if let count = UInt16(exactly: count) {
                bytes.append(0xDE, bigEndian: count)
            } else if let count = UInt32(exactly: count) {
                bytes.append(0xDF, bigEndian: count)
            } else {
                throw .invalidValue("A map of \(count) pairs doesn't fit in map 32")
            }
        }

        /// Inserts a header written by `writeHeader` at `start`, before the contents written since then. A container
        /// whose size wasn't known in advance gets its header this way when it's finished.
        mutating func insertHeader(
            at start: Int, _ writeHeader: (inout State) throws(SerializationError) -> Void
        ) throws(SerializationError) {
            let contentsCount = bytes.count - start
            try writeHeader(&self)
            bytes.moveHeaderInFront(of: contentsCount, at: start)
        }

        mutating func append(_ span: RawSpan) {
            bytes.append(span)
        }

        var structurePath: StructurePath {
            StructurePath(path, in: bytes.bytes)
        }

        /// Removes the path components of the values inside a container, leaving the first `depth`.
        mutating func truncatePath(to depth: Int) {
            path.truncate(to: depth)
        }
    }

    var stateRef: MutableRef<State>

    @_lifetime(copy stateRef)
    init(stateRef: consuming MutableRef<State>) {
        self.stateRef = stateRef
    }

    public var structurePath: StructurePath {
        stateRef.value.structurePath
    }

    /// Writes `value`, or an extension if it's a `MsgPackExtension`, or its bytes if it's a `MsgPackRawValue`. This requirement of `CommonSerializer` is where
    /// generic code hands over a value, so checking the type here reaches the extensions inside `@CommonSerializable`
    /// types without a MessagePack-specific protocol (see `MsgPackExtension`).
    public consuming func serialize<T: CommonSerializable>(_ value: borrowing T) throws(SerializationError) {
        if T.self == MsgPackExtension.self {
            // T is MsgPackExtension, so this cast doesn't change the type.
            try stateRef.value.appendExtension(unsafeBitCast(copy value, to: MsgPackExtension.self))
            return
        }
        if T.self == MsgPackRawValue.self {
            // T is MsgPackRawValue, so this cast doesn't change the type.
            try stateRef.value.appendRawValue(unsafeBitCast(copy value, to: MsgPackRawValue.self))
            return
        }
        try value.serialize(to: self)
    }

    public consuming func serializeNil() throws(SerializationError) {
        stateRef.value.bytes.append(0xC0)
    }

    public consuming func serialize(_ value: Bool) throws(SerializationError) {
        stateRef.value.bytes.append(value ? 0xC3 : 0xC2)
    }

    public consuming func serialize(_ value: Int) throws(SerializationError) {
        stateRef.value.appendSigned(value)
    }

    public consuming func serialize(_ value: Int8) throws(SerializationError) {
        stateRef.value.appendSigned(value)
    }

    public consuming func serialize(_ value: Int16) throws(SerializationError) {
        stateRef.value.appendSigned(value)
    }

    public consuming func serialize(_ value: Int32) throws(SerializationError) {
        stateRef.value.appendSigned(value)
    }

    public consuming func serialize(_ value: Int64) throws(SerializationError) {
        stateRef.value.appendSigned(value)
    }

    public consuming func serialize(_ value: UInt) throws(SerializationError) {
        stateRef.value.appendUnsigned(value)
    }

    public consuming func serialize(_ value: UInt8) throws(SerializationError) {
        stateRef.value.appendUnsigned(value)
    }

    public consuming func serialize(_ value: UInt16) throws(SerializationError) {
        stateRef.value.appendUnsigned(value)
    }

    public consuming func serialize(_ value: UInt32) throws(SerializationError) {
        stateRef.value.appendUnsigned(value)
    }

    public consuming func serialize(_ value: UInt64) throws(SerializationError) {
        stateRef.value.appendUnsigned(value)
    }

    public consuming func serialize(_ value: Float) throws(SerializationError) {
        stateRef.value.bytes.append(0xCA, bigEndian: value.bitPattern)
    }

    public consuming func serialize(_ value: Double) throws(SerializationError) {
        stateRef.value.bytes.append(0xCB, bigEndian: value.bitPattern)
    }

    public consuming func serialize(_ string: String) throws(SerializationError) {
        try stateRef.value.appendString(string.utf8Span)
    }

    public consuming func serializeString(_ span: UTF8Span) throws(SerializationError) {
        try stateRef.value.appendString(span)
    }

    @_lifetime(copy self)
    public consuming func beginStruct(fieldCount: Int?) throws(SerializationError) -> MsgPackMapSerializer {
        try beginMap(count: fieldCount)
    }

    @_lifetime(copy self)
    public consuming func beginDictionary(pairCount: Int?) throws(SerializationError) -> MsgPackMapSerializer {
        try beginMap(count: pairCount)
    }

    /// Writes the header of binary data now if `byteCount` is known; otherwise the bytes are held until `finish()`.
    @_lifetime(copy self)
    public consuming func beginBytes(byteCount: Int?) throws(SerializationError) -> MsgPackBytesSerializer {
        if let byteCount {
            try stateRef.value.appendBinaryHeader(count: byteCount)
        }
        return MsgPackBytesSerializer(wrapping: self, byteCount: byteCount)
    }

    /// Writes the array header now if `elementCount` is known; otherwise `finish()` inserts it before the elements.
    @_lifetime(copy self)
    public consuming func beginArray(elementCount: Int?) throws(SerializationError) -> MsgPackArraySerializer {
        if let elementCount {
            try stateRef.value.appendArrayHeader(count: elementCount)
        }
        let start = stateRef.value.bytes.count
        return MsgPackArraySerializer(wrapping: self, elementCount: elementCount, start: start)
    }

    /// Writes the map header now if `count` is known; otherwise `finish()` inserts it before the pairs.
    @_lifetime(copy self)
    private consuming func beginMap(count: Int?) throws(SerializationError) -> MsgPackMapSerializer {
        if let count {
            try stateRef.value.appendMapHeader(count: count)
        }
        let start = stateRef.value.bytes.count
        return MsgPackMapSerializer(wrapping: self, count: count, start: start)
    }

    // An enum case is a map of one pair, `{case: {associated values}}`, as Codable's synthesized conformances and
    // swift-serialization's JSON write it. Associated values without labels are named `_0`, `_1` and so on.

    /// Writes a case without associated values as `{name: {}}`.
    public consuming func serializeEnumCase(_ name: UTF8Span) throws(SerializationError) {
        try stateRef.value.appendMapHeader(count: 1)
        try stateRef.value.appendString(name)
        try stateRef.value.appendMapHeader(count: 0)
    }

    @_lifetime(copy self)
    public consuming func beginEnumCase(
        _ name: UTF8Span, associatedValueCount: Int
    ) throws(SerializationError) -> MsgPackMapSerializer {
        try writeEnumCasePrefix(name)
        return try beginMap(count: associatedValueCount)
    }

    @_lifetime(copy self)
    public consuming func beginEnumCase(
        _ field: some SerializationField, associatedValueCount: Int
    ) throws(SerializationError) -> MsgPackMapSerializer {
        try field.withUTF8Span { name throws(SerializationError) in
            try writeEnumCasePrefix(name)
        }
        return try beginMap(count: associatedValueCount)
    }

    /// Writes the header of the one-pair map and the case's name, which goes on the path so that errors in the
    /// associated values say which case they are in.
    private mutating func writeEnumCasePrefix(_ name: UTF8Span) throws(SerializationError) {
        try stateRef.value.appendMapHeader(count: 1)
        let keyStart = stateRef.value.bytes.count
        try stateRef.value.appendString(name)
        stateRef.value.path.append(.key(keyStart ..< stateRef.value.bytes.count))
    }

    public consuming func serialize(_ value: Int128) throws(SerializationError) {
        guard let value = Int64(exactly: value) else {
            throw .invalidValue("Int128 \(value) doesn't fit in 64 bits")
        }
        stateRef.value.appendSigned(value)
    }

    public consuming func serialize(_ value: UInt128) throws(SerializationError) {
        guard let value = UInt64(exactly: value) else {
            throw .invalidValue("UInt128 \(value) doesn't fit in 64 bits")
        }
        stateRef.value.appendUnsigned(value)
    }
}

/// Serializes the pairs of a map: the fields of a struct, or the entries of a dictionary.
public struct MsgPackMapSerializer: CommonStructSerializer, CommonDictionarySerializer, ~Copyable, ~Escapable {
    public typealias ValueSerializer = MsgPackDirectSerializer
    public typealias KeySerializer = MsgPackDirectSerializer

    var inner: MsgPackDirectSerializer
    /// The number of pairs written in the header, or `nil` if `finish()` inserts the header.
    let count: Int?
    /// Where the first pair starts in the output.
    let start: Int
    /// The number of keys written so far.
    var keyCount = 0
    /// The number of path components outside the map.
    let depth: Int
    /// Where the key written by the last `keySerializer()` starts.
    var keyStart = 0

    @_lifetime(copy inner)
    init(wrapping inner: consuming MsgPackDirectSerializer, count: Int?, start: Int) {
        self.depth = inner.stateRef.value.path.count
        self.inner = inner
        self.count = count
        self.start = start
    }

    public var structurePath: StructurePath {
        inner.structurePath
    }

    @_lifetime(&self)
    private mutating func childSerializer() -> MsgPackDirectSerializer {
        MsgPackDirectSerializer(stateRef: MutableRef(&inner.stateRef.value))
    }

    @inline(__always)
    private mutating func countKey() throws(SerializationError) {
        inner.stateRef.value.truncatePath(to: depth)
        if let count, keyCount >= count {
            throw Self.tooManyPairs(count)
        }
        keyCount += 1
    }

    @inline(never)
    private static func tooManyPairs(_ count: Int) -> SerializationError {
        .invalidValue("More pairs than the \(count) in the map header")
    }

    @_lifetime(&self, copy key)
    @inline(__always)
    public mutating func valueSerializer(forKey key: UTF8Span) throws(SerializationError) -> MsgPackDirectSerializer {
        try countKey()
        let keyStart = inner.stateRef.value.bytes.count
        try inner.stateRef.value.appendString(key)
        inner.stateRef.value.path.append(.key(keyStart ..< inner.stateRef.value.bytes.count))
        return childSerializer()
    }

    @_lifetime(&self)
    public mutating func keySerializer() throws(SerializationError) -> MsgPackDirectSerializer {
        try countKey()
        keyStart = inner.stateRef.value.bytes.count
        return childSerializer()
    }

    @_lifetime(&self)
    public mutating func valueSerializer() throws(SerializationError) -> MsgPackDirectSerializer {
        inner.stateRef.value.path.append(.key(keyStart ..< inner.stateRef.value.bytes.count))
        return childSerializer()
    }

    public consuming func finish() throws(SerializationError) {
        inner.stateRef.value.truncatePath(to: depth)
        guard let count else {
            let keyCount = keyCount
            try inner.stateRef.value.insertHeader(at: start) { state throws(SerializationError) in
                try state.appendMapHeader(count: keyCount)
            }
            return
        }
        guard keyCount == count else {
            throw .invalidValue("\(keyCount) pairs written for a map header of \(count)")
        }
    }
}

/// Serializes binary data as bin 8/16/32, or in the str formats without `str8FormatSupport`.
public struct MsgPackBytesSerializer: CommonBytesSerializer, ~Copyable, ~Escapable {
    var inner: MsgPackDirectSerializer
    /// The number of bytes written in the header, or `nil` if the header is written by `finish()`.
    let byteCount: Int?
    /// The number of bytes written so far, if the header has been written.
    var written = 0
    /// The bytes held until `finish()`, if the header hasn't been written.
    var held: [UInt8] = []

    @_lifetime(copy inner)
    init(wrapping inner: consuming MsgPackDirectSerializer, byteCount: Int?) {
        self.inner = inner
        self.byteCount = byteCount
    }

    public mutating func serialize(_ byte: UInt8) throws(SerializationError) {
        if byteCount == nil {
            held.append(byte)
        } else {
            inner.stateRef.value.bytes.append(byte)
            written += 1
        }
    }

    public mutating func serialize(_ bytes: RawSpan) throws(SerializationError) {
        if byteCount == nil {
            bytes.withUnsafeBytes { held.append(contentsOf: $0) }
        } else {
            inner.stateRef.value.append(bytes)
            written += bytes.byteCount
        }
    }

    public consuming func finish() throws(SerializationError) {
        guard let byteCount else {
            try inner.stateRef.value.appendBinaryHeader(count: held.count)
            inner.stateRef.value.append(held.span.bytes)
            return
        }
        guard written == byteCount else {
            throw .invalidValue("\(written) bytes written for binary data of \(byteCount) bytes")
        }
    }
}

/// Serializes the elements of an array.
public struct MsgPackArraySerializer: CommonArraySerializer, ~Copyable, ~Escapable {
    public typealias ElementSerializer = MsgPackDirectSerializer

    var inner: MsgPackDirectSerializer
    /// The number of elements written in the header, or `nil` if `finish()` inserts the header.
    let elementCount: Int?
    /// Where the first element starts in the output.
    let start: Int
    /// The number of elements so far.
    var count = 0
    /// The number of path components outside the array.
    let depth: Int

    @_lifetime(copy inner)
    init(wrapping inner: consuming MsgPackDirectSerializer, elementCount: Int?, start: Int) {
        self.depth = inner.stateRef.value.path.count
        self.inner = inner
        self.elementCount = elementCount
        self.start = start
    }

    public var structurePath: StructurePath {
        inner.structurePath
    }

    @_lifetime(&self)
    public mutating func elementSerializer() throws(SerializationError) -> MsgPackDirectSerializer {
        inner.stateRef.value.truncatePath(to: depth)
        if let elementCount, count >= elementCount {
            throw Self.tooManyElements(elementCount)
        }
        inner.stateRef.value.path.append(.index(count))
        count += 1
        return MsgPackDirectSerializer(stateRef: MutableRef(&inner.stateRef.value))
    }

    @inline(never)
    private static func tooManyElements(_ elementCount: Int) -> SerializationError {
        .invalidValue("More elements than the \(elementCount) in the array header")
    }

    public consuming func finish() throws(SerializationError) {
        inner.stateRef.value.truncatePath(to: depth)
        guard let elementCount else {
            let count = count
            try inner.stateRef.value.insertHeader(at: start) { state throws(SerializationError) in
                try state.appendArrayHeader(count: count)
            }
            return
        }
        guard count == elementCount else {
            throw .invalidValue("\(count) elements written for an array header of \(elementCount)")
        }
    }
}
#endif
