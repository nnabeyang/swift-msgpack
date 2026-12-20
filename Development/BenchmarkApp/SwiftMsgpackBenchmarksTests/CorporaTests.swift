import Foundation
import MsgPackBenchmarkCorpora
import SwiftMsgpack
import Testing

/// Checks that the inputs of the benchmarks, which the binary target MsgPackBenchmarkCorpora downloads from a release
/// of nnabeyang/MsgPackBenchmarkAssets, reach the tests on each destination.
struct CorporaTests {
    @Test(arguments: ["twitter", "citm_catalog", "canada"])
    func corpusIsMsgPack(name: String) throws {
        let url = try #require(BenchmarkCorpora.url(of: name), "\(name).msgpack isn't in the bundle")
        let data = try Data(contentsOf: url)
        #expect(!data.isEmpty)
        // The whole file is one value of MessagePack.
        _ = try MsgPackDecoder().decode(AnyCodable.self, from: data)
    }

    @Test func bundleHasTheLicenseOfTheData() {
        #expect(BenchmarkCorpora.bundle.url(forResource: "LICENSE", withExtension: "txt") != nil)
    }
}
