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
