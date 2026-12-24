// Sources/SwiftProtobuf/ExtensionFields.swift - Extension support
//
// Copyright (c) 2014 - 2016 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------
///
/// Core protocols implemented by generated extensions.
///
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

@preconcurrency
public protocol AnyExtensionField: Sendable, CustomDebugStringConvertible {
    func hash(into hasher: inout Hasher)
    var protobufExtension: any AnyMessageExtension { get }
    func isEqual(other: any AnyExtensionField) -> Bool

    mutating func decodeExtensionField<T: Decoder>(decoder: inout T) throws

    func traverse<V: Visitor>(visitor: inout V) throws

    var isInitialized: Bool { get }
}

extension AnyExtensionField {
    public var isInitialized: Bool { true }
}
