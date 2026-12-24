// Sources/SwiftProtobuf/FieldTag.swift - Describes a binary field tag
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
/// Types related to binary encoded tags (field numbers and wire formats).
///
// -----------------------------------------------------------------------------

internal import Google_Protocol_Buffers

package struct FieldTag: RawRepresentable {

    package let rawValue: UInt32

    package init?(rawValue: UInt32) {
        guard let tag = Google.ProtocolBuffers.Tag(encoded: rawValue) else { return nil }
        self.rawValue = tag.encoded
    }

    package init(fieldNumber: Int, wireFormat: WireFormat) {
        self.rawValue = UInt32(truncatingIfNeeded: fieldNumber) << 3 | UInt32(wireFormat.rawValue)
    }
}

extension FieldTag {

    package typealias RawValue = UInt32

    package var fieldNumber: Int {
        Int(rawValue >> 3)
    }

    package var wireFormat: WireFormat {
        WireFormat(rawValue: UInt8(rawValue & 7))!
    }

    package var encodedSize: Int {
        Varint.encodedSize(of: rawValue)
    }
}
