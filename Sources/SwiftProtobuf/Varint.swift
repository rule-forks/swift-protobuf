// Sources/SwiftProtobuf/Varint.swift - Varint encoding/decoding helpers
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
/// Helper functions to varint-encode and decode integers.
///
// -----------------------------------------------------------------------------

internal import Google_Protocol_Buffers

package enum Varint {
}

extension Varint {

    package static func encodedSize(of value: UInt32) -> Int {
        Google.ProtocolBuffers.Varint(value).count
    }

    @inline(__always)
    package static func encodedSize(of value: Int32) -> Int {
        encodedSize(of: Int64(value))
    }

    @inline(__always)
    static func encodedSize(of value: Int64) -> Int {
        encodedSize(of: UInt64(bitPattern: value))
    }

    static func encodedSize(of value: UInt64) -> Int {
        Google.ProtocolBuffers.Varint(value).count
    }

    static func countVarintsInBuffer(start: UnsafeRawPointer, count: Int) -> Int {
        var n = 0
        var ints = 0
        while n < count {
            if unsafe start.load(fromByteOffset: n, as: UInt8.self) < 128 {
                ints &+= 1
            }
            n &+= 1
        }
        return ints
    }
}
