// Sources/SwiftProtobuf/TextFormatDecodingOptions.swift - Text format decoding options
//
// Copyright (c) 2014 - 2021 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------
///
/// Text format decoding options
///
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

public struct TextFormatDecodingOptions: Sendable {
    public var messageDepthLimit: Int = 100

    public var ignoreUnknownFields: Bool = false

    public var ignoreUnknownExtensionFields: Bool = false

    public init() {}
}
