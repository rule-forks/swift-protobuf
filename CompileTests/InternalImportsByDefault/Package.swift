// swift-tools-version: 6.2

// Package.swift
//
// Copyright (c) 2024 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt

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
        .executableTarget(
            name: "InternalImportsByDefault",
            dependencies: [
                .product(name: "SwiftProtobuf", package: "swift-protobuf")
            ],
            exclude: [
                "Protos/SomeProtoWithBytes.proto",
                "Protos/ServiceOnly.proto",
            ],
            swiftSettings: [
                .enableExperimentalFeature("InternalImportsByDefault"),
                .enableExperimentalFeature("AccessLevelOnImport"),
                // Enable warnings as errors so the build fails if warnings are
                // present in generated code.
                .unsafeFlags(["-warnings-as-errors"]),
            ],
            plugins: [
                .plugin(name: "SwiftProtobufPlugin", package: "swift-protobuf")
            ]
        )
    ],
    swiftLanguageModes: [.v6]
)
