import BenchmarkSupport
import Foundation
import MsgPackBenchmarkCorpora
import XCTest

/// Reads and writes the real-world corpora of MsgPackBenchmarkCorpora: twitter, citm_catalog and canada.
class RealWorldBenchmarks: BenchmarkCase {
    override class var isAbstract: Bool { self == RealWorldBenchmarks.self }
    class var lazy: Bool { false }

    private func corpus(_ name: String) throws -> (RealWorldCorpus, Data) {
        let corpus = try XCTUnwrap(RealWorldCorpus.all.first { $0.name == name })
        let data = try Data(contentsOf: XCTUnwrap(BenchmarkCorpora.url(of: name)))
        return (corpus, data)
    }

    /// Reads the corpus into its model.
    private func decodeModel<S: BenchmarkSubject>(_: S.Type, _ name: String, repeat count: Int) throws {
        let (corpus, data) = try corpus(name)
        let codec = S(lazy: Self.lazy)
        measureBenchmark(repeat: count) {
            blackHole(try corpus.read(codec, data))
        }
    }

    /// Reads the corpus into the version's `AnyCodable`. Only twitter: `AnyCodable` reads the larger corpora too slowly
    /// for the benchmarks to run them, and `DecodeBenchmarks` measures it with a synthetic map.
    private func decodeAny<S: BenchmarkSubject>(_ subject: S.Type, _ name: String, repeat count: Int) throws {
        let (_, data) = try corpus(name)
        measureDecode(subject, S.AnyValue.self, lazy: Self.lazy, from: data, repeat: count)
    }

    func test_canada_model_1_baseline() throws { try decodeModel(Baseline.self, "canada", repeat: 2) }
    func test_canada_model_2_current() throws { try decodeModel(Current.self, "canada", repeat: 2) }
    func test_citmCatalog_model_1_baseline() throws { try decodeModel(Baseline.self, "citm_catalog", repeat: 2) }
    func test_citmCatalog_model_2_current() throws { try decodeModel(Current.self, "citm_catalog", repeat: 2) }
    func test_twitter_anyCodable_1_baseline() throws { try decodeAny(Baseline.self, "twitter", repeat: 5) }
    func test_twitter_anyCodable_2_current() throws { try decodeAny(Current.self, "twitter", repeat: 5) }
    func test_twitter_model_1_baseline() throws { try decodeModel(Baseline.self, "twitter", repeat: 5) }
    func test_twitter_model_2_current() throws { try decodeModel(Current.self, "twitter", repeat: 5) }
}

/// The real-world decode benchmarks with the decoder that scans the whole input first.
final class EagerRealWorldDecodeBenchmarks: RealWorldBenchmarks {}

/// The real-world decode benchmarks with `.lazyScan`.
final class LazyRealWorldDecodeBenchmarks: RealWorldBenchmarks {
    override class var lazy: Bool { true }
}

/// Writes the models that the corpora are read into.
final class RealWorldEncodeBenchmarks: BenchmarkCase {
    private func encodeModel<S: BenchmarkSubject>(_ subject: S.Type, _ name: String, repeat count: Int) throws {
        let corpus = try XCTUnwrap(RealWorldCorpus.all.first { $0.name == name })
        let data = try Data(contentsOf: XCTUnwrap(BenchmarkCorpora.url(of: name)))
        let model = try corpus.read(S(lazy: false), data)
        measureEncode(subject, model, repeat: count)
    }

    func test_canada_1_baseline() throws { try encodeModel(Baseline.self, "canada", repeat: 2) }
    func test_canada_2_current() throws { try encodeModel(Current.self, "canada", repeat: 2) }
    func test_citmCatalog_1_baseline() throws { try encodeModel(Baseline.self, "citm_catalog", repeat: 2) }
    func test_citmCatalog_2_current() throws { try encodeModel(Current.self, "citm_catalog", repeat: 2) }
    func test_twitter_1_baseline() throws { try encodeModel(Baseline.self, "twitter", repeat: 5) }
    func test_twitter_2_current() throws { try encodeModel(Current.self, "twitter", repeat: 5) }
}
