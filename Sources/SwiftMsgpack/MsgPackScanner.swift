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
    case end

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

class MsgPackScanner {
    private let source: Data
    private let start: UnsafeRawPointer
    private var ptr: UnsafeRawPointer
    private let count: Int

    init(source: Data, ptr: UnsafeRawPointer, count: Int) {
        self.source = source
        start = ptr
        self.ptr = ptr
        self.count = count
    }

    private func advanced(by n: Int) {
        ptr = ptr.advanced(by: n)
    }

    private var isAtEnd: Bool {
        start.distance(to: ptr) >= count
    }

    private func readUInt8() -> UInt8 {
        defer {
            advanced(by: 1)
        }
        return ptr.load(as: UInt8.self)
    }

    private func readInt8() -> Int8 {
        defer {
            advanced(by: 1)
        }
        return ptr.load(as: Int8.self)
    }

    private func readUnaligned<T>(as: T.Type) -> T {
        defer {
            advanced(by: MemoryLayout<T>.size)
        }
        return ptr.loadUnaligned(as: T.self)
    }

    private func readBuffer(_ n: Int) -> UnsafeBufferPointer<UInt8> {
        defer {
            advanced(by: n)
        }
        return ptr.withMemoryRebound(to: UInt8.self, capacity: n) {
            UnsafeBufferPointer<UInt8>(start: $0, count: n)
        }
    }

    func scan() -> MsgPackDecodedValue {
        let begin = start.distance(to: ptr)
        let inner = scanInner()
        let end = start.distance(to: ptr)
        if end <= begin {
            return inner
        }
        return MsgPackDecodedValue(content: inner.content, byteRange: begin ..< end)
    }

    private func scanInner() -> MsgPackDecodedValue {
        switch readOpCode() {
        case .end, .neverUsed:
            .none
        case let .uint(c):
            scanUInt(c)
        case let .int(c):
            scanInt(c)
        case let .str(c):
            scanString(c)
        case let .bin(c):
            scanBinary(c)
        case let .ext(c):
            scanExtension(c)
        case let .array(c):
            scanArray(c)
        case let .map(c):
            scanMap(c)
        case .nil:
            .literal(.nil)
        case let .bool(value):
            .literal(.bool(value))
        case let .float(c):
            scanFloat(c)
        }
    }

    private func scanUInt(_ c: UInt8) -> MsgPackDecodedValue {
        .literal(.uint(_scanUInt(c)))
    }

    private func _scanUInt(_ c: UInt8) -> any FixedWidthInteger {
        switch c {
        case 0x80:
            readUInt8()
        case 0x81:
            readUnaligned(as: UInt16.self).bigEndian
        case 0x82:
            readUnaligned(as: UInt32.self).bigEndian
        case 0x83:
            readUnaligned(as: UInt64.self).bigEndian
        default:
            c
        }
    }

    private func getLength(_ c: UInt8) -> Int {
        let v = _scanUInt(c)
        return Int(truncatingIfNeeded: v)
    }

    private func scanInt(_ c: UInt8) -> MsgPackDecodedValue {
        switch c {
        case 0x80:
            .literal(.int(readInt8()))
        case 0x81:
            .literal(.int(readUnaligned(as: Int16.self).bigEndian))
        case 0x82:
            .literal(.int(readUnaligned(as: Int32.self).bigEndian))
        case 0x83:
            .literal(.int(readUnaligned(as: Int64.self).bigEndian))
        default:
            .literal(.int(Int8(bitPattern: c)))
        }
    }

    private func scanString(_ c: UInt8) -> MsgPackDecodedValue {
        .literal(.str(readBuffer(getLength(c))))
    }

    private func scanBinary(_ c: UInt8) -> MsgPackDecodedValue {
        .literal(.bin(.init(buffer: readBuffer(getLength(c)))))
    }

    private func scanExtension(_ c: UInt8) -> MsgPackDecodedValue {
        let n = getLength(c)
        let typeNo = Int8(bitPattern: readUInt8())
        return .ext(typeNo, .init(buffer: readBuffer(n)))
    }

    private func scanFloat(_ c: UInt8) -> MsgPackDecodedValue {
        switch c {
        case 0xCA:
            .literal(.float32(.init(bitPattern: readUnaligned(as: UInt32.self).bigEndian)))
        case 0xCB:
            .literal(.float64(.init(bitPattern: readUnaligned(as: UInt64.self).bigEndian)))
        default:
            .none
        }
    }

    private func scanArray(_ c: UInt8) -> MsgPackDecodedValue {
        let n = getLength(c)
        var a: [MsgPackDecodedValue] = []
        a.reserveCapacity(n)
        var i = 0
        for _ in 0 ..< n {
            a.append(scan())
            i += 1
        }
        return .array(a)
    }

    private func scanMap(_ c: UInt8) -> MsgPackDecodedValue {
        let n = getLength(c)
        var a: [MsgPackDecodedValue] = []
        a.reserveCapacity(n * 2)
        for _ in 0 ..< n {
            a.append(scan())
            a.append(scan())
        }
        return .map(a)
    }

    private func readOpCode() -> MsgPackOpCode {
        !isAtEnd ? MsgPackOpCode(ch: readUInt8()) : .end
    }
}

extension MsgPackScanner {
    var currentPointer: UnsafeRawPointer { ptr }

    func seek(to p: UnsafeRawPointer) {
        ptr = p
    }

    func scanLazy() -> MsgPackDecodedValue {
        let begin = start.distance(to: ptr)
        let inner = scanLazyInner()
        let end = start.distance(to: ptr)
        if end <= begin {
            return inner
        }
        return MsgPackDecodedValue(content: inner.content, byteRange: begin ..< end)
    }

    func scanLazyInner() -> MsgPackDecodedValue {
        switch readOpCode() {
        case .end, .neverUsed:
            return .none
        case let .uint(c):
            return scanUInt(c)
        case let .int(c):
            return scanInt(c)
        case let .str(c):
            return scanString(c)
        case let .bin(c):
            return scanBinary(c)
        case let .ext(c):
            return scanExtension(c)
        case let .array(c):
            let n = getLength(c)
            let start = ptr
            for _ in 0 ..< n {
                skipOne()
            }
            return .lazyArray(LazyArrayCursor(scanner: self, start: start, count: n))
        case let .map(c):
            let n = getLength(c)
            let start = ptr
            for _ in 0 ..< n {
                skipOne()
                skipOne()
            }
            return .lazyMap(LazyMapCursor(scanner: self, start: start, pairCount: n))
        case .nil:
            return .literal(.nil)
        case let .bool(value):
            return .literal(.bool(value))
        case let .float(c):
            return scanFloat(c)
        }
    }

    func skipOne() {
        switch readOpCode() {
        case .end, .neverUsed:
            return
        case let .uint(c):
            _ = _scanUInt(c)
        case let .int(c):
            _ = scanInt(c)
        case let .str(c):
            advanced(by: getLength(c))
        case let .bin(c):
            advanced(by: getLength(c))
        case let .ext(c):
            let n = getLength(c)
            advanced(by: 1 + n)
        case let .array(c):
            let n = getLength(c)
            for _ in 0 ..< n {
                skipOne()
            }
        case let .map(c):
            let n = getLength(c)
            for _ in 0 ..< n {
                skipOne()
                skipOne()
            }
        case .nil, .bool:
            return
        case let .float(c):
            _ = scanFloat(c)
        }
    }
}
#endif
