import BenchmarkSupport
import Foundation
import XCTest

/// Encodes the values of the synthetic fixtures.
final class EncodeBenchmarks: BenchmarkCase {
    private func encodeMaps<S: BenchmarkSubject>(_ subject: S.Type, count: Int, repeat repeatCount: Int) {
        measureEncode(subject, BenchmarkFixtures.stringMap(count: count), repeat: repeatCount)
    }

    private func encodeItems<S: BenchmarkSubject>(_ subject: S.Type, count: Int, repeat repeatCount: Int) {
        measureEncode(subject, BenchmarkFixtures.itemArray(count: count), repeat: repeatCount)
    }

    private func encodeNested<S: BenchmarkSubject>(_ subject: S.Type) {
        measureEncode(subject, BenchmarkFixtures.nestedMap(outer: 100, inner: 5), repeat: 50)
    }

    private func encodeMixed<S: BenchmarkSubject>(_ subject: S.Type) {
        measureEncode(subject, BenchmarkFixtures.mixedPayload(S.self), repeat: 1_000)
    }

    private func encodeAnyMap<S: BenchmarkSubject>(_ subject: S.Type) {
        measureEncode(subject, BenchmarkFixtures.heterogeneousMap(S.self, count: 100), repeat: 200)
    }

    func test_anyCodableMap_100_1_baseline() { encodeAnyMap(Baseline.self) }
    func test_anyCodableMap_100_2_current() { encodeAnyMap(Current.self) }
    func test_itemArray_0010_1_baseline() { encodeItems(Baseline.self, count: 10, repeat: 2_000) }
    func test_itemArray_0010_2_current() { encodeItems(Current.self, count: 10, repeat: 2_000) }
    func test_itemArray_0100_1_baseline() { encodeItems(Baseline.self, count: 100, repeat: 200) }
    func test_itemArray_0100_2_current() { encodeItems(Current.self, count: 100, repeat: 200) }
    func test_itemArray_1000_1_baseline() { encodeItems(Baseline.self, count: 1_000, repeat: 20) }
    func test_itemArray_1000_2_current() { encodeItems(Current.self, count: 1_000, repeat: 20) }
    func test_map_0010_1_baseline() { encodeMaps(Baseline.self, count: 10, repeat: 2_000) }
    func test_map_0010_2_current() { encodeMaps(Current.self, count: 10, repeat: 2_000) }
    func test_map_0100_1_baseline() { encodeMaps(Baseline.self, count: 100, repeat: 200) }
    func test_map_0100_2_current() { encodeMaps(Current.self, count: 100, repeat: 200) }
    func test_map_1000_1_baseline() { encodeMaps(Baseline.self, count: 1_000, repeat: 20) }
    func test_map_1000_2_current() { encodeMaps(Current.self, count: 1_000, repeat: 20) }
    func test_mixedPayload_1_baseline() { encodeMixed(Baseline.self) }
    func test_mixedPayload_2_current() { encodeMixed(Current.self) }
    func test_nestedMap_100x5_1_baseline() { encodeNested(Baseline.self) }
    func test_nestedMap_100x5_2_current() { encodeNested(Current.self) }
}
