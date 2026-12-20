// swift-tools-version: 6.4
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "swift-msgpack",
    platforms: [.macOS("27"), .iOS("27")],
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
                .target(name: "EmbeddedDate", condition: .when(traits: ["SwiftSerialization"])),
                .product(name: "Serialization", package: "swift-serialization", condition: .when(traits: ["SwiftSerialization"])),
            ],
            swiftSettings: [
                .enableExperimentalFeature("Lifetimes", .when(traits: ["SwiftSerialization"]))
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
                .product(name: "Serialization", package: "swift-serialization", condition: .when(traits: ["SwiftSerialization"])),
                // Checks that extension types also work in another format.
                .product(name: "SerializationJSON", package: "swift-serialization", condition: .when(traits: ["SwiftSerialization"])),
            ]
        ),
    ]
)
