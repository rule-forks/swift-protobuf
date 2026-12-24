//
// Copyright (c) 2014 - 2026 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//

// Changed by rule-forks from the original. The changes are in the history of this repository.

public struct OptionalEnumExtensionField<E: Enum>: ExtensionField where E.RawValue == Int {
    public var value: ValueType
    public var protobufExtension: any AnyMessageExtension

    public init(protobufExtension: any AnyMessageExtension, value: ValueType) {
        self.protobufExtension = protobufExtension
        self.value = value
    }

    public init?<D: Decoder>(protobufExtension: any AnyMessageExtension, decoder: inout D) throws {
        var v: ValueType?
        try decoder.decodeSingularEnumField(value: &v)
        guard let v else {
            return nil
        }
        self.init(protobufExtension: protobufExtension, value: v)
    }
}

extension OptionalEnumExtensionField {
    public typealias BaseType = E
    public typealias ValueType = E

    public static func == (
        lhs: OptionalEnumExtensionField,
        rhs: OptionalEnumExtensionField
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
        guard let o = other as? OptionalEnumExtensionField<E> else {
            preconditionFailure("a field is compared with a field of its own extension")
        }
        return self == o
    }

    public mutating func decodeExtensionField<D: Decoder>(decoder: inout D) throws {
        var v: ValueType?
        try decoder.decodeSingularEnumField(value: &v)
        if let v {
            value = v
        }
    }

    public func traverse<V: Visitor>(visitor: inout V) throws {
        try visitor.visitSingularEnumField(
            value: value,
            fieldNumber: protobufExtension.fieldNumber
        )
    }
}
