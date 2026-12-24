// Sources/SwiftProtobuf/Visitor.swift - Basic serialization machinery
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
/// Protocol for traversing the object tree.
///
/// This is used by:
/// = Protobuf serialization
/// = JSON serialization (with some twists to account for specialty JSON
///   encodings)
/// = Protobuf text serialization
/// = Hashable computation
///
/// Conceptually, serializers create visitor objects that are
/// then passed recursively to every message and field via generated
/// 'traverse' methods.  The details get a little involved due to
/// the need to allow particular messages to override particular
/// behaviors for specific encodings, but the general idea is quite simple.
///
// -----------------------------------------------------------------------------

#if canImport(FoundationEssentials)
    public import FoundationEssentials
#else
    public import Foundation
#endif

public protocol Visitor {

    mutating func visitSingularFloatField(value: Float, fieldNumber: Int) throws

    mutating func visitSingularDoubleField(value: Double, fieldNumber: Int) throws

    mutating func visitSingularInt32Field(value: Int32, fieldNumber: Int) throws

    mutating func visitSingularInt64Field(value: Int64, fieldNumber: Int) throws

    mutating func visitSingularUInt32Field(value: UInt32, fieldNumber: Int) throws

    mutating func visitSingularUInt64Field(value: UInt64, fieldNumber: Int) throws

    mutating func visitSingularSInt32Field(value: Int32, fieldNumber: Int) throws

    mutating func visitSingularSInt64Field(value: Int64, fieldNumber: Int) throws

    mutating func visitSingularFixed32Field(value: UInt32, fieldNumber: Int) throws

    mutating func visitSingularFixed64Field(value: UInt64, fieldNumber: Int) throws

    mutating func visitSingularSFixed32Field(value: Int32, fieldNumber: Int) throws

    mutating func visitSingularSFixed64Field(value: Int64, fieldNumber: Int) throws

    mutating func visitSingularBoolField(value: Bool, fieldNumber: Int) throws

    mutating func visitSingularStringField(value: String, fieldNumber: Int) throws

    mutating func visitSingularBytesField(value: Data, fieldNumber: Int) throws

    mutating func visitSingularEnumField<E: Enum>(value: E, fieldNumber: Int) throws

    mutating func visitSingularMessageField<M: Message>(value: M, fieldNumber: Int) throws

    mutating func visitSingularGroupField<G: Message>(value: G, fieldNumber: Int) throws

    mutating func visitRepeatedFloatField(value: [Float], fieldNumber: Int) throws

    mutating func visitRepeatedDoubleField(value: [Double], fieldNumber: Int) throws

    mutating func visitRepeatedInt32Field(value: [Int32], fieldNumber: Int) throws

    mutating func visitRepeatedInt64Field(value: [Int64], fieldNumber: Int) throws

    mutating func visitRepeatedUInt32Field(value: [UInt32], fieldNumber: Int) throws

    mutating func visitRepeatedUInt64Field(value: [UInt64], fieldNumber: Int) throws

    mutating func visitRepeatedSInt32Field(value: [Int32], fieldNumber: Int) throws

    mutating func visitRepeatedSInt64Field(value: [Int64], fieldNumber: Int) throws

    mutating func visitRepeatedFixed32Field(value: [UInt32], fieldNumber: Int) throws

    mutating func visitRepeatedFixed64Field(value: [UInt64], fieldNumber: Int) throws

    mutating func visitRepeatedSFixed32Field(value: [Int32], fieldNumber: Int) throws

    mutating func visitRepeatedSFixed64Field(value: [Int64], fieldNumber: Int) throws

    mutating func visitRepeatedBoolField(value: [Bool], fieldNumber: Int) throws

    mutating func visitRepeatedStringField(value: [String], fieldNumber: Int) throws

    mutating func visitRepeatedBytesField(value: [Data], fieldNumber: Int) throws

    mutating func visitRepeatedEnumField<E: Enum>(value: [E], fieldNumber: Int) throws

    mutating func visitRepeatedMessageField<M: Message>(
        value: [M],
        fieldNumber: Int
    ) throws

    mutating func visitRepeatedGroupField<G: Message>(value: [G], fieldNumber: Int) throws

    mutating func visitPackedFloatField(value: [Float], fieldNumber: Int) throws

    mutating func visitPackedDoubleField(value: [Double], fieldNumber: Int) throws

    mutating func visitPackedInt32Field(value: [Int32], fieldNumber: Int) throws

    mutating func visitPackedInt64Field(value: [Int64], fieldNumber: Int) throws

    mutating func visitPackedUInt32Field(value: [UInt32], fieldNumber: Int) throws

    mutating func visitPackedUInt64Field(value: [UInt64], fieldNumber: Int) throws

    mutating func visitPackedSInt32Field(value: [Int32], fieldNumber: Int) throws

    mutating func visitPackedSInt64Field(value: [Int64], fieldNumber: Int) throws

    mutating func visitPackedFixed32Field(value: [UInt32], fieldNumber: Int) throws

    mutating func visitPackedFixed64Field(value: [UInt64], fieldNumber: Int) throws

    mutating func visitPackedSFixed32Field(value: [Int32], fieldNumber: Int) throws

    mutating func visitPackedSFixed64Field(value: [Int64], fieldNumber: Int) throws

    mutating func visitPackedBoolField(value: [Bool], fieldNumber: Int) throws

    mutating func visitPackedEnumField<E: Enum>(value: [E], fieldNumber: Int) throws

    mutating func visitMapField<KeyType, ValueType: MapValueType>(
        fieldType: _ProtobufMap<KeyType, ValueType>.Type,
        value: _ProtobufMap<KeyType, ValueType>.BaseType,
        fieldNumber: Int
    ) throws

    mutating func visitMapField<KeyType, ValueType>(
        fieldType: _ProtobufEnumMap<KeyType, ValueType>.Type,
        value: _ProtobufEnumMap<KeyType, ValueType>.BaseType,
        fieldNumber: Int
    ) throws where ValueType.RawValue == Int

    mutating func visitMapField<KeyType, ValueType>(
        fieldType: _ProtobufMessageMap<KeyType, ValueType>.Type,
        value: _ProtobufMessageMap<KeyType, ValueType>.BaseType,
        fieldNumber: Int
    ) throws

    mutating func visitExtensionFields(fields: ExtensionFieldValueSet, start: Int, end: Int) throws

    mutating func visitExtensionFieldsAsMessageSet(
        fields: ExtensionFieldValueSet,
        start: Int,
        end: Int
    ) throws

    mutating func visitUnknown(bytes: Data) throws
}

extension Visitor {

    public mutating func visitSingularFloatField(value: Float, fieldNumber: Int) throws {
        try visitSingularDoubleField(value: Double(value), fieldNumber: fieldNumber)
    }
    public mutating func visitSingularInt32Field(value: Int32, fieldNumber: Int) throws {
        try visitSingularInt64Field(value: Int64(value), fieldNumber: fieldNumber)
    }
    public mutating func visitSingularUInt32Field(value: UInt32, fieldNumber: Int) throws {
        try visitSingularUInt64Field(value: UInt64(value), fieldNumber: fieldNumber)
    }
    public mutating func visitSingularSInt32Field(value: Int32, fieldNumber: Int) throws {
        try visitSingularInt32Field(value: value, fieldNumber: fieldNumber)
    }
    public mutating func visitSingularSInt64Field(value: Int64, fieldNumber: Int) throws {
        try visitSingularInt64Field(value: value, fieldNumber: fieldNumber)
    }
    public mutating func visitSingularFixed32Field(value: UInt32, fieldNumber: Int) throws {
        try visitSingularUInt32Field(value: value, fieldNumber: fieldNumber)
    }
    public mutating func visitSingularFixed64Field(value: UInt64, fieldNumber: Int) throws {
        try visitSingularUInt64Field(value: value, fieldNumber: fieldNumber)
    }
    public mutating func visitSingularSFixed32Field(value: Int32, fieldNumber: Int) throws {
        try visitSingularInt32Field(value: value, fieldNumber: fieldNumber)
    }
    public mutating func visitSingularSFixed64Field(value: Int64, fieldNumber: Int) throws {
        try visitSingularInt64Field(value: value, fieldNumber: fieldNumber)
    }

    public mutating func visitRepeatedFloatField(value: [Float], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        for v in value {
            try visitSingularFloatField(value: v, fieldNumber: fieldNumber)
        }
    }

    public mutating func visitRepeatedDoubleField(value: [Double], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        for v in value {
            try visitSingularDoubleField(value: v, fieldNumber: fieldNumber)
        }
    }

    public mutating func visitRepeatedInt32Field(value: [Int32], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        for v in value {
            try visitSingularInt32Field(value: v, fieldNumber: fieldNumber)
        }
    }

    public mutating func visitRepeatedInt64Field(value: [Int64], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        for v in value {
            try visitSingularInt64Field(value: v, fieldNumber: fieldNumber)
        }
    }

    public mutating func visitRepeatedUInt32Field(value: [UInt32], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        for v in value {
            try visitSingularUInt32Field(value: v, fieldNumber: fieldNumber)
        }
    }

    public mutating func visitRepeatedUInt64Field(value: [UInt64], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        for v in value {
            try visitSingularUInt64Field(value: v, fieldNumber: fieldNumber)
        }
    }

    public mutating func visitRepeatedSInt32Field(value: [Int32], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        for v in value {
            try visitSingularSInt32Field(value: v, fieldNumber: fieldNumber)
        }
    }

    public mutating func visitRepeatedSInt64Field(value: [Int64], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        for v in value {
            try visitSingularSInt64Field(value: v, fieldNumber: fieldNumber)
        }
    }

    public mutating func visitRepeatedFixed32Field(value: [UInt32], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        for v in value {
            try visitSingularFixed32Field(value: v, fieldNumber: fieldNumber)
        }
    }

    public mutating func visitRepeatedFixed64Field(value: [UInt64], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        for v in value {
            try visitSingularFixed64Field(value: v, fieldNumber: fieldNumber)
        }
    }

    public mutating func visitRepeatedSFixed32Field(value: [Int32], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        for v in value {
            try visitSingularSFixed32Field(value: v, fieldNumber: fieldNumber)
        }
    }

    public mutating func visitRepeatedSFixed64Field(value: [Int64], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        for v in value {
            try visitSingularSFixed64Field(value: v, fieldNumber: fieldNumber)
        }
    }

    public mutating func visitRepeatedBoolField(value: [Bool], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        for v in value {
            try visitSingularBoolField(value: v, fieldNumber: fieldNumber)
        }
    }

    public mutating func visitRepeatedStringField(value: [String], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        for v in value {
            try visitSingularStringField(value: v, fieldNumber: fieldNumber)
        }
    }

    public mutating func visitRepeatedBytesField(value: [Data], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        for v in value {
            try visitSingularBytesField(value: v, fieldNumber: fieldNumber)
        }
    }

    public mutating func visitRepeatedEnumField<E: Enum>(value: [E], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        for v in value {
            try visitSingularEnumField(value: v, fieldNumber: fieldNumber)
        }
    }

    public mutating func visitRepeatedMessageField<M: Message>(value: [M], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        for v in value {
            try visitSingularMessageField(value: v, fieldNumber: fieldNumber)
        }
    }

    public mutating func visitRepeatedGroupField<G: Message>(value: [G], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        for v in value {
            try visitSingularGroupField(value: v, fieldNumber: fieldNumber)
        }
    }

    public mutating func visitPackedFloatField(value: [Float], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        try visitRepeatedFloatField(value: value, fieldNumber: fieldNumber)
    }

    public mutating func visitPackedDoubleField(value: [Double], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        try visitRepeatedDoubleField(value: value, fieldNumber: fieldNumber)
    }

    public mutating func visitPackedInt32Field(value: [Int32], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        try visitRepeatedInt32Field(value: value, fieldNumber: fieldNumber)
    }

    public mutating func visitPackedInt64Field(value: [Int64], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        try visitRepeatedInt64Field(value: value, fieldNumber: fieldNumber)
    }

    public mutating func visitPackedUInt32Field(value: [UInt32], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        try visitRepeatedUInt32Field(value: value, fieldNumber: fieldNumber)
    }

    public mutating func visitPackedUInt64Field(value: [UInt64], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        try visitRepeatedUInt64Field(value: value, fieldNumber: fieldNumber)
    }

    public mutating func visitPackedSInt32Field(value: [Int32], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        try visitPackedInt32Field(value: value, fieldNumber: fieldNumber)
    }

    public mutating func visitPackedSInt64Field(value: [Int64], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        try visitPackedInt64Field(value: value, fieldNumber: fieldNumber)
    }

    public mutating func visitPackedFixed32Field(value: [UInt32], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        try visitPackedUInt32Field(value: value, fieldNumber: fieldNumber)
    }

    public mutating func visitPackedFixed64Field(value: [UInt64], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        try visitPackedUInt64Field(value: value, fieldNumber: fieldNumber)
    }

    public mutating func visitPackedSFixed32Field(value: [Int32], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        try visitPackedInt32Field(value: value, fieldNumber: fieldNumber)
    }

    public mutating func visitPackedSFixed64Field(value: [Int64], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        try visitPackedInt64Field(value: value, fieldNumber: fieldNumber)
    }

    public mutating func visitPackedBoolField(value: [Bool], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        try visitRepeatedBoolField(value: value, fieldNumber: fieldNumber)
    }

    public mutating func visitPackedEnumField<E: Enum>(
        value: [E],
        fieldNumber: Int
    ) throws {
        assert(!value.isEmpty)
        try visitRepeatedEnumField(value: value, fieldNumber: fieldNumber)
    }

    public mutating func visitSingularGroupField<G: Message>(
        value: G,
        fieldNumber: Int
    ) throws {
        try visitSingularMessageField(value: value, fieldNumber: fieldNumber)
    }

    public mutating func visitExtensionFieldsAsMessageSet(
        fields: ExtensionFieldValueSet,
        start: Int,
        end: Int
    ) throws {
        try visitExtensionFields(fields: fields, start: start, end: end)
    }

    public mutating func visitExtensionFields(fields: ExtensionFieldValueSet, start: Int, end: Int) throws {
        try fields.traverse(visitor: &self, start: start, end: end)
    }
}
