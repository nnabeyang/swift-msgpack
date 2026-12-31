// swift-tools-version: 6.0
// The manifest for versions of Swift before 6.4: MsgPackEncoder and MsgPackDecoder only. Package@swift-6.4.swift has
// the traits, as swift-serialization needs Swift 6.4.

import PackageDescription

let package = Package(
    name: "swift-msgpack",
    platforms: [.macOS(.v12), .iOS(.v15)],
    products: [
        .library(
            name: "SwiftMsgpack",
            targets: ["SwiftMsgpack"]
        )
    ],
    targets: [
        .target(
            name: "SwiftMsgpack",
            dependencies: [],
            exclude: ["SwiftSerialization"],
            // The trait of this name in Package@swift-6.4.swift.
            swiftSettings: [.define("Codable")]
        ),
        .executableTarget(
            name: "example",
            dependencies: [
                "SwiftMsgpack"
            ],
            path: "Example",
            swiftSettings: [.define("Codable")]
        ),
        .testTarget(
            name: "SwiftMsgpackTests",
            dependencies: ["SwiftMsgpack"],
            swiftSettings: [.define("Codable")]
        ),
    ]
)
