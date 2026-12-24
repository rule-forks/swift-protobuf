// Sources/SwiftProtobuf/Message+JSONArrayAdditions_Data.swift - JSON format primitive types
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
/// Extensions to `Array` to support JSON encoding/decoding.
///
// -----------------------------------------------------------------------------

#if canImport(FoundationEssentials)
    public import FoundationEssentials
#else
    public import Foundation
#endif

extension Message {
    public static func array(
        fromJSONUTF8Data jsonUTF8Data: Data,
        options: JSONDecodingOptions = JSONDecodingOptions()
    ) throws -> [Self] {
        try self.array(
            fromJSONUTF8Bytes: jsonUTF8Data,
            extensions: SimpleExtensionMap(),
            options: options
        )
    }

    public static func array(
        fromJSONUTF8Data jsonUTF8Data: Data,
        extensions: any ExtensionMap = SimpleExtensionMap(),
        options: JSONDecodingOptions = JSONDecodingOptions()
    ) throws -> [Self] {
        try array(
            fromJSONUTF8Bytes: jsonUTF8Data,
            extensions: extensions,
            options: options
        )
    }

    public static func jsonUTF8Data<C: Swift.Collection>(
        from collection: C,
        options: JSONEncodingOptions = JSONEncodingOptions()
    ) throws -> Data where C.Iterator.Element == Self {
        try jsonUTF8Bytes(from: collection, options: options)
    }
}
