import BenchmarkSupport
import Foundation
import XCTest

/// Encodes the values of the synthetic fixtures.
final class EncodeBenchmarks: BenchmarkCase {
    private func encodeMaps(count: Int, repeat repeatCount: Int) {
        measureEncode(BenchmarkFixtures.stringMap(count: count), repeat: repeatCount)
    }

    private func encodeItems(count: Int, repeat repeatCount: Int) {
        measureEncode(BenchmarkFixtures.itemArray(count: count), repeat: repeatCount)
    }

    private func encodeNested() {
        measureEncode(BenchmarkFixtures.nestedMap(outer: 100, inner: 5), repeat: 50)
    }

    private func encodeMixed() {
        measureEncode(BenchmarkFixtures.mixedPayload(), repeat: 1_000)
    }

    private func encodeAnyMap() {
        measureEncode(BenchmarkFixtures.heterogeneousMap(count: 100), repeat: 200)
    }

    func test_anyCodableMap_100() { encodeAnyMap() }
    func test_itemArray_0010() { encodeItems(count: 10, repeat: 2_000) }
    func test_itemArray_0100() { encodeItems(count: 100, repeat: 200) }
    func test_itemArray_1000() { encodeItems(count: 1_000, repeat: 20) }
    func test_map_0010() { encodeMaps(count: 10, repeat: 4_000) }
    func test_map_0100() { encodeMaps(count: 100, repeat: 400) }
    func test_map_1000() { encodeMaps(count: 1_000, repeat: 40) }
    func test_mixedPayload() { encodeMixed() }
    func test_nestedMap_100x5() { encodeNested() }
}
