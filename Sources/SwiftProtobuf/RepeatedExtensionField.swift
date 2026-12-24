//
// Copyright (c) 2014 - 2026 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//

// Changed by rule-forks from the original. The changes are in the history of this repository.

public struct RepeatedExtensionField<T: FieldType>: ExtensionField {
    public var value: ValueType
    public var protobufExtension: any AnyMessageExtension

    public init(protobufExtension: any AnyMessageExtension, value: ValueType) {
        self.protobufExtension = protobufExtension
        self.value = value
    }

    public init?<D: Decoder>(protobufExtension: any AnyMessageExtension, decoder: inout D) throws {
        var v: ValueType = []
        try T.decodeRepeated(value: &v, from: &decoder)
        self.init(protobufExtension: protobufExtension, value: v)
    }
}

extension RepeatedExtensionField {
    public typealias BaseType = T.BaseType
    public typealias ValueType = [BaseType]

    public static func == (
        lhs: RepeatedExtensionField,
        rhs: RepeatedExtensionField
    ) -> Bool {
        lhs.value == rhs.value
    }

    public var debugDescription: String {
        #if DEBUG
            return "[" + value.map { String(reflecting: $0) }.joined(separator: ",") + "]"
        #else
            return String(reflecting: type(of: self))
        #endif
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(value)
    }

    public func isEqual(other: any AnyExtensionField) -> Bool {
        guard let o = other as? RepeatedExtensionField<T> else {
            preconditionFailure("a field is compared with a field of its own extension")
        }
        return self == o
    }

    public mutating func decodeExtensionField<D: Decoder>(decoder: inout D) throws {
        try T.decodeRepeated(value: &value, from: &decoder)
    }

    public func traverse<V: Visitor>(visitor: inout V) throws {
        if value.count > 0 {
            try T.visitRepeated(value: value, fieldNumber: protobufExtension.fieldNumber, with: &visitor)
        }
    }
}
