import BenchmarkSupport
import Foundation
import XCTest

/// Decodes the synthetic fixtures, as `MsgPackEncoder` writes them.
class DecodeBenchmarks: BenchmarkCase {
    override class var isAbstract: Bool { self == DecodeBenchmarks.self }
    class var lazy: Bool { false }

    /// `.lazyScan` reads only the picked fields, about five times as fast as the eager decoder, so it runs the partial
    /// decodes more times to keep each iteration long enough to measure.
    private static var partialRepeat: Int { lazy ? 1_000 : 250 }

    private func decode<T: Decodable>(
        _ type: T.Type, _ fixture: FixtureID, repeat count: Int
    ) {
        do {
            let data = try BenchmarkFixtures.encoded(fixture)
            measureDecode(type, lazy: Self.lazy, from: data, repeat: count)
        } catch {
            XCTFail("\(error)")
        }
    }

    private func decodeMixed(repeat count: Int) {
        decode(MixedPayload.self, .mixedPayload, repeat: count)
    }

    private func decodeAnyMap(repeat count: Int) {
        decode(AnyCodable.self, .heterogeneousMap100, repeat: count)
    }

    func test_anyCodableMap_100() { decodeAnyMap(repeat: 20) }
    func test_itemArray_0010() { decode([Item].self, .itemArray10, repeat: 2_000) }
    func test_itemArray_0100() { decode([Item].self, .itemArray100, repeat: 200) }
    func test_itemArray_1000() { decode([Item].self, .itemArray1000, repeat: 20) }
    func test_map_0010() { decode([String: String].self, .stringMap10, repeat: 2_000) }
    func test_map_0100() { decode([String: String].self, .stringMap100, repeat: 200) }
    func test_map_1000() { decode([String: String].self, .stringMap1000, repeat: 20) }
    func test_mixedPayload() { decodeMixed(repeat: 1_000) }
    func test_nestedMap_100x5() {
        decode([String: [String: String]].self, .nestedMap100x5, repeat: 50)
    }
    func test_partialMap_003of1000() {
        decode(PartialPick<Pick3>.self, .stringMap1000, repeat: Self.partialRepeat)
    }
    func test_partialMap_030of1000() {
        decode(PartialPick<Pick30>.self, .stringMap1000, repeat: Self.partialRepeat)
    }
    func test_partialMap_100of1000() {
        decode(PartialPick<Pick100>.self, .stringMap1000, repeat: Self.partialRepeat)
    }
}

/// The decode benchmarks with the decoder that scans the whole input first.
final class EagerDecodeBenchmarks: DecodeBenchmarks {}

/// The decode benchmarks with `.lazyScan`.
final class LazyDecodeBenchmarks: DecodeBenchmarks {
    override class var lazy: Bool { true }
}
