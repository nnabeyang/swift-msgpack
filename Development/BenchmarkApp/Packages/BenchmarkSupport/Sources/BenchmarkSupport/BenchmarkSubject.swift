import Foundation
@_exported import RealWorldModels

/// A version of swift-msgpack that the benchmarks measure: `Current`, the working tree's, or `Baseline`, the one
/// `scripts/prepare-baseline.sh` extracted. The benchmarks run the same code on both in the same run, so that the
/// difference between the machines that run the benchmarks doesn't reach the comparison. They use only the API that
/// both versions have.
public protocol BenchmarkSubject: MsgPackCodec {
    /// The version's `MsgPackTimestamp`.
    associatedtype Timestamp: Codable & Equatable
    /// The version's `AnyCodable`.
    associatedtype AnyValue: Codable & Hashable

    /// The name of the version in the names of the benchmarks.
    static var version: String { get }

    /// A codec whose decoder scans the input lazily (`.lazyScan`) or eagerly.
    init(lazy: Bool)

    static func timestamp(seconds: Int64, nanoseconds: Int32) -> Timestamp
    static func anyValue(_ value: HeterogeneousValue) -> AnyValue
    /// The number of pairs, if the value is a map.
    static func mapCount(of value: AnyValue) -> Int?
}

/// A value of a heterogeneous map, for `BenchmarkSubject.anyValue(_:)`.
public enum HeterogeneousValue: Sendable {
    case int(Int)
    case string(String)
    case bool(Bool)
    case double(Double)
    case ints([Int])
}
