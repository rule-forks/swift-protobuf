//
// Copyright (c) 2014 - 2026 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//

// Changed by rule-forks from the original. The changes are in the history of this repository.

public struct RepeatedGroupExtensionField<G: Message & Hashable>:
    ExtensionField
{
    public var value: ValueType
    public var protobufExtension: any AnyMessageExtension

    public init(protobufExtension: any AnyMessageExtension, value: ValueType) {
        self.protobufExtension = protobufExtension
        self.value = value
    }

    public init?<D: Decoder>(protobufExtension: any AnyMessageExtension, decoder: inout D) throws {
        var v: ValueType = []
        try decoder.decodeRepeatedGroupField(value: &v)
        self.init(protobufExtension: protobufExtension, value: v)
    }
}

extension RepeatedGroupExtensionField {
    public typealias BaseType = G
    public typealias ValueType = [BaseType]

    public static func == (
        lhs: RepeatedGroupExtensionField,
        rhs: RepeatedGroupExtensionField
    ) -> Bool {
        lhs.value == rhs.value
    }

    public var debugDescription: String {
        #if DEBUG
            return "[" + value.map { $0.debugDescription }.joined(separator: ",") + "]"
        #else
            return String(reflecting: type(of: self))
        #endif
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(value)
    }

    public func isEqual(other: any AnyExtensionField) -> Bool {
        guard let o = other as? RepeatedGroupExtensionField<G> else {
            preconditionFailure("a field is compared with a field of its own extension")
        }
        return self == o
    }

    public mutating func decodeExtensionField<D: Decoder>(decoder: inout D) throws {
        try decoder.decodeRepeatedGroupField(value: &value)
    }

    public func traverse<V: Visitor>(visitor: inout V) throws {
        if value.count > 0 {
            try visitor.visitRepeatedGroupField(
                value: value,
                fieldNumber: protobufExtension.fieldNumber
            )
        }
    }

    public var isInitialized: Bool {
        Internal.areAllInitialized(value)
    }
}
