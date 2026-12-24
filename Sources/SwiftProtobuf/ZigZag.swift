// Sources/SwiftProtobuf/ZigZag.swift - ZigZag encoding/decoding helpers
//
// Copyright (c) 2014 - 2016 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.
///
/// Helper functions to ZigZag encode and decode signed integers.
///
// -----------------------------------------------------------------------------

internal import Google_Protocol_Buffers

internal enum ZigZag {
}

extension ZigZag {

    static func encoded(_ value: Int32) -> UInt32 {
        Google.ProtocolBuffers.Varint(zigZag: value).uint32
    }

    static func encoded(_ value: Int64) -> UInt64 {
        Google.ProtocolBuffers.Varint(zigZag: value).uint64
    }

    static func decoded(_ value: UInt32) -> Int32 {
        Google.ProtocolBuffers.Varint(value).sint32
    }

    static func decoded(_ value: UInt64) -> Int64 {
        Google.ProtocolBuffers.Varint(value).sint64
    }
}
