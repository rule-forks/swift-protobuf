// Sources/SwiftProtobuf/MessageExtension.swift - Extension support
//
// Copyright (c) 2014 - 2016 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------
///
/// A 'Message Extension' is an immutable class object that describes
/// a particular extension field, including string and number
/// identifiers, serialization details, and the identity of the
/// message that is being extended.
///
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

@preconcurrency
public protocol AnyMessageExtension: Sendable {
    var fieldNumber: Int { get }
    var fieldName: String { get }
    var messageType: any Message.Type { get }
    func _protobuf_newField<D: Decoder>(decoder: inout D) throws -> (any AnyExtensionField)?
}
