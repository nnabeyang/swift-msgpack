// swift-tools-version: 6.4

import PackageDescription

// The inputs of swift-msgpack's benchmarks. A separate package, so that swift-serialization, which the models need,
// and its platforms don't reach the library.

let package = Package(
    name: "BenchmarkFixtures",
    platforms: [.macOS("27"), .iOS("27")],
    products: [
        .library(name: "RealWorldModels", targets: ["RealWorldModels"])
    ],
    dependencies: [
        .package(
            url: "https://github.com/swiftlang/swift-serialization",
            .upToNextMinor(from: "0.1.0")
        )
    ],
    targets: [
        // swift-serialization's real-world models, copied from its Benchmarks/Benchmarks/JSON. The settings are
        // upstream's.
        .target(
            name: "RealWorldModels",
            dependencies: [
                .product(name: "Serialization", package: "swift-serialization"),
                .product(name: "SerializationJSON", package: "swift-serialization"),
            ],
            swiftSettings: [
                .swiftLanguageMode(.v5),
                .enableExperimentalFeature("Lifetimes"),
                .enableUpcomingFeature("MemberImportVisibility"),
            ]
        )
    ]
)
