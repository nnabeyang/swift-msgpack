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
