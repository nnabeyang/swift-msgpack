import Foundation

/// The synthetic inputs of the benchmarks.
public enum FixtureID: String, CaseIterable, Sendable {
    case stringMap10
    case stringMap100
    case stringMap1000
    case itemArray10
    case itemArray100
    case itemArray1000
    case nestedMap100x5
    case mixedPayload
    case heterogeneousMap100
}

/// The size and the FNV-1a hash of a fixture's bytes, which pin the fixture: the decode benchmarks of both versions
/// read the bytes that `Current` writes.
public struct FixtureFingerprint: Equatable, Sendable {
    public let count: Int
    public let hash: UInt64

    public init(count: Int, hash: UInt64) {
        self.count = count
        self.hash = hash
    }
}

public enum BenchmarkFixtures {
    public static let expectedFingerprints: [FixtureID: FixtureFingerprint] = [
        .stringMap10: .init(count: 141, hash: 2_262_709_354_201_563_485),
        .stringMap100: .init(count: 1_583, hash: 1_279_009_727_011_058_183),
        .stringMap1000: .init(count: 17_783, hash: 17_558_426_695_207_443_484),
        .itemArray10: .init(count: 251, hash: 12_338_107_628_369_242_234),
        .itemArray100: .init(count: 2_593, hash: 2_399_749_740_286_773_469),
        .itemArray1000: .init(count: 28_637, hash: 8_466_430_610_821_125_520),
        .nestedMap100x5: .init(count: 9_443, hash: 8_095_091_283_856_459_015),
        .mixedPayload: .init(count: 1_619, hash: 235_841_156_044_560_301),
        .heterogeneousMap100: .init(count: 1_171, hash: 13_727_650_408_469_030_313),
    ]

    public static func stringMap(count: Int) -> OrderedStringMap {
        OrderedStringMap(
            entries: (0 ..< count).map { index in
                ("key_\(index)", "value_\(index)")
            }
        )
    }

    public static func itemArray(count: Int) -> [Item] {
        (0 ..< count).map { index in
            Item(id: index, name: "item_\(index)", active: index.isMultiple(of: 2))
        }
    }

    public static func nestedMap(outer: Int, inner: Int) -> OrderedStringMapOfMap {
        OrderedStringMapOfMap(
            entries: (0 ..< outer).map { outerIndex in
                (
                    "entry_\(outerIndex)",
                    (0 ..< inner).map { innerIndex in
                        ("key_\(innerIndex)", "value_\(outerIndex)_\(innerIndex)")
                    }
                )
            }
        )
    }

    public static func mixedPayload<S: BenchmarkSubject>(_: S.Type) -> MixedPayload<S.Timestamp> {
        MixedPayload(
            optional: nil,
            bools: [false, true],
            signed: [Int64.min, -32_769, -32_768, -129, -128, -33, -32, -1, 0, 127, 128, 32_767, 32_768, Int64.max],
            unsigned: [0, 127, 128, 255, 256, 65_535, 65_536, UInt64.max],
            floats: [-Double.greatestFiniteMagnitude, -0.0, 0.0, 1.5, Double.leastNormalMagnitude, Double.greatestFiniteMagnitude],
            shortASCII: "msgpack",
            unicode: String(repeating: "こんにちは🌏", count: 8),
            longString: String(repeating: "swift-msgpack-", count: 48),
            smallData: Data((0 ..< 8).map(UInt8.init)),
            largeData: Data((0 ..< 512).map { UInt8(truncatingIfNeeded: $0) }),
            timestamps: [
                S.timestamp(seconds: 0, nanoseconds: 0),
                S.timestamp(seconds: 1_655_888_192, nanoseconds: 999_999_999),
                S.timestamp(seconds: -1, nanoseconds: 1),
            ]
        )
    }

    public static func heterogeneousMap<S: BenchmarkSubject>(_: S.Type, count: Int) -> OrderedAnyMap<S.AnyValue> {
        OrderedAnyMap(
            entries: (0 ..< count).map { index in
                let value: HeterogeneousValue =
                    switch index % 5 {
                    case 0: .int(index)
                    case 1: .string("value_\(index)")
                    case 2: .bool(index.isMultiple(of: 2))
                    case 3: .double(Double(index) + 0.5)
                    default: .ints([index, index + 1, index + 2])
                    }
                return ("key_\(index)", S.anyValue(value))
            }
        )
    }

    /// The fixture's bytes, as `Current` writes them.
    ///
    /// `Baseline` writes the fixture too, and its bytes are dropped. Casting a value to a protocol, as the encoders do
    /// for each value, looks up the Swift runtime's cache of conformances, which grows as the tests run. A lookup takes
    /// longer for a conformance that the cache got late, when it was fuller, so a version that wrote no fixture would
    /// encode the same values up to 5% slower in the encode benchmarks, which run after the decode benchmarks.
    public static func encoded(_ id: FixtureID) throws -> Data {
        _ = try encoded(id, by: Baseline.self)
        return try encoded(id, by: Current.self)
    }

    private static func encoded<S: BenchmarkSubject>(_ id: FixtureID, by _: S.Type) throws -> Data {
        let encoder = S(lazy: false)
        switch id {
        case .stringMap10:
            return try encoder.encode(stringMap(count: 10))
        case .stringMap100:
            return try encoder.encode(stringMap(count: 100))
        case .stringMap1000:
            return try encoder.encode(stringMap(count: 1_000))
        case .itemArray10:
            return try encoder.encode(itemArray(count: 10))
        case .itemArray100:
            return try encoder.encode(itemArray(count: 100))
        case .itemArray1000:
            return try encoder.encode(itemArray(count: 1_000))
        case .nestedMap100x5:
            return try encoder.encode(nestedMap(outer: 100, inner: 5))
        case .mixedPayload:
            return try encoder.encode(mixedPayload(S.self))
        case .heterogeneousMap100:
            return try encoder.encode(heterogeneousMap(S.self, count: 100))
        }
    }

    public static func validatedEncoded(_ id: FixtureID) throws -> Data {
        let data = try encoded(id)
        let actual = FixtureFingerprint(count: data.count, hash: stableHash(of: data))
        precondition(
            actual == expectedFingerprints[id],
            "Fixture \(id.rawValue) changed: count=\(actual.count), hash=\(actual.hash)"
        )
        return data
    }

    public static func stableHash(of data: Data) -> UInt64 {
        data.reduce(0xCBF2_9CE4_8422_2325) { hash, byte in
            (hash ^ UInt64(byte)) &* 0x0000_0100_0000_01B3
        }
    }
}
