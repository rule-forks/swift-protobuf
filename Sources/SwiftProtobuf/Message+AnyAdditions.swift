// Sources/SwiftProtobuf/Message+AnyAdditions.swift - Any-related Message extensions
//
// Copyright (c) 2014 - 2017 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------
///
/// Extends the ``Message`` type with ``Google_Protobuf_Any``-specific behavior.
///
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

extension Message {
    public init(
        unpackingAny: Google_Protobuf_Any,
        extensions: (any ExtensionMap)? = nil,
        options: BinaryDecodingOptions = BinaryDecodingOptions()
    ) throws {
        self.init()
        try unpackingAny._storage.unpackTo(target: &self, extensions: extensions, options: options)
    }
}
