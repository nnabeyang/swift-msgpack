#if MSGPACK_SERIALIZATION
import Serialization

/// A step into a container, recorded while reading or writing so that errors can say where they occurred.
///
/// A key is kept as the range of its bytes in the input or output, and only becomes a string when a `StructurePath` is
/// made, so recording costs no allocation.
enum PathComponent {
    /// An element of an array.
    case index(Int)
    /// The value of a map pair whose key is at these bytes.
    case key(Range<Int>)
}

/// The path components of the value being read or written, outermost first: a stack that containers push to for each
/// element or pair and cut back to their own depth.
///
/// It keeps its components in memory of its own rather than in an `Array`, since every push and cut of an `Array`
/// checks its uniqueness and capacity. That cost a quarter of the time of reading an array of numbers in wasm.
struct PathStack: ~Copyable {
    private var base: UnsafeMutablePointer<PathComponent>
    private var capacity: Int
    /// The number of components.
    private(set) var count = 0

    init() {
        capacity = 16
        base = .allocate(capacity: capacity)
    }

    deinit {
        // PathComponent is trivial, so there is nothing to deinitialize.
        base.deallocate()
    }

    @inline(__always)
    mutating func append(_ component: PathComponent) {
        if count == capacity {
            grow()
        }
        (base + count).initialize(to: component)
        count += 1
    }

    /// Doubles the capacity: out of line, so that `append` stays small enough to inline.
    @inline(never)
    private mutating func grow() {
        let grown = UnsafeMutablePointer<PathComponent>.allocate(capacity: capacity * 2)
        grown.moveInitialize(from: base, count: count)
        base.deallocate()
        base = grown
        capacity *= 2
    }

    /// Removes the components after the first `depth`.
    mutating func truncate(to depth: Int) {
        if count > depth {
            count = depth
        }
    }

    subscript(index: Int) -> PathComponent {
        precondition(0 <= index && index < count)
        return base[index]
    }
}

/// The state that a deserializer shares with the deserializers of the values inside it.
struct ReadState: ~Copyable {
    /// Where the next value starts in the input.
    var offset = 0
    /// The containers the current value is in, outermost first.
    var path = PathStack()
    /// How many arrays and maps the current value is in.
    var depth = 0
    /// The deepest nesting allowed; see `MsgPackDeserializer.maximumDepth`.
    var maximumDepth = 256
}

extension StructurePath {
    /// The path of `components`, whose keys are in `bytes`.
    init(_ components: borrowing PathStack, in bytes: RawSpan) {
        var result: [StructurePath.Component] = []
        for index in 0 ..< components.count {
            switch components[index] {
            case .index(let index):
                result.append(.index(index))
            case .key(let range):
                result.append(Self.keyComponent(bytes.extracting(range)))
            }
        }
        self.init(result)
    }

    /// A string key as `.stringKey`, an integer that fits in `Int` as `.integerKey`, and any other key as the name of
    /// its type in angle brackets, such as `<binary>`.
    private static func keyComponent(_ key: RawSpan) -> StructurePath.Component {
        guard key.byteCount > 0 else {
            return .stringKey("<missing>")
        }
        let byte = key.withUnsafeBytes { $0[0] }
        let typeName = MsgPackScanningDeserializer.typeName(of: byte) ?? "invalid"
        do throws(DeserializationError) {
            switch typeName {
            case "string":
                return .stringKey(
                    try read(key) { deserializer throws(DeserializationError) in
                        try deserializer.deserialize(String.self)
                    })
            case "integer":
                if let value = try? read(
                    key,
                    { deserializer throws(DeserializationError) in
                        try deserializer.deserialize(Int.self)
                    })
                {
                    return .integerKey(value)
                }
                // Larger than Int.max.
                return .stringKey(
                    String(
                        try read(key) { deserializer throws(DeserializationError) in
                            try deserializer.deserialize(UInt64.self)
                        }))
            default:
                break
            }
        } catch {}
        return .stringKey("<\(typeName)>")
    }

    private static func read<T>(
        _ key: RawSpan, _ body: (consuming MsgPackScanningDeserializer) throws(DeserializationError) -> T
    ) throws(DeserializationError) -> T {
        var state = ReadState()
        return try body(MsgPackScanningDeserializer(bytes: key, state: MutableRef(&state)))
    }
}
#endif
