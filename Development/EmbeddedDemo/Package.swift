// swift-tools-version: 6.4

import PackageDescription

// A demo that uses swift-msgpack with only the SwiftSerialization trait, as an Embedded Swift app would, so that
// build.sh can check that the library builds and works in Embedded Swift. Generic code is compiled there only when an
// app specializes it, so building the library alone doesn't show that.
let package = Package(
    name: "EmbeddedDemo",
    platforms: [.macOS("27")],
    dependencies: [
        // Named, so that the package is swift-msgpack whatever the folder of the clone is called.
        .package(name: "swift-msgpack", path: "../..", traits: ["SwiftSerialization"]),
        .package(url: "https://github.com/swiftlang/swift-serialization", .upToNextMinor(from: "0.1.0")),
    ],
    targets: [
        .executableTarget(
            name: "msgpack-embedded-demo",
            dependencies: [
                .product(name: "SwiftMsgpack", package: "swift-msgpack"),
                .product(name: "Serialization", package: "swift-serialization"),
            ]
        )
    ]
)
