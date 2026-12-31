#if MSGPACK_SERIALIZATION
// For malloc, realloc and free.
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#elseif os(WASI)
import WASILibc
#endif

/// The bytes a serializer writes: a growable buffer in memory of its own.
///
/// It isn't an `Array`, since every append to an `Array` checks its uniqueness and goes through generic code that the
/// optimizer left unspecialized in wasm: appending and growing took half the time of writing an array of numbers.
///
/// The memory comes from `malloc` and grows with `realloc`, which can extend a large block where it is, or move its
/// pages, rather than copy the bytes into memory newly given by the system: writing twitter raised the peak resident
/// memory by about 260 KB, against 450 KB when growing into a new allocation.
struct OutputBuffer: ~Copyable {
    private var base: UnsafeMutableRawPointer
    private var capacity: Int
    /// The number of bytes written.
    private(set) var count = 0

    init() {
        capacity = 256
        guard let base = malloc(capacity) else { fatalError("out of memory") }
        self.base = base
    }

    deinit {
        free(base)
    }

    /// Makes room for `n` more bytes.
    @inline(__always)
    mutating func reserve(_ n: Int) {
        if capacity - count < n {
            grow(toAtLeast: count + n)
        }
    }

    /// At least doubles the capacity, keeping the bytes written: out of line, so that the appends stay small enough to
    /// inline.
    @inline(never)
    private mutating func grow(toAtLeast minimum: Int) {
        let newCapacity = max(capacity * 2, minimum)
        guard let grown = realloc(base, newCapacity) else { fatalError("out of memory") }
        base = grown
        capacity = newCapacity
    }

    @inline(__always)
    mutating func append(_ byte: UInt8) {
        reserve(1)
        base.storeBytes(of: byte, toByteOffset: count, as: UInt8.self)
        count += 1
    }

    /// Appends a marker byte and `value`, most significant byte first, with one check of the capacity.
    @inline(__always)
    mutating func append<T: FixedWidthInteger>(_ marker: UInt8, bigEndian value: T) {
        let size = MemoryLayout<T>.size
        reserve(1 + size)
        base.storeBytes(of: marker, toByteOffset: count, as: UInt8.self)
        // storeBytes(of:toByteOffset:as:) doesn't need the offset to be aligned.
        base.storeBytes(of: value.bigEndian, toByteOffset: count + 1, as: T.self)
        count += 1 + size
    }

    /// Appends `value`, most significant byte first.
    @inline(__always)
    mutating func append<T: FixedWidthInteger>(bigEndian value: T) {
        let size = MemoryLayout<T>.size
        reserve(size)
        base.storeBytes(of: value.bigEndian, toByteOffset: count, as: T.self)
        count += size
    }

    @inline(__always)
    mutating func append(_ bytes: RawSpan) {
        let n = bytes.byteCount
        guard n > 0 else {
            return
        }
        reserve(n)
        bytes.withUnsafeBytes { source in
            (base + count).copyMemory(from: source.baseAddress!, byteCount: n)
        }
        count += n
    }

    /// Moves the bytes written after the `contentsCount` bytes at `start` in front of them: a header that was written
    /// once the contents it counts were. `[contents][header]` becomes `[header][contents]`.
    mutating func moveHeaderInFront(of contentsCount: Int, at start: Int) {
        let headerCount = count - start - contentsCount
        precondition(start >= 0 && contentsCount >= 0 && headerCount >= 0)
        guard headerCount > 0, contentsCount > 0 else {
            return
        }
        // The header is at most 5 bytes, so it waits on the stack while the contents move.
        withUnsafeTemporaryAllocation(byteCount: headerCount, alignment: 1) { header in
            header.baseAddress!.copyMemory(from: base + start + contentsCount, byteCount: headerCount)
            // The ranges overlap; moveInitializeMemory moves like memmove.
            let contents = (base + start).assumingMemoryBound(to: UInt8.self)
            (base + start + headerCount).moveInitializeMemory(as: UInt8.self, from: contents, count: contentsCount)
            (base + start).copyMemory(from: header.baseAddress!, byteCount: headerCount)
        }
    }

    var bytes: RawSpan {
        @_lifetime(borrow self)
        get {
            let span = unsafe RawSpan(_unsafeStart: UnsafeRawPointer(base), byteCount: count)
            return unsafe _overrideLifetime(span, borrowing: self)
        }
    }
}
#endif
