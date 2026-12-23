import BenchmarkSupport
import Foundation
import MsgPackBenchmarkCorpora
import Testing

/// Checks that the decoder reads the real-world corpora into their models as the same values with `.lazyScan` and without
/// it, and that the encoder writes them back.
struct RealWorldTests {
    @Test(arguments: RealWorldCorpus.all.map(\.name))
    func lazyAndEagerDecodersReadTheSameValue(name: String) throws {
        let corpus = try #require(RealWorldCorpus.all.first { $0.name == name })
        let data = try Data(contentsOf: #require(BenchmarkCorpora.url(of: name)))
        #expect(try encodesAsSameJSON(corpus.read(Codec(lazy: true), data), corpus.read(Codec(lazy: false), data)))
    }

    @Test(arguments: RealWorldCorpus.all.map(\.name))
    func encoderWritesWhatTheDecoderReads(name: String) throws {
        let corpus = try #require(RealWorldCorpus.all.first { $0.name == name })
        let data = try Data(contentsOf: #require(BenchmarkCorpora.url(of: name)))
        let codec = Codec(lazy: false)
        let value = try corpus.read(codec, data)
        #expect(try encodesAsSameJSON(corpus.read(codec, codec.encode(value)), value))
    }
}
