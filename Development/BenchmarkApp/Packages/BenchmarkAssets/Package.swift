// swift-tools-version: 6.0

import PackageDescription

// The inputs of the benchmarks. The binary target is built by `scripts/publish.sh` in the
// nnabeyang/MsgPackBenchmarkAssets repository, which rewrites it when given this file with `--package`. It points at
// the asset of a release of that repository, tagged `corpora/<version>`.
let package = Package(
    name: "BenchmarkAssets",
    platforms: [.macOS("27"), .iOS("27")],
    products: [
        .library(name: "BenchmarkAssets", targets: ["MsgPackBenchmarkCorpora"])
    ],
    targets: [
        .binaryTarget(
            name: "MsgPackBenchmarkCorpora",
            url: "https://api.github.com/repos/nnabeyang/MsgPackBenchmarkAssets/releases/assets/908523745.zip",
            checksum: "74bb9b7ee32043f7927eacc9792561e5afd8763758f8197ca494230852be0ac9")
    ]
)
