// swift-tools-version: 6.4
// The manifest for Swift 6.4 or later, with the traits. Package.swift is the one for older versions of Swift.

import PackageDescription

/// Where the SwiftSerialization trait works. Elsewhere it brings nothing, and swift-serialization isn't linked: it
/// needs macOS 27 and iOS 27, and SwiftPM refuses to link it to a package that supports older versions. The branch
/// experimental/embedded, which needs them too, has macOS and iOS here.
let serializationPlatforms: [Platform] = [.linux, .wasi]

let package = Package(
    name: "swift-msgpack",
    platforms: [.macOS(.v12), .iOS(.v15)],
    products: [
        .library(
            name: "SwiftMsgpack",
            targets: ["SwiftMsgpack"]
        )
    ],
    traits: [
        .trait(name: "Codable", description: "MsgPackEncoder and MsgPackDecoder, on Codable and Foundation."),
        .trait(name: "SwiftSerialization", description: "MessagePack for swift-serialization, also for Embedded Swift."),
        .default(enabledTraits: ["Codable"]),
    ],
    dependencies: [
        // Only with the SwiftSerialization trait: users of the default trait neither fetch nor build it. 0.1.x only, as
        // a new 0.x minor version of swift-serialization may change the API.
        .package(
            url: "https://github.com/swiftlang/swift-serialization",
            .upToNextMinor(from: "0.1.0")
        )
    ],
    targets: [
        // `Date` for Embedded Swift until Foundation is available there. See Sources/EmbeddedDate/EmbeddedDate.swift.
        .target(
            name: "EmbeddedDate",
            exclude: ["LICENSE.md"]
        ),
        .target(
            name: "SwiftMsgpack",
            dependencies: [
                .target(name: "EmbeddedDate", condition: .when(platforms: serializationPlatforms, traits: ["SwiftSerialization"])),
                .product(name: "Serialization", package: "swift-serialization", condition: .when(platforms: serializationPlatforms, traits: ["SwiftSerialization"])),
            ],
            swiftSettings: [
                .enableExperimentalFeature("Lifetimes", .when(platforms: serializationPlatforms, traits: ["SwiftSerialization"])),
                // What the sources of the trait check, rather than the trait, so that they are left out where
                // swift-serialization isn't linked.
                .define("MSGPACK_SERIALIZATION", .when(platforms: serializationPlatforms, traits: ["SwiftSerialization"])),
            ]
        ),
        .executableTarget(
            name: "example",
            dependencies: [
                "SwiftMsgpack"
            ],
            path: "Example"
        ),
        .testTarget(
            name: "SwiftMsgpackTests",
            dependencies: ["SwiftMsgpack"]
        ),
        // The tests of the SwiftSerialization trait, with swift-testing.
        .testTarget(
            name: "SwiftMsgpackSerializationTests",
            dependencies: [
                "SwiftMsgpack",
                .product(name: "Serialization", package: "swift-serialization", condition: .when(platforms: serializationPlatforms, traits: ["SwiftSerialization"])),
                // Checks that extension types also work in another format.
                .product(name: "SerializationJSON", package: "swift-serialization", condition: .when(platforms: serializationPlatforms, traits: ["SwiftSerialization"])),
            ],
            swiftSettings: [
                .define("MSGPACK_SERIALIZATION", .when(platforms: serializationPlatforms, traits: ["SwiftSerialization"]))
            ]
        ),
    ]
)
