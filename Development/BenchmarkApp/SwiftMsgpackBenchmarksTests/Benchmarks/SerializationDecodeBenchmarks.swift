import BenchmarkSupport
import Foundation
import Serialization
import XCTest

/// Decodes the synthetic fixtures with the SwiftSerialization trait.
///
/// Compare `test_<name>_serialization` and the variants after it with `test_<name>` of `EagerDecodeBenchmarks` and
/// `LazyDecodeBenchmarks`. `serializationFields` matches the keys as bytes rather than as `String`s, as the fields of a
/// `@CommonDeserializable` struct are matched. `serializationStop` and `serializationFieldsStop` are the two that stop
/// reading keys once they have all they want and let `finish()` skip the rest, as `.lazyScan` stops looking.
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

    func test_map_0010_serialization() { decode([String: String].self, .stringMap10, repeat: 2_000) }
    func test_map_0100_serialization() { decode([String: String].self, .stringMap100, repeat: 200) }
    func test_map_1000_serialization() { decode([String: String].self, .stringMap1000, repeat: 20) }
    func test_nestedMap_100x5_serialization() {
        decode([String: [String: String]].self, .nestedMap100x5, repeat: 50)
    }
    func test_partialMap_003of1000_serialization() {
        decode(SerializationPartialPick<Pick3>.self, .stringMap1000, repeat: 1_000)
    }
    func test_partialMap_003of1000_serializationFields() {
        decode(SerializationPartialPickFields<Pick3>.self, .stringMap1000, repeat: 1_000)
    }
    func test_partialMap_003of1000_serializationStop() {
        decode(SerializationPartialPickStop<Pick3>.self, .stringMap1000, repeat: 1_000)
    }
    func test_partialMap_003of1000_serializationFieldsStop() {
        decode(SerializationPartialPickFieldsStop<Pick3>.self, .stringMap1000, repeat: 1_000)
    }
    func test_partialMap_030of1000_serialization() {
        decode(SerializationPartialPick<Pick30>.self, .stringMap1000, repeat: 1_000)
    }
    func test_partialMap_030of1000_serializationFields() {
        decode(SerializationPartialPickFields<Pick30>.self, .stringMap1000, repeat: 1_000)
    }
    func test_partialMap_030of1000_serializationStop() {
        decode(SerializationPartialPickStop<Pick30>.self, .stringMap1000, repeat: 1_000)
    }
    func test_partialMap_030of1000_serializationFieldsStop() {
        decode(SerializationPartialPickFieldsStop<Pick30>.self, .stringMap1000, repeat: 1_000)
    }
    func test_partialMap_100of1000_serialization() {
        decode(SerializationPartialPick<Pick100>.self, .stringMap1000, repeat: 1_000)
    }
    func test_partialMap_100of1000_serializationFields() {
        decode(SerializationPartialPickFields<Pick100>.self, .stringMap1000, repeat: 1_000)
    }
    func test_partialMap_100of1000_serializationStop() {
        decode(SerializationPartialPickStop<Pick100>.self, .stringMap1000, repeat: 1_000)
    }
    func test_partialMap_100of1000_serializationFieldsStop() {
        decode(SerializationPartialPickFieldsStop<Pick100>.self, .stringMap1000, repeat: 1_000)
    }
}
