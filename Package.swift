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
    targets: [
        .target(
            name: "SwiftMsgpack",
            dependencies: []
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
    ]
)
