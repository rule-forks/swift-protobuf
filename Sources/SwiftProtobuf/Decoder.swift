// Sources/SwiftProtobuf/Decoder.swift - Basic field setting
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
/// In this way, the generated code only knows about schema
/// information; the decoder logic knows how to decode particular
/// wire types based on that information.
///
// -----------------------------------------------------------------------------

#if canImport(FoundationEssentials)
    public import FoundationEssentials
#else
    public import Foundation
#endif

public protocol Decoder {
    mutating func handleConflictingOneOf() throws

    mutating func nextFieldNumber() throws -> Int?

    mutating func decodeSingularFloatField(value: inout Float) throws
    mutating func decodeSingularFloatField(value: inout Float?) throws
    mutating func decodeRepeatedFloatField(value: inout [Float]) throws
    mutating func decodeSingularDoubleField(value: inout Double) throws
    mutating func decodeSingularDoubleField(value: inout Double?) throws
    mutating func decodeRepeatedDoubleField(value: inout [Double]) throws
    mutating func decodeSingularInt32Field(value: inout Int32) throws
    mutating func decodeSingularInt32Field(value: inout Int32?) throws
    mutating func decodeRepeatedInt32Field(value: inout [Int32]) throws
    mutating func decodeSingularInt64Field(value: inout Int64) throws
    mutating func decodeSingularInt64Field(value: inout Int64?) throws
    mutating func decodeRepeatedInt64Field(value: inout [Int64]) throws
    mutating func decodeSingularUInt32Field(value: inout UInt32) throws
    mutating func decodeSingularUInt32Field(value: inout UInt32?) throws
    mutating func decodeRepeatedUInt32Field(value: inout [UInt32]) throws
    mutating func decodeSingularUInt64Field(value: inout UInt64) throws
    mutating func decodeSingularUInt64Field(value: inout UInt64?) throws
    mutating func decodeRepeatedUInt64Field(value: inout [UInt64]) throws
    mutating func decodeSingularSInt32Field(value: inout Int32) throws
    mutating func decodeSingularSInt32Field(value: inout Int32?) throws
    mutating func decodeRepeatedSInt32Field(value: inout [Int32]) throws
    mutating func decodeSingularSInt64Field(value: inout Int64) throws
    mutating func decodeSingularSInt64Field(value: inout Int64?) throws
    mutating func decodeRepeatedSInt64Field(value: inout [Int64]) throws
    mutating func decodeSingularFixed32Field(value: inout UInt32) throws
    mutating func decodeSingularFixed32Field(value: inout UInt32?) throws
    mutating func decodeRepeatedFixed32Field(value: inout [UInt32]) throws
    mutating func decodeSingularFixed64Field(value: inout UInt64) throws
    mutating func decodeSingularFixed64Field(value: inout UInt64?) throws
    mutating func decodeRepeatedFixed64Field(value: inout [UInt64]) throws
    mutating func decodeSingularSFixed32Field(value: inout Int32) throws
    mutating func decodeSingularSFixed32Field(value: inout Int32?) throws
    mutating func decodeRepeatedSFixed32Field(value: inout [Int32]) throws
    mutating func decodeSingularSFixed64Field(value: inout Int64) throws
    mutating func decodeSingularSFixed64Field(value: inout Int64?) throws
    mutating func decodeRepeatedSFixed64Field(value: inout [Int64]) throws
    mutating func decodeSingularBoolField(value: inout Bool) throws
    mutating func decodeSingularBoolField(value: inout Bool?) throws
    mutating func decodeRepeatedBoolField(value: inout [Bool]) throws
    mutating func decodeSingularStringField(value: inout String) throws
    mutating func decodeSingularStringField(value: inout String?) throws
    mutating func decodeRepeatedStringField(value: inout [String]) throws
    mutating func decodeSingularBytesField(value: inout Data) throws
    mutating func decodeSingularBytesField(value: inout Data?) throws
    mutating func decodeRepeatedBytesField(value: inout [Data]) throws

    mutating func decodeSingularEnumField<E: Enum>(value: inout E) throws where E.RawValue == Int
    mutating func decodeSingularEnumField<E: Enum>(value: inout E?) throws where E.RawValue == Int
    mutating func decodeRepeatedEnumField<E: Enum>(value: inout [E]) throws where E.RawValue == Int

    mutating func decodeSingularMessageField<M: Message>(value: inout M?) throws
    mutating func decodeRepeatedMessageField<M: Message>(value: inout [M]) throws

    mutating func decodeSingularGroupField<G: Message>(value: inout G?) throws
    mutating func decodeRepeatedGroupField<G: Message>(value: inout [G]) throws

    mutating func decodeMapField<KeyType, ValueType: MapValueType>(
        fieldType: _ProtobufMap<KeyType, ValueType>.Type,
        value: inout _ProtobufMap<KeyType, ValueType>.BaseType
    ) throws
    mutating func decodeMapField<KeyType, ValueType>(
        fieldType: _ProtobufEnumMap<KeyType, ValueType>.Type,
        value: inout _ProtobufEnumMap<KeyType, ValueType>.BaseType
    ) throws where ValueType.RawValue == Int
    mutating func decodeMapField<KeyType, ValueType>(
        fieldType: _ProtobufMessageMap<KeyType, ValueType>.Type,
        value: inout _ProtobufMessageMap<KeyType, ValueType>.BaseType
    ) throws

    mutating func decodeExtensionField(
        values: inout ExtensionFieldValueSet,
        messageType: any Message.Type,
        fieldNumber: Int
    ) throws

    mutating func decodeExtensionFieldsAsMessageSet(
        values: inout ExtensionFieldValueSet,
        messageType: any Message.Type
    ) throws
}

extension Decoder {
    public mutating func decodeExtensionFieldsAsMessageSet(
        values: inout ExtensionFieldValueSet,
        messageType: any Message.Type
    ) throws {
        while let fieldNumber = try self.nextFieldNumber() {
            try self.decodeExtensionField(
                values: &values,
                messageType: messageType,
                fieldNumber: fieldNumber
            )
        }
    }
}
