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
    private func decodeModel(_ name: String, repeat count: Int) throws {
        let (corpus, data) = try corpus(name)
        let codec = Codec(lazy: Self.lazy)
        measureBenchmark(repeat: count) {
            blackHole(try corpus.read(codec, data))
        }
    }

    /// Reads the corpus into `AnyCodable`. Only twitter: `AnyCodable` reads the larger corpora too slowly
    /// for the benchmarks to run them, and `DecodeBenchmarks` measures it with a synthetic map.
    private func decodeAny(_ name: String, repeat count: Int) throws {
        let (_, data) = try corpus(name)
        measureDecode(AnyCodable.self, lazy: Self.lazy, from: data, repeat: count)
    }

    func test_canada_model() throws { try decodeModel("canada", repeat: 1) }
    func test_citmCatalog_model() throws { try decodeModel("citm_catalog", repeat: 1) }
    func test_twitter_anyCodable() throws { try decodeAny("twitter", repeat: 1) }
    func test_twitter_model() throws { try decodeModel("twitter", repeat: 5) }
}

/// The real-world decode benchmarks with the decoder that scans the whole input first.
final class EagerRealWorldDecodeBenchmarks: RealWorldBenchmarks {}

/// The real-world decode benchmarks with `.lazyScan`.
final class LazyRealWorldDecodeBenchmarks: RealWorldBenchmarks {
    override class var lazy: Bool { true }
}

/// Writes the models that the corpora are read into.
final class RealWorldEncodeBenchmarks: BenchmarkCase {
    private func encodeModel(_ name: String, repeat count: Int) throws {
        let corpus = try XCTUnwrap(RealWorldCorpus.all.first { $0.name == name })
        let data = try Data(contentsOf: XCTUnwrap(BenchmarkCorpora.url(of: name)))
        let model = try corpus.read(Codec(lazy: false), data)
        measureEncode(model, repeat: count)
    }

    func test_canada() throws { try encodeModel("canada", repeat: 1) }
    func test_citmCatalog() throws { try encodeModel("citm_catalog", repeat: 1) }
    func test_twitter() throws { try encodeModel("twitter", repeat: 5) }
}
