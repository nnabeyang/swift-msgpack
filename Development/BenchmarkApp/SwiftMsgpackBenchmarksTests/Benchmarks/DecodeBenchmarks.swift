import BenchmarkSupport
import Foundation
import XCTest

/// Decodes the synthetic fixtures, which both versions read as `Current` writes them.
class DecodeBenchmarks: BenchmarkCase {
    override class var isAbstract: Bool { self == DecodeBenchmarks.self }
    class var lazy: Bool { false }

    /// `.lazyScan` reads only the picked fields, about five times as fast as the eager decoder, so it runs the partial
    /// decodes more times to keep each iteration long enough to measure.
    private static var partialRepeat: Int { lazy ? 1_000 : 250 }

    private func decode<S: BenchmarkSubject, T: Decodable>(
        _ subject: S.Type, _ type: T.Type, _ fixture: FixtureID, repeat count: Int
    ) {
        do {
            let data = try BenchmarkFixtures.encoded(fixture)
            measureDecode(subject, type, lazy: Self.lazy, from: data, repeat: count)
        } catch {
            XCTFail("\(error)")
        }
    }

    private func decodeMixed<S: BenchmarkSubject>(_ subject: S.Type, repeat count: Int) {
        decode(subject, MixedPayload<S.Timestamp>.self, .mixedPayload, repeat: count)
    }

    private func decodeAnyMap<S: BenchmarkSubject>(_ subject: S.Type, repeat count: Int) {
        decode(subject, S.AnyValue.self, .heterogeneousMap100, repeat: count)
    }

    func test_anyCodableMap_100_1_baseline() { decodeAnyMap(Baseline.self, repeat: 20) }
    func test_anyCodableMap_100_2_current() { decodeAnyMap(Current.self, repeat: 20) }
    func test_itemArray_0010_1_baseline() { decode(Baseline.self, [Item].self, .itemArray10, repeat: 2_000) }
    func test_itemArray_0010_2_current() { decode(Current.self, [Item].self, .itemArray10, repeat: 2_000) }
    func test_itemArray_0100_1_baseline() { decode(Baseline.self, [Item].self, .itemArray100, repeat: 200) }
    func test_itemArray_0100_2_current() { decode(Current.self, [Item].self, .itemArray100, repeat: 200) }
    func test_itemArray_1000_1_baseline() { decode(Baseline.self, [Item].self, .itemArray1000, repeat: 20) }
    func test_itemArray_1000_2_current() { decode(Current.self, [Item].self, .itemArray1000, repeat: 20) }
    func test_map_0010_1_baseline() { decode(Baseline.self, [String: String].self, .stringMap10, repeat: 2_000) }
    func test_map_0010_2_current() { decode(Current.self, [String: String].self, .stringMap10, repeat: 2_000) }
    func test_map_0100_1_baseline() { decode(Baseline.self, [String: String].self, .stringMap100, repeat: 200) }
    func test_map_0100_2_current() { decode(Current.self, [String: String].self, .stringMap100, repeat: 200) }
    func test_map_1000_1_baseline() { decode(Baseline.self, [String: String].self, .stringMap1000, repeat: 20) }
    func test_map_1000_2_current() { decode(Current.self, [String: String].self, .stringMap1000, repeat: 20) }
    func test_mixedPayload_1_baseline() { decodeMixed(Baseline.self, repeat: 1_000) }
    func test_mixedPayload_2_current() { decodeMixed(Current.self, repeat: 1_000) }
    func test_nestedMap_100x5_1_baseline() {
        decode(Baseline.self, [String: [String: String]].self, .nestedMap100x5, repeat: 50)
    }
    func test_nestedMap_100x5_2_current() {
        decode(Current.self, [String: [String: String]].self, .nestedMap100x5, repeat: 50)
    }
    func test_partialMap_003of1000_1_baseline() {
        decode(Baseline.self, PartialPick<Pick3>.self, .stringMap1000, repeat: Self.partialRepeat)
    }
    func test_partialMap_003of1000_2_current() {
        decode(Current.self, PartialPick<Pick3>.self, .stringMap1000, repeat: Self.partialRepeat)
    }
    func test_partialMap_030of1000_1_baseline() {
        decode(Baseline.self, PartialPick<Pick30>.self, .stringMap1000, repeat: Self.partialRepeat)
    }
    func test_partialMap_030of1000_2_current() {
        decode(Current.self, PartialPick<Pick30>.self, .stringMap1000, repeat: Self.partialRepeat)
    }
    func test_partialMap_100of1000_1_baseline() {
        decode(Baseline.self, PartialPick<Pick100>.self, .stringMap1000, repeat: Self.partialRepeat)
    }
    func test_partialMap_100of1000_2_current() {
        decode(Current.self, PartialPick<Pick100>.self, .stringMap1000, repeat: Self.partialRepeat)
    }
}

/// The decode benchmarks with the decoder that scans the whole input first.
final class EagerDecodeBenchmarks: DecodeBenchmarks {}

/// The decode benchmarks with `.lazyScan`.
final class LazyDecodeBenchmarks: DecodeBenchmarks {
    override class var lazy: Bool { true }
}
