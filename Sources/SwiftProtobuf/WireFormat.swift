// Sources/SwiftProtobuf/WireFormat.swift - Describes proto wire formats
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
/// Types related to binary wire formats of encoded values.
///
// -----------------------------------------------------------------------------

package import Google_Protocol_Buffers

package typealias WireFormat = Google.ProtocolBuffers.WireType

extension WireFormat {
    package static var fixed64: Self { .i64 }
    package static var lengthDelimited: Self { .len }
    package static var startGroup: Self { .sgroup }
    package static var endGroup: Self { .egroup }
    package static var fixed32: Self { .i32 }
}

extension WireFormat {
    internal enum MessageSet {

        enum FieldNumbers {
            static let item = 1
            static let typeId = 2
            static let message = 3
        }

        enum Tags {
            static let itemStart = FieldTag(fieldNumber: FieldNumbers.item, wireFormat: .startGroup)
            static let itemEnd = FieldTag(fieldNumber: FieldNumbers.item, wireFormat: .endGroup)
            static let typeId = FieldTag(fieldNumber: FieldNumbers.typeId, wireFormat: .varint)
            static let message = FieldTag(fieldNumber: FieldNumbers.message, wireFormat: .lengthDelimited)
        }

        static let itemTagsEncodedSize =
            Tags.itemStart.encodedSize + Tags.itemEnd.encodedSize + Tags.typeId.encodedSize + Tags.message.encodedSize
    }
}
