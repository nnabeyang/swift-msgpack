import Foundation

// Writes `<name>.msgpack` into the folder given as the argument for each synthetic input of the benchmarks, as
// swift-msgpack's MsgPackEncoder writes it, and checks the fingerprint of its bytes. The browser benchmark
// (Development/WasmBenchmark) reads them; its scripts/fetch-inputs.sh runs this.

let arguments = CommandLine.arguments
guard arguments.count == 2 else {
    FileHandle.standardError.write(Data("usage: ExportFixtures <folder>\n".utf8))
    exit(64)
}
let folder = URL(filePath: arguments[1], directoryHint: .isDirectory)
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

let fixtures: [(String, FixtureID)] = [
    ("item-array-10", .itemArray10),
    ("item-array-100", .itemArray100),
    ("item-array-1000", .itemArray1000),
    ("map-10", .stringMap10),
    ("map-1000", .stringMap1000),
    ("nested-map-100x5", .nestedMap100x5),
    ("mixed-payload", .mixedPayload),
    ("any-map-100", .heterogeneousMap100),
]
for (name, id) in fixtures {
    try BenchmarkFixtures.validatedEncoded(id).write(to: folder.appending(path: "\(name).msgpack"))
}
print("wrote \(fixtures.count) files to \(folder.path)")
