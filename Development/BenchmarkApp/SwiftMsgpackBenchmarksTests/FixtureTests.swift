import BenchmarkSupport
import Foundation
import Testing

/// Checks the synthetic fixtures that the benchmarks read and write, with both versions.
struct FixtureTests {
    @Test(arguments: FixtureID.allCases)
    func fixtureHasItsFingerprint(_ fixture: FixtureID) throws {
        let data = try BenchmarkFixtures.encoded(fixture)
        let fingerprint = FixtureFingerprint(count: data.count, hash: BenchmarkFixtures.stableHash(of: data))
        #expect(fingerprint == BenchmarkFixtures.expectedFingerprints[fixture])
    }

    @Test(arguments: [false, true])
    func currentRoundTripsTheFixtures(lazy: Bool) throws {
        try roundTripFixtures(Current(lazy: lazy))
    }

    @Test(arguments: [false, true])
    func baselineRoundTripsTheFixtures(lazy: Bool) throws {
        try roundTripFixtures(Baseline(lazy: lazy))
    }

    @Test(arguments: [false, true])
    func currentDecodesThePickedFields(lazy: Bool) throws {
        try decodePickedFields(Current(lazy: lazy))
    }

    @Test(arguments: [false, true])
    func baselineDecodesThePickedFields(lazy: Bool) throws {
        try decodePickedFields(Baseline(lazy: lazy))
    }

    /// The SwiftSerialization trait, which `SerializationDecodeBenchmarks` measures, reads what `Current` reads.
    @Test
    func serializationReadsWhatCurrentReads() throws {
        let codec = Current(lazy: false)
        for fixture in [FixtureID.stringMap10, .stringMap100, .stringMap1000] {
            let data = try BenchmarkFixtures.encoded(fixture)
            #expect(try deserializeWithSerialization([String: String].self, from: data) == codec.decode([String: String].self, from: data))
        }
        let nested = try BenchmarkFixtures.encoded(.nestedMap100x5)
        #expect(
            try deserializeWithSerialization([String: [String: String]].self, from: nested)
                == codec.decode([String: [String: String]].self, from: nested))

        let map = try BenchmarkFixtures.encoded(.stringMap1000)
        func expectPicks<Count: PickCount>(_: Count.Type) throws {
            let picked = try codec.decode(PartialPick<Count>.self, from: map).entries
            #expect(try deserializeWithSerialization(SerializationPartialPick<Count>.self, from: map).entries == picked)
            #expect(try deserializeWithSerialization(SerializationPartialPickFields<Count>.self, from: map).entries == picked)
            #expect(try deserializeWithSerialization(SerializationPartialPickStop<Count>.self, from: map).entries == picked)
            #expect(try deserializeWithSerialization(SerializationPartialPickFieldsStop<Count>.self, from: map).entries == picked)
        }
        try expectPicks(Pick3.self)
        try expectPicks(Pick30.self)
        try expectPicks(Pick100.self)
    }

    private func roundTripFixtures<S: BenchmarkSubject>(_ codec: S) throws {
        for size in [10, 100, 1_000] {
            let mapData = try codec.encode(BenchmarkFixtures.stringMap(count: size))
            let map = try codec.decode([String: String].self, from: mapData)
            #expect(map.count == size)
            #expect(map["key_0"] == "value_0")
            #expect(map["key_\(size - 1)"] == "value_\(size - 1)")

            let items = BenchmarkFixtures.itemArray(count: size)
            #expect(try codec.decode([Item].self, from: codec.encode(items)) == items)
        }

        let mixed = BenchmarkFixtures.mixedPayload(S.self)
        #expect(try codec.decode(MixedPayload<S.Timestamp>.self, from: codec.encode(mixed)) == mixed)

        let nestedData = try codec.encode(BenchmarkFixtures.nestedMap(outer: 100, inner: 5))
        let nested = try codec.decode([String: [String: String]].self, from: nestedData)
        #expect(nested.count == 100)
        #expect(nested["entry_99"]?["key_4"] == "value_99_4")

        let heterogeneousData = try codec.encode(BenchmarkFixtures.heterogeneousMap(S.self, count: 100))
        #expect(S.mapCount(of: try codec.decode(S.AnyValue.self, from: heterogeneousData)) == 100)
    }

    private func decodePickedFields<S: BenchmarkSubject>(_ codec: S) throws {
        let data = try BenchmarkFixtures.encoded(.stringMap1000)
        #expect(try codec.decode(PartialPick<Pick3>.self, from: data).entries.count == 3)
        #expect(try codec.decode(PartialPick<Pick30>.self, from: data).entries.count == 30)
        let pick100 = try codec.decode(PartialPick<Pick100>.self, from: data)
        #expect(pick100.entries.count == 100)
        #expect(pick100.entries["key_99"] == "value_99")
    }
}
