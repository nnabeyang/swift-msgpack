// swift-tools-version: 6.4
import PackageDescription

// Links both versions of swift-msgpack that the benchmarks measure: the working tree's, and the baseline that
// scripts/prepare-baseline.sh writes into ../Baseline as the module SwiftMsgpackBaseline. The working tree's is built
// with the SwiftSerialization trait too, which the benchmarks of SerializationDecodeBenchmarks measure.
let package = Package(
    name: "BenchmarkSupport",
    platforms: [.macOS("27"), .iOS("27")],
    products: [
        .library(name: "BenchmarkSupport", targets: ["BenchmarkSupport"])
    ],
    dependencies: [
        .package(name: "swift-msgpack", path: "../../../..", traits: ["Codable", "SwiftSerialization"]),
        .package(
            url: "https://github.com/swiftlang/swift-serialization",
            .upToNextMinor(from: "0.1.0")
        ),
        .package(path: "../Baseline"),
        .package(path: "../../../BenchmarkFixtures"),
    ],
    targets: [
        .target(
            name: "BenchmarkSupport",
            dependencies: [
                .product(name: "SwiftMsgpack", package: "swift-msgpack"),
                .product(name: "SwiftMsgpackBaseline", package: "Baseline"),
                .product(name: "RealWorldModels", package: "BenchmarkFixtures"),
                .product(name: "Serialization", package: "swift-serialization"),
            ]
        )
    ]
)
