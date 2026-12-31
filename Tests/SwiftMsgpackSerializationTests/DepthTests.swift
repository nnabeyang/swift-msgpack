#if MSGPACK_SERIALIZATION
import Foundation
import SwiftMsgpack
import Serialization
import Testing

/// Runs `body` on a thread with an 8 MB stack. Reading `MsgPackValue` takes stack for each level, and a debug build
/// takes more than the 512 KB of the threads swift-testing runs tests on.
func onLargeStack(_ body: @escaping @Sendable () -> Void) {
    let done = DispatchSemaphore(value: 0)
    let thread = Thread {
        body()
        done.signal()
    }
    thread.stackSize = 8 << 20
    thread.start()
    done.wait()
}

struct DepthTests {
    /// `levels` arrays, each holding the next, with an empty array innermost.
    private func nestedArrays(_ levels: Int) -> String {
        String(repeating: "91", count: levels - 1) + "90"
    }

    private func read<T: CommonDeserializable>(
        _: T.Type, _ input: String, maximumDepth: Int? = nil
    ) throws(DeserializationError) -> T {
        let bytes = [UInt8](hex: input)
        let deserializer = maximumDepth.map { MsgPackDeserializer(maximumDepth: $0) } ?? MsgPackDeserializer()
        return try deserializer.deserialize(T.self, from: bytes.span.bytes)
    }

    private func tooDeep<T: CommonDeserializable>(
        _: T.Type, _ input: String, maximumDepth: Int? = nil, path: String? = nil,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        do throws(DeserializationError) {
            let actual = try read(T.self, input, maximumDepth: maximumDepth)
            Issue.record("expected dataCorrupted, got \(actual)", sourceLocation: sourceLocation)
        } catch {
            guard case .dataCorrupted = error.kind else {
                Issue.record("expected dataCorrupted, got \(error)", sourceLocation: sourceLocation)
                return
            }
            if let path {
                #expect(error.structurePath?.description == path, sourceLocation: sourceLocation)
            }
        }
    }

    @Test func defaultMaximumDepth() {
        #expect(MsgPackDeserializer().maximumDepth == 256)
        onLargeStack {
            var value = MsgPackValue.array([])
            for _ in 1 ..< 256 {
                value = .array([value])
            }
            #expect((try? read(MsgPackValue.self, nestedArrays(256))) == value)
            tooDeep(MsgPackValue.self, nestedArrays(257), path: String(repeating: "[0]", count: 256))
            tooDeep([MsgPackValue].self, nestedArrays(257))
            // A larger maximum.
            #expect((try? read(MsgPackValue.self, nestedArrays(1000), maximumDepth: 1000)) != nil)
            tooDeep(MsgPackValue.self, nestedArrays(1001), maximumDepth: 1000)
        }
    }

    @Test func skippedValuesCount() throws {
        // {"X": 1, "Y": 2, "Z": <nested arrays>}: "Z" is skipped.
        let prefix = "83a15801a15902a15a"
        #expect(try read(Pair<Int8>.self, prefix + nestedArrays(255)) == Pair(X: 1, Y: 2))
        // With the struct, 257 levels.
        tooDeep(Pair<Int8>.self, prefix + nestedArrays(256))
        // Skipping uses no stack, so it can go much deeper.
        #expect(
            try read(Pair<Int8>.self, prefix + nestedArrays(99_999), maximumDepth: 100_000) == Pair(X: 1, Y: 2))
        // A map is skipped the same way: {"X": 1, "Y": 2, "Z": {1: {1: {}}}}, four levels with the struct.
        #expect(try read(Pair<Int8>.self, prefix + "8101810180", maximumDepth: 4) == Pair(X: 1, Y: 2))
        // A skipped value doesn't add to the path.
        tooDeep(Pair<Int8>.self, prefix + "8101810180", maximumDepth: 3, path: "Z")
        // Skipped by finish() and by skip(): {"k": 1, "x": [[]]}, three levels with the map.
        #expect(try read(FirstPair.self, "82a16b01a178" + nestedArrays(2), maximumDepth: 3) == FirstPair(key: "k", value: 1))
        tooDeep(FirstPair.self, "82a16b01a178" + nestedArrays(2), maximumDepth: 2)
        tooDeep(Skipped.self, nestedArrays(3), maximumDepth: 2)
        #expect(try read(Skipped.self, nestedArrays(2), maximumDepth: 2) == Skipped())
    }

    @Test func customMaximumDepth() throws {
        #expect(try read([[Int8]].self, "919101", maximumDepth: 2) == [[1]])
        tooDeep([[[Int8]]].self, "91919101", maximumDepth: 2, path: "[0][0]")
        // {"name": "a", "pair": {"X": 1, "Y": 2}}
        let nested = "82a46e616d65a161a47061697282a15801a15902"
        #expect(try read(Nested.self, nested, maximumDepth: 2) == Nested(name: "a", pair: Pair(X: 1, Y: 2)))
        tooDeep([Nested].self, "91" + nested, maximumDepth: 2, path: "[0].pair")
    }

    @Test func zeroMaximumDepth() throws {
        #expect(try read(Int8.self, "01", maximumDepth: 0) == 1)
        #expect(try read(MsgPackValue.self, "a161", maximumDepth: 0) == "a")
        tooDeep([Int8].self, "90", maximumDepth: 0, path: "")
        tooDeep([String: Int8].self, "80", maximumDepth: 0)
        tooDeep(Empty.self, "80", maximumDepth: 0)
    }

    @Test func depthReturnsAfterEachContainer() throws {
        // 512 elements, each an array of one integer: the depth goes back after each.
        let elements = [[Int8]](repeating: [1], count: 512)
        let input = "dc0200" + String(repeating: "9101", count: 512)
        #expect(try read([[Int8]].self, input, maximumDepth: 2) == elements)
        #expect(try read(MsgPackValue.self, input, maximumDepth: 2) == .array(.init(repeating: [1], count: 512)))
        // Values that aren't read are skipped: [{"X": 1, "b": [[1]], "Y": 2, "c": [[1]]}] twice.
        let pairs = "84a15801a162919101a15902a163919101"
        #expect(try read([Pair<Int8>].self, "92" + pairs + pairs, maximumDepth: 4) == [Pair(X: 1, Y: 2), Pair(X: 1, Y: 2)])
        tooDeep([Pair<Int8>].self, "92" + pairs + pairs, maximumDepth: 3)
    }
}
#endif
