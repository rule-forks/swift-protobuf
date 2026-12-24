// Sources/SwiftProtobuf/TextFormatEncodingVisitor.swift - Text format encoding support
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
/// Text format serialization engine.
///
// -----------------------------------------------------------------------------

internal import Google_Protocol_Buffers

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

private let mapNameResolver: [Int: StaticString] = [1: "key", 2: "value"]

internal struct TextFormatEncodingVisitor: Visitor {

    private var encoder: TextFormatEncoder
    private var nameMap: _NameMap?
    private var nameResolver: [Int: StaticString]
    private var extensions: ExtensionFieldValueSet?
    private let options: TextFormatEncodingOptions
    internal var recursionBudget: Int = 99

    init(message: any Message, options: TextFormatEncodingOptions) {
        let nameMap: _NameMap?
        if let nameProviding = message as? (any _ProtoNameProviding) {
            nameMap = type(of: nameProviding)._protobuf_nameMap
        } else {
            nameMap = nil
        }
        let extensions = (message as? (any ExtensibleMessage))?._protobuf_extensionFieldValues

        self.nameMap = nameMap
        self.nameResolver = [:]
        self.extensions = extensions
        self.encoder = TextFormatEncoder()
        self.options = options
    }
}

extension TextFormatEncodingVisitor {

    var result: String {
        encoder.stringResult
    }

    private func formatFieldName(lookingUp fieldNumber: Int) -> [UInt8] {
        var bytes = [UInt8]()
        if let protoName = nameMap?.names(for: fieldNumber)?.proto {
            unsafe bytes.append(contentsOf: protoName.utf8Buffer)
        } else if let protoName = nameResolver[fieldNumber] {
            let buff = unsafe UnsafeBufferPointer(start: protoName.utf8Start, count: protoName.utf8CodeUnitCount)
            unsafe bytes.append(contentsOf: buff)
        } else if let extensionName = extensions?[fieldNumber]?.protobufExtension.fieldName {
            bytes.append(UInt8(ascii: "["))
            bytes.append(contentsOf: extensionName.utf8)
            bytes.append(UInt8(ascii: "]"))
        } else {
            bytes.append(contentsOf: fieldNumber.description.utf8)
        }
        return bytes
    }

    private mutating func emitFieldName(lookingUp fieldNumber: Int) {
        if let protoName = nameMap?.names(for: fieldNumber)?.proto {
            unsafe encoder.emitFieldName(name: protoName.utf8Buffer)
        } else if let protoName = nameResolver[fieldNumber] {
            encoder.emitFieldName(name: protoName)
        } else if let extensionName = extensions?[fieldNumber]?.protobufExtension.fieldName {
            encoder.emitExtensionFieldName(name: extensionName)
        } else {
            encoder.emitFieldNumber(number: fieldNumber)
        }
    }

    mutating func visitUnknown(bytes: Data) throws {
        if options.printUnknownFields {
            try unsafe bytes.withUnsafeBytes { (body: UnsafeRawBufferPointer) in
                if let baseAddress = body.baseAddress, body.count > 0 {
                    var binaryOptions = BinaryDecodingOptions()
                    binaryOptions.discardUnknownFields = true
                    var decoder = unsafe BinaryDecoder(
                        forReadingFrom: baseAddress,
                        count: body.count,
                        options: binaryOptions
                    )
                    try visitUnknown(decoder: &decoder)
                }
            }
        }
    }

    private mutating func visitUnknown(
        decoder: inout BinaryDecoder,
        recursionBudget: Int = 10
    ) throws {
        var groupFieldNumberStack: [Int] = []

        while let tag = try decoder.getTag() {
            switch tag.wireFormat {
            case .varint:
                encoder.emitFieldNumber(number: tag.fieldNumber)
                var value: UInt64 = 0
                encoder.startRegularField()
                try decoder.decodeSingularUInt64Field(value: &value)
                encoder.putUInt64(value: value)
                encoder.endRegularField()

            case .i64:
                encoder.emitFieldNumber(number: tag.fieldNumber)
                var value: UInt64 = 0
                encoder.startRegularField()
                try decoder.decodeSingularFixed64Field(value: &value)
                encoder.putUInt64Hex(value: value, digits: 16)
                encoder.endRegularField()

            case .len:
                encoder.emitFieldNumber(number: tag.fieldNumber)
                var bytes = Data()
                try decoder.decodeSingularBytesField(value: &bytes)
                var encodeAsBytes = true
                if bytes.count > 0 && recursionBudget > 0 {
                    unsafe bytes.withUnsafeBytes { (body: UnsafeRawBufferPointer) in
                        if let baseAddress = body.baseAddress, body.count > 0 {
                            do {
                                var testDecoder = unsafe BinaryDecoder(
                                    forReadingFrom: baseAddress,
                                    count: body.count,
                                    parent: decoder
                                )
                                while let _ = try testDecoder.nextFieldNumber() {
                                }
                                encodeAsBytes = false
                                var subDecoder = unsafe BinaryDecoder(
                                    forReadingFrom: baseAddress,
                                    count: bytes.count,
                                    parent: decoder
                                )
                                encoder.startMessageField()
                                try visitUnknown(
                                    decoder: &subDecoder,
                                    recursionBudget: recursionBudget - 1
                                )
                                encoder.endMessageField()
                            } catch {
                                encodeAsBytes = true
                            }
                        }
                    }
                }
                if encodeAsBytes {
                    encoder.startRegularField()
                    encoder.putBytesValue(value: bytes)
                    encoder.endRegularField()
                }

            case .sgroup:
                encoder.emitFieldNumber(number: tag.fieldNumber)
                encoder.startMessageField()
                groupFieldNumberStack.append(tag.fieldNumber)

            case .egroup:
                let groupFieldNumber = groupFieldNumberStack.popLast()
                assert(tag.fieldNumber == groupFieldNumber)
                encoder.endMessageField()

            case .i32:
                encoder.emitFieldNumber(number: tag.fieldNumber)
                var value: UInt32 = 0
                encoder.startRegularField()
                try decoder.decodeSingularFixed32Field(value: &value)
                encoder.putUInt64Hex(value: UInt64(value), digits: 8)
                encoder.endRegularField()
            }
        }

        assert(groupFieldNumberStack.isEmpty)
    }

    mutating func visitSingularFloatField(value: Float, fieldNumber: Int) throws {
        emitFieldName(lookingUp: fieldNumber)
        encoder.startRegularField()
        encoder.putFloatValue(value: value)
        encoder.endRegularField()
    }

    mutating func visitSingularDoubleField(value: Double, fieldNumber: Int) throws {
        emitFieldName(lookingUp: fieldNumber)
        encoder.startRegularField()
        encoder.putDoubleValue(value: value)
        encoder.endRegularField()
    }

    mutating func visitSingularInt64Field(value: Int64, fieldNumber: Int) throws {
        emitFieldName(lookingUp: fieldNumber)
        encoder.startRegularField()
        encoder.putInt64(value: value)
        encoder.endRegularField()
    }

    mutating func visitSingularUInt64Field(value: UInt64, fieldNumber: Int) throws {
        emitFieldName(lookingUp: fieldNumber)
        encoder.startRegularField()
        encoder.putUInt64(value: value)
        encoder.endRegularField()
    }

    mutating func visitSingularBoolField(value: Bool, fieldNumber: Int) throws {
        emitFieldName(lookingUp: fieldNumber)
        encoder.startRegularField()
        encoder.putBoolValue(value: value)
        encoder.endRegularField()
    }

    mutating func visitSingularStringField(value: String, fieldNumber: Int) throws {
        emitFieldName(lookingUp: fieldNumber)
        encoder.startRegularField()
        encoder.putStringValue(value: value)
        encoder.endRegularField()
    }

    mutating func visitSingularBytesField(value: Data, fieldNumber: Int) throws {
        emitFieldName(lookingUp: fieldNumber)
        encoder.startRegularField()
        encoder.putBytesValue(value: value)
        encoder.endRegularField()
    }

    mutating func visitSingularEnumField<E: Enum>(value: E, fieldNumber: Int) throws {
        emitFieldName(lookingUp: fieldNumber)
        encoder.startRegularField()
        encoder.putEnumValue(value: value)
        encoder.endRegularField()
    }

    mutating func visitSingularMessageField<M: Message>(
        value: M,
        fieldNumber: Int
    ) throws {
        emitFieldName(lookingUp: fieldNumber)

        let oldNameMap = self.nameMap
        let oldNameResolver = self.nameResolver
        let oldExtensions = self.extensions
        self.nameMap = (M.self as? any _ProtoNameProviding.Type)?._protobuf_nameMap
        self.nameResolver = [:]
        self.extensions = (value as? (any ExtensibleMessage))?._protobuf_extensionFieldValues
        encoder.startMessageField()
        recursionBudget -= 1
        if let any = value as? Google_Protobuf_Any {
            any.textTraverse(visitor: &self)
        } else {
            try! value.traverse(visitor: &self)
        }
        recursionBudget += 1
        encoder.endMessageField()
        self.extensions = oldExtensions
        self.nameResolver = oldNameResolver
        self.nameMap = oldNameMap
    }

    internal mutating func visitAnyVerbose(value: any Message, typeURL: String) {
        encoder.emitExtensionFieldName(name: typeURL)
        encoder.startMessageField()

        let oldNameMap = self.nameMap
        let oldNameResolver = self.nameResolver
        let oldExtensions = self.extensions
        self.nameMap = (type(of: value) as? any _ProtoNameProviding.Type)?._protobuf_nameMap
        self.nameResolver = [:]
        self.extensions = (value as? (any ExtensibleMessage))?._protobuf_extensionFieldValues

        recursionBudget -= 1
        if let any = value as? Google_Protobuf_Any {
            any.textTraverse(visitor: &self)
        } else {
            try! value.traverse(visitor: &self)
        }
        recursionBudget += 1

        self.extensions = oldExtensions
        self.nameResolver = oldNameResolver
        self.nameMap = oldNameMap

        encoder.endMessageField()
    }

    internal mutating func visitAnyJSONBytesField(value: Data) {
        encoder.indent()
        encoder.append(staticText: "#json: ")
        encoder.putBytesValue(value: value)
        encoder.append(staticText: "\n")
    }

    mutating func visitRepeatedFloatField(value: [Float], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        let fieldName = formatFieldName(lookingUp: fieldNumber)
        for v in value {
            encoder.emitFieldName(name: fieldName)
            encoder.startRegularField()
            encoder.putFloatValue(value: v)
            encoder.endRegularField()
        }
    }

    mutating func visitRepeatedDoubleField(value: [Double], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        let fieldName = formatFieldName(lookingUp: fieldNumber)
        for v in value {
            encoder.emitFieldName(name: fieldName)
            encoder.startRegularField()
            encoder.putDoubleValue(value: v)
            encoder.endRegularField()
        }
    }

    mutating func visitRepeatedInt32Field(value: [Int32], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        let fieldName = formatFieldName(lookingUp: fieldNumber)
        for v in value {
            encoder.emitFieldName(name: fieldName)
            encoder.startRegularField()
            encoder.putInt64(value: Int64(v))
            encoder.endRegularField()
        }
    }

    mutating func visitRepeatedInt64Field(value: [Int64], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        let fieldName = formatFieldName(lookingUp: fieldNumber)
        for v in value {
            encoder.emitFieldName(name: fieldName)
            encoder.startRegularField()
            encoder.putInt64(value: v)
            encoder.endRegularField()
        }
    }

    mutating func visitRepeatedUInt32Field(value: [UInt32], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        let fieldName = formatFieldName(lookingUp: fieldNumber)
        for v in value {
            encoder.emitFieldName(name: fieldName)
            encoder.startRegularField()
            encoder.putUInt64(value: UInt64(v))
            encoder.endRegularField()
        }
    }

    mutating func visitRepeatedUInt64Field(value: [UInt64], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        let fieldName = formatFieldName(lookingUp: fieldNumber)
        for v in value {
            encoder.emitFieldName(name: fieldName)
            encoder.startRegularField()
            encoder.putUInt64(value: v)
            encoder.endRegularField()
        }
    }

    mutating func visitRepeatedSInt32Field(value: [Int32], fieldNumber: Int) throws {
        try visitRepeatedInt32Field(value: value, fieldNumber: fieldNumber)
    }
    mutating func visitRepeatedSInt64Field(value: [Int64], fieldNumber: Int) throws {
        try visitRepeatedInt64Field(value: value, fieldNumber: fieldNumber)
    }
    mutating func visitRepeatedFixed32Field(value: [UInt32], fieldNumber: Int) throws {
        try visitRepeatedUInt32Field(value: value, fieldNumber: fieldNumber)
    }
    mutating func visitRepeatedFixed64Field(value: [UInt64], fieldNumber: Int) throws {
        try visitRepeatedUInt64Field(value: value, fieldNumber: fieldNumber)
    }
    mutating func visitRepeatedSFixed32Field(value: [Int32], fieldNumber: Int) throws {
        try visitRepeatedInt32Field(value: value, fieldNumber: fieldNumber)
    }
    mutating func visitRepeatedSFixed64Field(value: [Int64], fieldNumber: Int) throws {
        try visitRepeatedInt64Field(value: value, fieldNumber: fieldNumber)
    }

    mutating func visitRepeatedBoolField(value: [Bool], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        let fieldName = formatFieldName(lookingUp: fieldNumber)
        for v in value {
            encoder.emitFieldName(name: fieldName)
            encoder.startRegularField()
            encoder.putBoolValue(value: v)
            encoder.endRegularField()
        }
    }

    mutating func visitRepeatedStringField(value: [String], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        let fieldName = formatFieldName(lookingUp: fieldNumber)
        for v in value {
            encoder.emitFieldName(name: fieldName)
            encoder.startRegularField()
            encoder.putStringValue(value: v)
            encoder.endRegularField()
        }
    }

    mutating func visitRepeatedBytesField(value: [Data], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        let fieldName = formatFieldName(lookingUp: fieldNumber)
        for v in value {
            encoder.emitFieldName(name: fieldName)
            encoder.startRegularField()
            encoder.putBytesValue(value: v)
            encoder.endRegularField()
        }
    }

    mutating func visitRepeatedEnumField<E: Enum>(value: [E], fieldNumber: Int) throws {
        assert(!value.isEmpty)
        let fieldName = formatFieldName(lookingUp: fieldNumber)
        for v in value {
            encoder.emitFieldName(name: fieldName)
            encoder.startRegularField()
            encoder.putEnumValue(value: v)
            encoder.endRegularField()
        }
    }

    mutating func visitRepeatedMessageField<M: Message>(
        value: [M],
        fieldNumber: Int
    ) throws {
        assert(!value.isEmpty)
        let fieldName = formatFieldName(lookingUp: fieldNumber)
        let oldNameMap = self.nameMap
        let oldNameResolver = self.nameResolver
        let oldExtensions = self.extensions
        self.nameMap = (M.self as? any _ProtoNameProviding.Type)?._protobuf_nameMap
        self.nameResolver = [:]
        self.extensions = nil
        let isExtensible = M.self is any ExtensibleMessage.Type
        for v in value {
            if isExtensible {
                self.extensions = (v as? (any ExtensibleMessage))?._protobuf_extensionFieldValues
            }
            encoder.emitFieldName(name: fieldName)
            encoder.startMessageField()
            recursionBudget -= 1
            if let any = v as? Google_Protobuf_Any {
                any.textTraverse(visitor: &self)
            } else {
                try! v.traverse(visitor: &self)
            }
            recursionBudget += 1
            encoder.endMessageField()
        }
        self.extensions = oldExtensions
        self.nameResolver = oldNameResolver
        self.nameMap = oldNameMap
    }

    private mutating func iterateAndEncode<T>(
        packedValue: [T],
        fieldNumber: Int,
        encode: (T, inout TextFormatEncoder) -> Void
    ) throws {
        assert(!packedValue.isEmpty)
        emitFieldName(lookingUp: fieldNumber)
        encoder.startRegularField()
        var firstItem = true
        encoder.startArray()
        for v in packedValue {
            if !firstItem {
                encoder.arraySeparator()
            }
            encode(v, &encoder)
            firstItem = false
        }
        encoder.endArray()
        encoder.endRegularField()
    }

    mutating func visitPackedFloatField(value: [Float], fieldNumber: Int) throws {
        try iterateAndEncode(packedValue: value, fieldNumber: fieldNumber) {
            (v: Float, encoder: inout TextFormatEncoder) in
            encoder.putFloatValue(value: v)
        }
    }

    mutating func visitPackedDoubleField(value: [Double], fieldNumber: Int) throws {
        try iterateAndEncode(packedValue: value, fieldNumber: fieldNumber) {
            (v: Double, encoder: inout TextFormatEncoder) in
            encoder.putDoubleValue(value: v)
        }
    }

    mutating func visitPackedInt32Field(value: [Int32], fieldNumber: Int) throws {
        try iterateAndEncode(packedValue: value, fieldNumber: fieldNumber) {
            (v: Int32, encoder: inout TextFormatEncoder) in
            encoder.putInt64(value: Int64(v))
        }
    }

    mutating func visitPackedInt64Field(value: [Int64], fieldNumber: Int) throws {
        try iterateAndEncode(packedValue: value, fieldNumber: fieldNumber) {
            (v: Int64, encoder: inout TextFormatEncoder) in
            encoder.putInt64(value: v)
        }
    }

    mutating func visitPackedUInt32Field(value: [UInt32], fieldNumber: Int) throws {
        try iterateAndEncode(packedValue: value, fieldNumber: fieldNumber) {
            (v: UInt32, encoder: inout TextFormatEncoder) in
            encoder.putUInt64(value: UInt64(v))
        }
    }

    mutating func visitPackedUInt64Field(value: [UInt64], fieldNumber: Int) throws {
        try iterateAndEncode(packedValue: value, fieldNumber: fieldNumber) {
            (v: UInt64, encoder: inout TextFormatEncoder) in
            encoder.putUInt64(value: v)
        }
    }

    mutating func visitPackedSInt32Field(value: [Int32], fieldNumber: Int) throws {
        try visitPackedInt32Field(value: value, fieldNumber: fieldNumber)
    }

    mutating func visitPackedSInt64Field(value: [Int64], fieldNumber: Int) throws {
        try visitPackedInt64Field(value: value, fieldNumber: fieldNumber)
    }

    mutating func visitPackedFixed32Field(value: [UInt32], fieldNumber: Int) throws {
        try visitPackedUInt32Field(value: value, fieldNumber: fieldNumber)
    }

    mutating func visitPackedFixed64Field(value: [UInt64], fieldNumber: Int) throws {
        try visitPackedUInt64Field(value: value, fieldNumber: fieldNumber)
    }

    mutating func visitPackedSFixed32Field(value: [Int32], fieldNumber: Int) throws {
        try visitPackedInt32Field(value: value, fieldNumber: fieldNumber)
    }

    mutating func visitPackedSFixed64Field(value: [Int64], fieldNumber: Int) throws {
        try visitPackedInt64Field(value: value, fieldNumber: fieldNumber)
    }

    mutating func visitPackedBoolField(value: [Bool], fieldNumber: Int) throws {
        try iterateAndEncode(packedValue: value, fieldNumber: fieldNumber) {
            (v: Bool, encoder: inout TextFormatEncoder) in
            encoder.putBoolValue(value: v)
        }
    }

    mutating func visitPackedEnumField<E: Enum>(value: [E], fieldNumber: Int) throws {
        try iterateAndEncode(packedValue: value, fieldNumber: fieldNumber) {
            (v: E, encoder: inout TextFormatEncoder) in
            encoder.putEnumValue(value: v)
        }
    }

    private mutating func iterateAndEncode<K, V>(
        map: [K: V],
        fieldNumber: Int,
        isOrderedBefore: (K, K) -> Bool,
        encode: (inout TextFormatEncodingVisitor, K, V) throws -> Void
    ) throws {
        let oldNameMap = self.nameMap
        let oldNameResolver = self.nameResolver
        let oldExtensions = self.extensions

        if options.useDeterministicOrdering {
            for (k, v) in map.sorted(by: { isOrderedBefore($0.0, $1.0) }) {
                emitFieldName(lookingUp: fieldNumber)
                encoder.startMessageField()
                recursionBudget -= 1

                self.nameMap = nil
                self.nameResolver = mapNameResolver
                self.extensions = nil

                try encode(&self, k, v)

                self.extensions = oldExtensions
                self.nameResolver = oldNameResolver
                self.nameMap = oldNameMap

                recursionBudget += 1
                encoder.endMessageField()
            }
        } else {
            for (k, v) in map {
                emitFieldName(lookingUp: fieldNumber)
                encoder.startMessageField()
                recursionBudget -= 1

                self.nameMap = nil
                self.nameResolver = mapNameResolver
                self.extensions = nil

                try encode(&self, k, v)

                self.extensions = oldExtensions
                self.nameResolver = oldNameResolver
                self.nameMap = oldNameMap

                recursionBudget += 1
                encoder.endMessageField()
            }
        }
    }

    mutating func visitMapField<KeyType, ValueType: MapValueType>(
        fieldType: _ProtobufMap<KeyType, ValueType>.Type,
        value: _ProtobufMap<KeyType, ValueType>.BaseType,
        fieldNumber: Int
    ) throws {
        try iterateAndEncode(map: value, fieldNumber: fieldNumber, isOrderedBefore: KeyType._lessThan) {
            (visitor: inout TextFormatEncodingVisitor, key, value) throws in
            try KeyType.visitSingular(value: key, fieldNumber: 1, with: &visitor)
            try ValueType.visitSingular(value: value, fieldNumber: 2, with: &visitor)
        }
    }

    mutating func visitMapField<KeyType, ValueType>(
        fieldType: _ProtobufEnumMap<KeyType, ValueType>.Type,
        value: _ProtobufEnumMap<KeyType, ValueType>.BaseType,
        fieldNumber: Int
    ) throws where ValueType.RawValue == Int {
        try iterateAndEncode(map: value, fieldNumber: fieldNumber, isOrderedBefore: KeyType._lessThan) {
            (visitor: inout TextFormatEncodingVisitor, key, value) throws in
            try KeyType.visitSingular(value: key, fieldNumber: 1, with: &visitor)
            try visitor.visitSingularEnumField(value: value, fieldNumber: 2)
        }
    }

    mutating func visitMapField<KeyType, ValueType>(
        fieldType: _ProtobufMessageMap<KeyType, ValueType>.Type,
        value: _ProtobufMessageMap<KeyType, ValueType>.BaseType,
        fieldNumber: Int
    ) throws {
        try iterateAndEncode(map: value, fieldNumber: fieldNumber, isOrderedBefore: KeyType._lessThan) {
            (visitor: inout TextFormatEncodingVisitor, key, value) throws in
            try KeyType.visitSingular(value: key, fieldNumber: 1, with: &visitor)
            try visitor.visitSingularMessageField(value: value, fieldNumber: 2)
        }
    }
}
