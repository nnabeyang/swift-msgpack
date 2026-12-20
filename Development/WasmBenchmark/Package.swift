// swift-tools-version: 6.4

import PackageDescription

// A browser page that times swift-msgpack's SwiftSerialization trait, built for Embedded Swift, against
// @msgpack/msgpack and msgpackr. A separate package, so that its dependencies and platforms don't reach the library.
// Usage: see README.md.
//
// SWIFT_MSGPACK_PATH builds the page with another checkout of swift-msgpack, such as the base of a pull request, which
// the workflow wasm-benchmark.yml compares with.
let swiftMsgpackPath = Context.environment["SWIFT_MSGPACK_PATH"] ?? "../.."

let package = Package(
    name: "WasmBenchmark",
    // swift-serialization needs macOS 27.
    platforms: [.macOS("27")],
    dependencies: [
        // Named, so that the package is swift-msgpack whatever the folder of the checkout is called.
        .package(name: "swift-msgpack", path: swiftMsgpackPath, traits: ["SwiftSerialization"]),
        .package(
            url: "https://github.com/swiftlang/swift-serialization",
            .upToNextMinor(from: "0.1.0")
        ),
        .package(url: "https://github.com/swiftwasm/JavaScriptKit", from: "0.65.0"),
    ],
    targets: [
        .executableTarget(
            name: "Bench",
            dependencies: [
                .product(name: "JavaScriptKit", package: "JavaScriptKit"),
                .product(name: "SwiftMsgpack", package: "swift-msgpack"),
                .product(name: "Serialization", package: "swift-serialization"),
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
