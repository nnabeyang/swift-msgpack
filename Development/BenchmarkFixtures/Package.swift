// swift-tools-version: 6.4

import PackageDescription

// The inputs of swift-msgpack's benchmarks. A separate package, so that swift-serialization, which the models need,
// and its platforms don't reach the library.
//
// ExportCorpora writes swift-serialization's real-world data (twitter, citm_catalog, canada) as swift-msgpack writes
// it. The files are published in nnabeyang/MsgPackBenchmarkAssets, so that every run of the benchmarks reads the
// same bytes: MsgPackEncoder writes the pairs of a Dictionary in an order that changes from one run to another.

let package = Package(
    name: "BenchmarkFixtures",
    platforms: [.macOS("27"), .iOS("27")],
    products: [
        .library(name: "RealWorldModels", targets: ["RealWorldModels"])
    ],
    dependencies: [
        // Named, so that the package is swift-msgpack whatever the folder of the clone is called.
        .package(name: "swift-msgpack", path: "../.."),
        .package(
            url: "https://github.com/swiftlang/swift-serialization",
            .upToNextMinor(from: "0.1.0")
        ),
    ],
    targets: [
        // swift-serialization's real-world models, copied from its Benchmarks/Benchmarks/JSON, and
        // RealWorldCorpus.swift, which hands out what is done with them. The settings are upstream's.
        .target(
            name: "RealWorldModels",
            dependencies: [
                .product(name: "SwiftMsgpack", package: "swift-msgpack"),
                .product(name: "Serialization", package: "swift-serialization"),
                .product(name: "SerializationJSON", package: "swift-serialization"),
            ],
            swiftSettings: [
                .swiftLanguageMode(.v5),
                .enableExperimentalFeature("Lifetimes"),
                .enableUpcomingFeature("MemberImportVisibility"),
            ]
        ),
        .executableTarget(
            name: "ExportCorpora",
            dependencies: ["RealWorldModels"]
        ),
        // The synthetic inputs, for the browser benchmark (Development/WasmBenchmark).
        .executableTarget(
            name: "ExportFixtures",
            dependencies: [.product(name: "SwiftMsgpack", package: "swift-msgpack")]
        ),
    ]
)
