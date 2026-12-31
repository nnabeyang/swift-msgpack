// swift-tools-version: 6.4
import PackageDescription

// The synthetic inputs of the benchmarks, and the working tree's swift-msgpack, which they measure.
let package = Package(
    name: "BenchmarkSupport",
    platforms: [.macOS("27"), .iOS("27")],
    products: [
        .library(name: "BenchmarkSupport", targets: ["BenchmarkSupport"])
    ],
    dependencies: [
        .package(name: "swift-msgpack", path: "../../../.."),
        .package(path: "../../../BenchmarkFixtures"),
    ],
    targets: [
        .target(
            name: "BenchmarkSupport",
            dependencies: [
                .product(name: "SwiftMsgpack", package: "swift-msgpack"),
                .product(name: "RealWorldModels", package: "BenchmarkFixtures"),
            ]
        )
    ]
)
