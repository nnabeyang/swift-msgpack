import BenchmarkSupport
import Foundation
import Serialization
import XCTest

/// Decodes the synthetic fixtures with the working tree's SwiftSerialization trait, which the baseline doesn't have.
///
/// Its benchmarks aren't pairs of versions: `test_<name>_3_serialization` and `test_<name>_4_serializationFields` are
/// compared with `test_<name>_2_current` of `EagerDecodeBenchmarks` and `LazyDecodeBenchmarks` in the same run.
/// `_4_serializationFields` matches the keys as bytes rather than as `String`s, as the fields of a
/// `@CommonDeserializable` struct are matched. `_5_serializationStop` and `_6_serializationFieldsStop` are those two that
/// stop reading keys once they have all they want and let `finish()` skip the rest, as `.lazyScan` stops looking.
final class SerializationDecodeBenchmarks: BenchmarkCase {
    private func decode<T: CommonDeserializable>(_ type: T.Type, _ fixture: FixtureID, repeat count: Int) {
        do {
            let data = try BenchmarkFixtures.encoded(fixture)
            measureBenchmark(repeat: count) {
                blackHole(try deserializeWithSerialization(type, from: data))
            }
        } catch {
            XCTFail("\(error)")
        }
    }

    func test_map_0010_3_serialization() { decode([String: String].self, .stringMap10, repeat: 2_000) }
    func test_map_0100_3_serialization() { decode([String: String].self, .stringMap100, repeat: 200) }
    func test_map_1000_3_serialization() { decode([String: String].self, .stringMap1000, repeat: 20) }
    func test_nestedMap_100x5_3_serialization() {
        decode([String: [String: String]].self, .nestedMap100x5, repeat: 50)
    }
    func test_partialMap_003of1000_3_serialization() {
        decode(SerializationPartialPick<Pick3>.self, .stringMap1000, repeat: 1_000)
    }
    func test_partialMap_003of1000_4_serializationFields() {
        decode(SerializationPartialPickFields<Pick3>.self, .stringMap1000, repeat: 1_000)
    }
    func test_partialMap_003of1000_5_serializationStop() {
        decode(SerializationPartialPickStop<Pick3>.self, .stringMap1000, repeat: 1_000)
    }
    func test_partialMap_003of1000_6_serializationFieldsStop() {
        decode(SerializationPartialPickFieldsStop<Pick3>.self, .stringMap1000, repeat: 1_000)
    }
    func test_partialMap_030of1000_3_serialization() {
        decode(SerializationPartialPick<Pick30>.self, .stringMap1000, repeat: 1_000)
    }
    func test_partialMap_030of1000_4_serializationFields() {
        decode(SerializationPartialPickFields<Pick30>.self, .stringMap1000, repeat: 1_000)
    }
    func test_partialMap_030of1000_5_serializationStop() {
        decode(SerializationPartialPickStop<Pick30>.self, .stringMap1000, repeat: 1_000)
    }
    func test_partialMap_030of1000_6_serializationFieldsStop() {
        decode(SerializationPartialPickFieldsStop<Pick30>.self, .stringMap1000, repeat: 1_000)
    }
    func test_partialMap_100of1000_3_serialization() {
        decode(SerializationPartialPick<Pick100>.self, .stringMap1000, repeat: 1_000)
    }
    func test_partialMap_100of1000_4_serializationFields() {
        decode(SerializationPartialPickFields<Pick100>.self, .stringMap1000, repeat: 1_000)
    }
    func test_partialMap_100of1000_5_serializationStop() {
        decode(SerializationPartialPickStop<Pick100>.self, .stringMap1000, repeat: 1_000)
    }
    func test_partialMap_100of1000_6_serializationFieldsStop() {
        decode(SerializationPartialPickFieldsStop<Pick100>.self, .stringMap1000, repeat: 1_000)
    }
}
