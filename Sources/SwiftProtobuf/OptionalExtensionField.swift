//
// Copyright (c) 2014 - 2026 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//

// Changed by rule-forks from the original. The changes are in the history of this repository.

public struct OptionalExtensionField<T: FieldType>: ExtensionField {
    public var value: ValueType
    public var protobufExtension: any AnyMessageExtension

    public init(protobufExtension: any AnyMessageExtension, value: ValueType) {
        self.protobufExtension = protobufExtension
        self.value = value
    }

    public init?<D: Decoder>(protobufExtension: any AnyMessageExtension, decoder: inout D) throws {
        var v: ValueType?
        try T.decodeSingular(value: &v, from: &decoder)
        guard let v else {
            return nil
        }
        self.init(protobufExtension: protobufExtension, value: v)
    }
}

extension OptionalExtensionField {
    public typealias BaseType = T.BaseType
    public typealias ValueType = BaseType

    public static func == (
        lhs: OptionalExtensionField,
        rhs: OptionalExtensionField
    ) -> Bool {
        lhs.value == rhs.value
    }

    public var debugDescription: String {
        #if DEBUG
            return String(reflecting: value)
        #else
            return String(reflecting: type(of: self))
        #endif
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(value)
    }

    public func isEqual(other: any AnyExtensionField) -> Bool {
        guard let o = other as? OptionalExtensionField<T> else {
            preconditionFailure("a field is compared with a field of its own extension")
        }
        return self == o
    }

    public mutating func decodeExtensionField<D: Decoder>(decoder: inout D) throws {
        var v: ValueType?
        try T.decodeSingular(value: &v, from: &decoder)
        if let v {
            value = v
        }
    }

    public func traverse<V: Visitor>(visitor: inout V) throws {
        try T.visitSingular(value: value, fieldNumber: protobufExtension.fieldNumber, with: &visitor)
    }
}
