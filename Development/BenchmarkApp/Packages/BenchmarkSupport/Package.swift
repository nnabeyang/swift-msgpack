// swift-tools-version: 6.4
import PackageDescription

// The synthetic inputs of the benchmarks, and the working tree's swift-msgpack, which they measure, with the
// SwiftSerialization trait too.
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
        .package(path: "../../../BenchmarkFixtures"),
    ],
    targets: [
        .target(
            name: "BenchmarkSupport",
            dependencies: [
                .product(name: "SwiftMsgpack", package: "swift-msgpack"),
                .product(name: "RealWorldModels", package: "BenchmarkFixtures"),
                .product(name: "Serialization", package: "swift-serialization"),
            ]
        )
    ]
)
