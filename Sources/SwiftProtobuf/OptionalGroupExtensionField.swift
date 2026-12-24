//
// Copyright (c) 2014 - 2026 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//

// Changed by rule-forks from the original. The changes are in the history of this repository.

public struct OptionalGroupExtensionField<G: Message & Hashable>:
    ExtensionField
{
    public var value: G
    public var protobufExtension: any AnyMessageExtension

    public init(protobufExtension: any AnyMessageExtension, value: ValueType) {
        self.protobufExtension = protobufExtension
        self.value = value
    }

    public init?<D: Decoder>(protobufExtension: any AnyMessageExtension, decoder: inout D) throws {
        var v: ValueType?
        try decoder.decodeSingularGroupField(value: &v)
        guard let v else {
            return nil
        }
        self.init(protobufExtension: protobufExtension, value: v)
    }
}

extension OptionalGroupExtensionField {
    public typealias BaseType = G
    public typealias ValueType = BaseType

    public static func == (
        lhs: OptionalGroupExtensionField,
        rhs: OptionalGroupExtensionField
    ) -> Bool {
        lhs.value == rhs.value
    }

    public var debugDescription: String {
        #if DEBUG
            return value.debugDescription
        #else
            return String(reflecting: type(of: self))
        #endif
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(value)
    }

    public func isEqual(other: any AnyExtensionField) -> Bool {
        guard let o = other as? OptionalGroupExtensionField<G> else {
            preconditionFailure("a field is compared with a field of its own extension")
        }
        return self == o
    }

    public mutating func decodeExtensionField<D: Decoder>(decoder: inout D) throws {
        var v: ValueType? = value
        value = ValueType()
        defer {
            if let v {
                self.value = v
            }
        }
        try decoder.decodeSingularGroupField(value: &v)
    }

    public func traverse<V: Visitor>(visitor: inout V) throws {
        try visitor.visitSingularGroupField(
            value: value,
            fieldNumber: protobufExtension.fieldNumber
        )
    }

    public var isInitialized: Bool {
        value.isInitialized
    }
}
