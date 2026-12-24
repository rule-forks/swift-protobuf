// swift-tools-version: 6.2

// Changed by rule-forks from the original. The changes are in the history of this repository.

import PackageDescription

let package = Package(
    name: "Subpackage",
    platforms: [
        .macOS("27.0")
    ],
    products: [
        .library(
            name: "Nonexhaustive",
            targets: ["Nonexhaustive"]
        )
    ],
    dependencies: [
        .package(name: "swift-protobuf", path: "../../")
    ],
    targets: [
        .target(
            name: "Nonexhaustive",
            dependencies: [
                .product(name: "SwiftProtobuf", package: "swift-protobuf")
            ],
            plugins: [
                .plugin(name: "SwiftProtobufPlugin", package: "swift-protobuf")
            ]
        )
    ]
)
