// Sources/SwiftProtobufPluginLibrary/LibraryInfo.swift - Helpers info about the SwiftProtobuf library
//
// Copyright (c) 2014 - 2017 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.
///
/// Helpers for info about the SwiftProtobuf library itself.
///
// -----------------------------------------------------------------------------

internal import Foundation
public import SwiftProtobuf

public enum SwiftProtobufInfo {
}

extension SwiftProtobufInfo {
    public static let bundledProtoFiles: Set<String> = [
        "google/protobuf/any.proto",
        "google/protobuf/api.proto",
        "google/protobuf/descriptor.proto",
        "google/protobuf/duration.proto",
        "google/protobuf/empty.proto",
        "google/protobuf/field_mask.proto",
        "google/protobuf/source_context.proto",
        "google/protobuf/struct.proto",
        "google/protobuf/timestamp.proto",
        "google/protobuf/type.proto",
        "google/protobuf/wrappers.proto",
    ]

    @available(*, deprecated, message: "Use the version that takes a FileDescriptor instead.")
    public static func isBundledProto(file: Google_Protobuf_FileDescriptorProto) -> Bool {
        file.package == "google.protobuf" && bundledProtoFiles.contains(file.name)
    }

    public static func isBundledProto(file: FileDescriptor) -> Bool {
        file.package == "google.protobuf" && bundledProtoFiles.contains(file.name)
    }
}
