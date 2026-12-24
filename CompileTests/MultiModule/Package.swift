// swift-tools-version: 6.2

// Changed by rule-forks from the original. The changes are in the history of this repository.

import PackageDescription

let package = Package(
    name: "CompileTests",
    platforms: [
        .macOS("27.0")
    ],
    dependencies: [
        .package(name: "swift-protobuf", path: "../..")
    ],
    targets: [
        .testTarget(
            name: "Test1",
            dependencies: ["ImportsAPublicly"]
        ),
        .testTarget(
            name: "Test2",
            dependencies: ["ImportsImportsAPublicly"]
        ),
        .target(
            name: "ModuleA",
            dependencies: [
                .product(name: "SwiftProtobuf", package: "swift-protobuf")
            ]
        ),
        .target(
            name: "ImportsAPublicly",
            dependencies: [
                .product(name: "SwiftProtobuf", package: "swift-protobuf"),
                .target(name: "ModuleA"),
            ]
        ),
        .target(
            name: "ImportsImportsAPublicly",
            dependencies: [
                .product(name: "SwiftProtobuf", package: "swift-protobuf"),
                .target(name: "ImportsAPublicly"),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)
