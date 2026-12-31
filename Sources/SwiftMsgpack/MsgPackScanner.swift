#if Codable
import Foundation

enum MsgPackValueLiteralType {
    case `nil`
    case bool(Bool)
    case int(any FixedWidthInteger)
    case uint(any FixedWidthInteger)
    case float32(Float)
    case float64(Double)
    case str(UnsafeBufferPointer<UInt8>)
    case bin(Data)
}

extension MsgPackValueLiteralType {
    var debugDataTypeDescription: String {
        switch self {
        case .nil:
            return "nil"
        case .bool:
            return "bool"
        case let .int(v):
            return "\(type(of: v))"
        case let .uint(v):
            return "\(type(of: v))"
        case .float32:
            return "float32"
        case .float64:
            return "float64"
        case .str:
            return "str"
        case .bin:
            return "bin"
        }
    }
}

struct MsgPackStringKey {
    let stringValue: String
    let msgPackValue: MsgPackEncodedValue
}

struct MsgPackDecodedValue {
    let content: Content
    let byteRange: Range<Int>?

    enum Content {
        case none
        case literal(MsgPackValueLiteralType)
        case ext(Int8, Data)
        case array([MsgPackDecodedValue])
        case map([MsgPackDecodedValue])
        case lazyArray(LazyArrayCursor)
        case lazyMap(LazyMapCursor)
    }

    init(content: Content, byteRange: Range<Int>? = nil) {
        self.content = content
        self.byteRange = byteRange
    }
}

extension MsgPackDecodedValue {
    static var none: MsgPackDecodedValue { .init(content: .none) }
    static func literal(_ lit: MsgPackValueLiteralType) -> MsgPackDecodedValue { .init(content: .literal(lit)) }
    static func ext(_ type: Int8, _ data: Data) -> MsgPackDecodedValue { .init(content: .ext(type, data)) }
    static func array(_ a: [MsgPackDecodedValue]) -> MsgPackDecodedValue { .init(content: .array(a)) }
    static func map(_ a: [MsgPackDecodedValue]) -> MsgPackDecodedValue { .init(content: .map(a)) }
    static func lazyArray(_ c: LazyArrayCursor) -> MsgPackDecodedValue { .init(content: .lazyArray(c)) }
    static func lazyMap(_ c: LazyMapCursor) -> MsgPackDecodedValue { .init(content: .lazyMap(c)) }
}

extension MsgPackDecodedValue {
    func asArray() -> [MsgPackDecodedValue] {
        switch content {
        case .none:
            return []
        case .literal, .ext:
            return [self]
        case let .array(a), let .map(a):
            return a
        case let .lazyArray(c):
            return c.elements()
        case let .lazyMap(c):
            return c.entries()
        }
    }

    func asDictionary() -> [(MsgPackDecodedValue, MsgPackDecodedValue)] {
        switch content {
        case .none, .literal, .ext:
            return []
        case let .array(a):
            if a.count % 2 != 0 {
                return []
            }
            let n = a.count / 2
            var d = [(MsgPackDecodedValue, MsgPackDecodedValue)]()
            d.reserveCapacity(n * 2)
            for i in 0 ..< n {
                let key = a[i * 2]
                let value = a[i * 2 + 1]
                d.append((key, value))
            }
            return d
        case let .map(a):
            let n = a.count / 2
            var d = [(MsgPackDecodedValue, MsgPackDecodedValue)]()
            d.reserveCapacity(n * 2)
            for i in 0 ..< n {
                let key = a[i * 2]
                let value = a[i * 2 + 1]
                d.append((key, value))
            }
            return d
        case let .lazyArray(c):
            let a = c.elements()
            if a.count % 2 != 0 {
                return []
            }
            let n = a.count / 2
            var d = [(MsgPackDecodedValue, MsgPackDecodedValue)]()
            d.reserveCapacity(n * 2)
            for i in 0 ..< n {
                d.append((a[i * 2], a[i * 2 + 1]))
            }
            return d
        case let .lazyMap(c):
            let a = c.entries()
            let n = a.count / 2
            var d = [(MsgPackDecodedValue, MsgPackDecodedValue)]()
            d.reserveCapacity(n * 2)
            for i in 0 ..< n {
                d.append((a[i * 2], a[i * 2 + 1]))
            }
            return d
        }
    }
}

extension MsgPackDecodedValue {
    var debugDataTypeDescription: String {
        switch content {
        case .none:
            return "none"
        case let .literal(v):
            return v.debugDataTypeDescription
        case .ext:
            return "a extension"
        case .array, .lazyArray:
            return "an array"
        case .map, .lazyMap:
            return "a map"
        }
    }
}

extension MsgPackDecodedValue {
    struct Writer {
        func writeValue(_ value: MsgPackEncodedValue) -> [UInt8] {
            var bytes: [UInt8] = .init()
            writeValue(value, into: &bytes)
            return bytes
        }

        private func writeValue(_ value: MsgPackEncodedValue, into bytes: inout [UInt8]) {
            switch value {
            case let .literal(data):
                bytes.append(contentsOf: data)
            case let .ext(_, data):
                bytes.append(contentsOf: data)
            case let .array(array):
                let n = array.count
                if n <= UInt.maxUint4 {
                    bytes.append(contentsOf: [UInt8(0x90 + n)])
                } else if n <= UInt16.max {
                    bytes.append(contentsOf: [0xDC] + n.bigEndianBytes(as: UInt16.self))
                } else {
                    bytes.append(contentsOf: [0xDD] + n.bigEndianBytes(as: UInt32.self))
                }
                for item in array {
                    writeValue(item, into: &bytes)
                }
            case let .map(a):
                let n = a.count / 2
                if n <= UInt.maxUint4 {
                    bytes.append(contentsOf: [UInt8(0x80 + n)])
                } else if n <= UInt16.max {
                    bytes.append(contentsOf: [0xDE] + n.bigEndianBytes(as: UInt16.self))
                } else {
                    bytes.append(contentsOf: [0xDF] + n.bigEndianBytes(as: UInt32.self))
                }

                for i in 0 ..< n {
                    let key = a[i * 2]
                    let value = a[i * 2 + 1]
                    writeValue(key, into: &bytes)
                    writeValue(value, into: &bytes)
                }
            default:
                bytes.append(contentsOf: [])
            }
        }
    }
}

enum MsgPackOpCode {
    case uint(UInt8)
    case int(UInt8)
    case str(UInt8)
    case bin(UInt8)
    case array(UInt8)
    case map(UInt8)
    case ext(UInt8)
    case `nil`
    case bool(Bool)
    case float(UInt8)
    case neverUsed

    init(ch c: UInt8) {
        switch c {
        case 0x00 ... 0x7F:
            self = .uint(c)
        case 0x80 ... 0x8F:
            self = .map(c - 0x80)
        case 0x90 ... 0x9F:
            self = .array(c - 0x90)
        case 0xA0 ... 0xBF:
            self = .str(c - 0xA0)
        case 0xC0:
            self = .nil
        case 0xC1:
            self = .neverUsed
        case 0xC2:
            self = .bool(false)
        case 0xC3:
            self = .bool(true)
        case 0xC4 ... 0xC6:
            self = .bin(c - 0x44)
        case 0xC7 ... 0xC9:
            self = .ext(c - 0x47)
        case 0xCA, 0xCB:
            self = .float(c)
        case 0xCC ... 0xCF:
            self = .uint(c - 0x4C)
        case 0xD0 ... 0xD3:
            self = .int(c - 0x50)
        case 0xD4 ... 0xD8:
            self = .ext(1 << (c - 0xD4))
        case 0xD9 ... 0xDB:
            self = .str(c - 0x59)
        case 0xDC, 0xDD:
            self = .array(c - 0x5B)
        case 0xDE, 0xDF:
            self = .map(c - 0x5D)
        case 0xE0 ... 0xFF:
            self = .int(c)
        default:
            fatalError("Unreachable: all UInt8 opcodes are handled")
        }
    }
}

/// Reads MessagePack values from memory.
///
/// Input that ends early, or that isn't MessagePack, throws; nothing outside the `count` bytes is read. The scanner can't
/// be used after an error.
class MsgPackScanner {
    /// The deepest nesting of arrays and maps, so that nested input doesn't overflow the stack. `MsgPackDeserializer`
    /// has the same limit by default.
    static let maximumDepth = 256

    private let source: Data
    private let start: UnsafeRawPointer
    private var ptr: UnsafeRawPointer
    private let count: Int
    /// The arrays and maps around the current position.
    private var depth = 0
    /// The values that those arrays and maps still need.
    private var pendingValues = 0

    init(source: Data, ptr: UnsafeRawPointer, count: Int) {
        self.source = source
        start = ptr
        self.ptr = ptr
        self.count = count
    }

    private var remaining: Int {
        count - start.distance(to: ptr)
    }

    /// Returns the position of the next `n` bytes, and moves past them.
    private func take(_ n: Int) throws(MsgPackDecodingError) -> UnsafeRawPointer {
        // A length over `Int32.max` is negative where `Int` has 32 bits.
        guard n >= 0, n <= remaining else {
            throw .dataCorrupted
        }
        defer {
            ptr = ptr.advanced(by: n)
        }
        return ptr
    }

    /// Goes into an array or a map of `n` elements, each of `size` values.
    ///
    /// As every value is at least one byte, `n` is limited by the bytes that the values around it leave. The elements of
    /// all the arrays and maps together are then no more than the bytes, however large the counts in the input are, and
    /// memory can be reserved for them.
    private func enterContainer(_ n: Int, elementSize size: Int) throws(MsgPackDecodingError) {
        guard n >= 0, n <= (remaining - pendingValues) / size, depth < Self.maximumDepth else {
            throw .dataCorrupted
        }
        pendingValues += n * size
        depth += 1
    }

    private func leaveContainer() {
        depth -= 1
    }

    private func readUInt8() throws(MsgPackDecodingError) -> UInt8 {
        try take(1).load(as: UInt8.self)
    }

    private func readInt8() throws(MsgPackDecodingError) -> Int8 {
        try take(1).load(as: Int8.self)
    }

    private func readUnaligned<T: FixedWidthInteger>(as: T.Type) throws(MsgPackDecodingError) -> T {
        try take(MemoryLayout<T>.size).loadUnaligned(as: T.self)
    }

    private func readBuffer(_ n: Int) throws(MsgPackDecodingError) -> UnsafeBufferPointer<UInt8> {
        try take(n).withMemoryRebound(to: UInt8.self, capacity: n) {
            UnsafeBufferPointer<UInt8>(start: $0, count: n)
        }
    }

    func scan() throws(MsgPackDecodingError) -> MsgPackDecodedValue {
        let begin = start.distance(to: ptr)
        let inner = try scanInner()
        let end = start.distance(to: ptr)
        if end <= begin {
            return inner
        }
        return MsgPackDecodedValue(content: inner.content, byteRange: begin ..< end)
    }

    private func scanInner() throws(MsgPackDecodingError) -> MsgPackDecodedValue {
        switch try readOpCode() {
        case .neverUsed:
            throw .dataCorrupted
        case let .uint(c):
            try scanUInt(c)
        case let .int(c):
            try scanInt(c)
        case let .str(c):
            try scanString(c)
        case let .bin(c):
            try scanBinary(c)
        case let .ext(c):
            try scanExtension(c)
        case let .array(c):
            try scanArray(c)
        case let .map(c):
            try scanMap(c)
        case .nil:
            .literal(.nil)
        case let .bool(value):
            .literal(.bool(value))
        case let .float(c):
            try scanFloat(c)
        }
    }

    private func scanUInt(_ c: UInt8) throws(MsgPackDecodingError) -> MsgPackDecodedValue {
        try .literal(.uint(_scanUInt(c)))
    }

    private func _scanUInt(_ c: UInt8) throws(MsgPackDecodingError) -> any FixedWidthInteger {
        switch c {
        case 0x80:
            try readUInt8()
        case 0x81:
            try readUnaligned(as: UInt16.self).bigEndian
        case 0x82:
            try readUnaligned(as: UInt32.self).bigEndian
        case 0x83:
            try readUnaligned(as: UInt64.self).bigEndian
        default:
            c
        }
    }

    private func getLength(_ c: UInt8) throws(MsgPackDecodingError) -> Int {
        switch c {
        case 0x80:
            try Int(readUInt8())
        case 0x81:
            try Int(readUnaligned(as: UInt16.self).bigEndian)
        case 0x82:
            try Int(truncatingIfNeeded: readUnaligned(as: UInt32.self).bigEndian)
        default:
            Int(c)
        }
    }

    private func scanInt(_ c: UInt8) throws(MsgPackDecodingError) -> MsgPackDecodedValue {
        switch c {
        case 0x80:
            try .literal(.int(readInt8()))
        case 0x81:
            try .literal(.int(readUnaligned(as: Int16.self).bigEndian))
        case 0x82:
            try .literal(.int(readUnaligned(as: Int32.self).bigEndian))
        case 0x83:
            try .literal(.int(readUnaligned(as: Int64.self).bigEndian))
        default:
            .literal(.int(Int8(bitPattern: c)))
        }
    }

    private func scanString(_ c: UInt8) throws(MsgPackDecodingError) -> MsgPackDecodedValue {
        try .literal(.str(readBuffer(getLength(c))))
    }

    private func scanBinary(_ c: UInt8) throws(MsgPackDecodingError) -> MsgPackDecodedValue {
        try .literal(.bin(.init(buffer: readBuffer(getLength(c)))))
    }

    private func scanExtension(_ c: UInt8) throws(MsgPackDecodingError) -> MsgPackDecodedValue {
        let n = try getLength(c)
        let typeNo = try Int8(bitPattern: readUInt8())
        return try .ext(typeNo, .init(buffer: readBuffer(n)))
    }

    private func scanFloat(_ c: UInt8) throws(MsgPackDecodingError) -> MsgPackDecodedValue {
        switch c {
        case 0xCA:
            try .literal(.float32(.init(bitPattern: readUnaligned(as: UInt32.self).bigEndian)))
        case 0xCB:
            try .literal(.float64(.init(bitPattern: readUnaligned(as: UInt64.self).bigEndian)))
        default:
            .none
        }
    }

    private func scanArray(_ c: UInt8) throws(MsgPackDecodingError) -> MsgPackDecodedValue {
        let n = try getLength(c)
        var a: [MsgPackDecodedValue] = []
        try enterContainer(n, elementSize: 1)
        a.reserveCapacity(n)
        for _ in 0 ..< n {
            pendingValues -= 1
            try a.append(scan())
        }
        leaveContainer()
        return .array(a)
    }

    private func scanMap(_ c: UInt8) throws(MsgPackDecodingError) -> MsgPackDecodedValue {
        let n = try getLength(c)
        var a: [MsgPackDecodedValue] = []
        try enterContainer(n, elementSize: 2)
        a.reserveCapacity(n * 2)
        for _ in 0 ..< n * 2 {
            pendingValues -= 1
            try a.append(scan())
        }
        leaveContainer()
        return .map(a)
    }

    private func readOpCode() throws(MsgPackDecodingError) -> MsgPackOpCode {
        try MsgPackOpCode(ch: readUInt8())
    }
}

extension MsgPackScanner {
    var currentPointer: UnsafeRawPointer { ptr }

    func seek(to p: UnsafeRawPointer) {
        ptr = p
    }

    /// Reads a value, and an array or a map as a cursor. All of its elements are skipped over here, which throws if any of
    /// them is broken, so the cursor can read them without errors.
    func scanLazy() throws(MsgPackDecodingError) -> MsgPackDecodedValue {
        let begin = start.distance(to: ptr)
        let inner = try scanLazyInner()
        let end = start.distance(to: ptr)
        if end <= begin {
            return inner
        }
        return MsgPackDecodedValue(content: inner.content, byteRange: begin ..< end)
    }

    func scanLazyInner() throws(MsgPackDecodingError) -> MsgPackDecodedValue {
        switch try readOpCode() {
        case .neverUsed:
            throw .dataCorrupted
        case let .uint(c):
            return try scanUInt(c)
        case let .int(c):
            return try scanInt(c)
        case let .str(c):
            return try scanString(c)
        case let .bin(c):
            return try scanBinary(c)
        case let .ext(c):
            return try scanExtension(c)
        case let .array(c):
            let n = try getLength(c)
            let start = ptr
            try skipElements(n, elementSize: 1)
            return .lazyArray(LazyArrayCursor(scanner: self, start: start, count: n))
        case let .map(c):
            let n = try getLength(c)
            let start = ptr
            try skipElements(n, elementSize: 2)
            return .lazyMap(LazyMapCursor(scanner: self, start: start, pairCount: n))
        case .nil:
            return .literal(.nil)
        case let .bool(value):
            return .literal(.bool(value))
        case let .float(c):
            return try scanFloat(c)
        }
    }

    /// Moves past `n` elements, each of `size` values, throwing if any of them is broken.
    private func skipElements(_ n: Int, elementSize size: Int) throws(MsgPackDecodingError) {
        let end = start.advanced(by: count)
        guard n >= 0, n <= ptr.distance(to: end) / size else {
            throw .dataCorrupted
        }
        ptr = try Self.skip(n * size, from: ptr, to: end, depth: 1)
    }

    /// Returns the position after `n` values at `position`, inside `depth` arrays and maps.
    ///
    /// It works on the bytes, with no `MsgPackOpCode` or property of the scanner, because `lazyScan` spends most of its
    /// time here.
    private static func skip(
        _ n: Int, from position: UnsafeRawPointer, to end: UnsafeRawPointer, depth: Int
    ) throws(MsgPackDecodingError) -> UnsafeRawPointer {
        guard depth <= maximumDepth else {
            throw .dataCorrupted
        }
        var position = position
        for _ in 0 ..< n {
            guard position < end else {
                throw .dataCorrupted
            }
            let byte = position.load(as: UInt8.self)
            position += 1

            // The size of the length that follows, or 0 if the first byte gives the length.
            var lengthSize = 0
            var length = 0
            var valuesPerElement = 0
            switch byte {
            case 0x00 ... 0x7F, 0xE0 ... 0xFF, 0xC0, 0xC2, 0xC3: continue
            case 0xA0 ... 0xBF: length = Int(byte & 0x1F)
            case 0x80 ... 0x8F: (length, valuesPerElement) = (Int(byte & 0x0F), 2)
            case 0x90 ... 0x9F: (length, valuesPerElement) = (Int(byte & 0x0F), 1)
            case 0xCC, 0xD0: length = 1
            case 0xCD, 0xD1: length = 2
            case 0xCA, 0xCE, 0xD2: length = 4
            case 0xCB, 0xCF, 0xD3: length = 8
            // The content of an extension and its type.
            case 0xD4 ... 0xD8: length = 1 + (1 << Int(byte - 0xD4))
            case 0xC4, 0xC7, 0xD9: lengthSize = 1
            case 0xC5, 0xC8, 0xDA: lengthSize = 2
            case 0xC6, 0xC9, 0xDB: lengthSize = 4
            case 0xDC: (lengthSize, valuesPerElement) = (2, 1)
            case 0xDD: (lengthSize, valuesPerElement) = (4, 1)
            case 0xDE: (lengthSize, valuesPerElement) = (2, 2)
            case 0xDF: (lengthSize, valuesPerElement) = (4, 2)
            default: throw .dataCorrupted  // Only 0xC1, which is never used.
            }

            if lengthSize > 0 {
                guard lengthSize <= position.distance(to: end) else {
                    throw .dataCorrupted
                }
                switch lengthSize {
                case 1: length = Int(position.load(as: UInt8.self))
                case 2: length = Int(UInt16(bigEndian: position.loadUnaligned(as: UInt16.self)))
                default: length = Int(truncatingIfNeeded: UInt32(bigEndian: position.loadUnaligned(as: UInt32.self)))
                }
                position += lengthSize
                if 0xC7 ... 0xC9 ~= byte {
                    guard position < end else {
                        throw .dataCorrupted
                    }
                    position += 1
                }
            }

            // A length over `Int32.max` is negative where `Int` has 32 bits.
            let remaining = position.distance(to: end)
            if valuesPerElement == 0 {
                guard length >= 0, length <= remaining else {
                    throw .dataCorrupted
                }
                position += length
            } else {
                guard length >= 0, length <= remaining / valuesPerElement else {
                    throw .dataCorrupted
                }
                position = try skip(length * valuesPerElement, from: position, to: end, depth: depth + 1)
            }
        }
        return position
    }
}
#endif
