import CryptoKit
import Foundation
import RealWorldModels

// Writes `<name>.msgpack` into the output folder for each of swift-serialization's real-world corpora
// (`<name>.json` in the input folder), as swift-msgpack writes them, and checks that swift-msgpack reads each file
// as the value that JSONDecoder reads from the JSON. The files are the inputs of the benchmarks, published in
// nnabeyang/MsgPackBenchmarkAssets.
//
// Writing the same JSON again gives other bytes: MsgPackEncoder writes the pairs of a Dictionary in its order, which
// follows the seed of the hashes and changes from one run to another. Run with SWIFT_DETERMINISTIC_HASHING=1, which
// fixes the seed, to write the same bytes again with the same version of Swift. The published files are the ones
// that the benchmarks read.

let arguments = CommandLine.arguments
guard arguments.count == 3 else {
    FileHandle.standardError.write(Data("usage: ExportCorpora <folder of the JSON> <output folder>\n".utf8))
    exit(64)
}
let input = URL(filePath: arguments[1], directoryHint: .isDirectory)
let output = URL(filePath: arguments[2], directoryHint: .isDirectory)
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

for corpus in RealWorldCorpus.all {
    let json = try Data(contentsOf: input.appending(path: "\(corpus.name).json"))
    let msgpack = try corpus.msgpack(json)
    try corpus.check(json, msgpack)
    try msgpack.write(to: output.appending(path: "\(corpus.name).msgpack"))
    let digest = SHA256.hash(data: msgpack).map { String(format: "%02x", $0) }.joined()
    print("\(corpus.name).msgpack  \(msgpack.count) bytes  sha256 \(digest)")
}
