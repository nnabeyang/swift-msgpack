import BenchmarkSupport
import Foundation
import MsgPackBenchmarkCorpora
import Testing

/// Checks that both versions read the real-world corpora into their models as the same values, and write them back.
struct RealWorldTests {
    @Test(arguments: RealWorldCorpus.all.map(\.name))
    func bothVersionsReadTheSameValue(name: String) throws {
        let corpus = try #require(RealWorldCorpus.all.first { $0.name == name })
        let data = try Data(contentsOf: #require(BenchmarkCorpora.url(of: name)))
        let current = try corpus.read(Current(lazy: false), data)
        for codec: any MsgPackCodec in [Current(lazy: true), Baseline(lazy: false), Baseline(lazy: true)] {
            #expect(try encodesAsSameJSON(corpus.read(codec, data), current))
        }
    }

    @Test(arguments: RealWorldCorpus.all.map(\.name))
    func bothVersionsWriteWhatTheyRead(name: String) throws {
        let corpus = try #require(RealWorldCorpus.all.first { $0.name == name })
        let data = try Data(contentsOf: #require(BenchmarkCorpora.url(of: name)))
        for codec: any MsgPackCodec in [Current(lazy: false), Baseline(lazy: false)] {
            let value = try corpus.read(codec, data)
            #expect(try encodesAsSameJSON(corpus.read(codec, codec.encode(value)), value))
        }
    }
}
