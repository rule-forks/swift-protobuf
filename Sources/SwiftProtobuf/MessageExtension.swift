// Sources/SwiftProtobuf/MessageExtension.swift - Extension support
//
// Copyright (c) 2014 - 2016 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

public final class MessageExtension<FieldType: ExtensionField, MessageType: Message>: AnyMessageExtension {
    public let fieldNumber: Int
    public let fieldName: String
    public let messageType: any Message.Type
    public init(_protobuf_fieldNumber: Int, fieldName: String) {
        self.fieldNumber = _protobuf_fieldNumber
        self.fieldName = fieldName
        self.messageType = MessageType.self
    }
}

extension MessageExtension {
    public func _protobuf_newField<D: Decoder>(decoder: inout D) throws -> (any AnyExtensionField)? {
        try FieldType(protobufExtension: self, decoder: &decoder)
    }
}
