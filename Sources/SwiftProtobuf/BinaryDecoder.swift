// Sources/SwiftProtobuf/BinaryDecoder.swift - Binary decoding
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
/// Protobuf binary format decoding engine.
///
/// This provides the Decoder interface that interacts directly
/// with the generated code.
///
// -----------------------------------------------------------------------------

internal import Google_Protocol_Buffers

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

@safe
internal struct BinaryDecoder: Decoder {
    private var p: UnsafeRawPointer
    private var available: Int
    private var fieldStartP: UnsafeRawPointer
    private var fieldEndP: UnsafeRawPointer?
    private var consumed = true
    internal var fieldWireFormat = WireFormat.varint
    private var fieldNumber: Int = 0
    private var extensions: (any ExtensionMap)?
    private var groupFieldNumber: Int?
    private var options: BinaryDecodingOptions

    private var recursionBudget: Int

    private var unknownData: Data?
    private var unknownOverride: Data?

    internal init(
        forReadingFrom pointer: UnsafeRawPointer,
        count: Int,
        options: BinaryDecodingOptions,
        extensions: (any ExtensionMap)? = nil
    ) {
        unsafe p = unsafe pointer
        available = count
        unsafe fieldStartP = unsafe p
        self.extensions = extensions
        self.options = options
        recursionBudget = options.messageDepthLimit
    }

    internal init(
        forReadingFrom pointer: UnsafeRawPointer,
        count: Int,
        parent: BinaryDecoder
    ) {
        unsafe self.init(
            forReadingFrom: pointer,
            count: count,
            options: parent.options,
            extensions: parent.extensions
        )
        recursionBudget = parent.recursionBudget
    }
}

extension Array {
    fileprivate mutating func reservePackedCapacity(_ n: Int) {
        if isEmpty {
            reserveCapacity(n)
        }
    }
}

extension BinaryDecoder {

    private var complete: Bool { available == 0 }

    private mutating func incrementRecursionDepth() throws {
        recursionBudget -= 1
        if recursionBudget < 0 {
            throw BinaryDecodingError.messageDepthLimit
        }
    }

    private mutating func decrementRecursionDepth() {
        recursionBudget += 1
        if recursionBudget > options.messageDepthLimit {
            fatalError("Somehow BinaryDecoding unwound more objects than it started")
        }
    }

    internal mutating func handleConflictingOneOf() throws {
    }

    internal mutating func nextFieldNumber() throws -> Int? {
        if fieldNumber > 0 {
            if let override = unknownOverride {
                assert(!options.discardUnknownFields)
                assert(fieldWireFormat != .startGroup && fieldWireFormat != .endGroup)
                if unknownData == nil {
                    unknownData = override
                } else {
                    unknownData!.append(override)
                }
                unknownOverride = nil
            } else if !consumed {
                if options.discardUnknownFields {
                    try skip()
                } else {
                    let u = try getRawField()
                    if unknownData == nil {
                        unknownData = u
                    } else {
                        unknownData!.append(u)
                    }
                }
            }
        }

        if available == 0 {
            if groupFieldNumber != nil {
                throw BinaryDecodingError.truncated
            }
            return nil
        }

        unsafe fieldStartP = unsafe p
        unsafe fieldEndP = nil
        let start = unsafe p
        let c0 = unsafe start[0]
        guard let wireFormat = WireFormat(rawValue: c0 & 7) else {
            throw BinaryDecodingError.malformedProtobuf
        }
        fieldWireFormat = wireFormat
        if (c0 & 0x80) == 0 {
            unsafe p += 1
            available -= 1
            fieldNumber = Int(c0) >> 3
        } else {
            fieldNumber = Int(c0 & 0x7f) >> 3
            if available < 2 {
                throw BinaryDecodingError.malformedProtobuf
            }
            let c1 = unsafe start[1]
            if (c1 & 0x80) == 0 {
                unsafe p += 2
                available &-= 2
                fieldNumber |= Int(c1) &<< 4
            } else {
                fieldNumber |= Int(c1 & 0x7f) &<< 4
                if available < 3 {
                    throw BinaryDecodingError.malformedProtobuf
                }
                let c2 = unsafe start[2]
                fieldNumber |= Int(c2 & 0x7f) &<< 11
                if (c2 & 0x80) == 0 {
                    unsafe p += 3
                    available &-= 3
                } else {
                    if available < 4 {
                        throw BinaryDecodingError.malformedProtobuf
                    }
                    let c3 = unsafe start[3]
                    fieldNumber |= Int(c3 & 0x7f) &<< 18
                    if (c3 & 0x80) == 0 {
                        unsafe p += 4
                        available &-= 4
                    } else {
                        if available < 5 {
                            throw BinaryDecodingError.malformedProtobuf
                        }
                        let c4 = unsafe start[4]
                        if c4 > 15 {
                            throw BinaryDecodingError.malformedProtobuf
                        }
                        fieldNumber |= Int(c4 & 0x7f) &<< 25
                        unsafe p += 5
                        available &-= 5
                    }
                }
            }
        }
        if fieldNumber != 0 {
            consumed = false

            if fieldWireFormat == .endGroup {
                guard groupFieldNumber == fieldNumber else {
                    throw BinaryDecodingError.malformedProtobuf
                }
                return nil
            }
            return fieldNumber
        }
        throw BinaryDecodingError.malformedProtobuf
    }

    internal mutating func decodeSingularFloatField(value: inout Float) throws {
        guard fieldWireFormat == WireFormat.fixed32 else {
            return
        }
        value = try decodeFloat()
        consumed = true
    }

    internal mutating func decodeSingularFloatField(value: inout Float?) throws {
        guard fieldWireFormat == WireFormat.fixed32 else {
            return
        }
        value = try decodeFloat()
        consumed = true
    }

    internal mutating func decodeRepeatedFloatField(value: inout [Float]) throws {
        switch fieldWireFormat {
        case WireFormat.fixed32:
            let i = try decodeFloat()
            value.append(i)
            consumed = true

        case WireFormat.lengthDelimited:
            let bodyBytes = try decodeVarint()
            if bodyBytes > 0 {
                let itemSize = UInt64(MemoryLayout<Float>.size)
                let itemCount = bodyBytes / itemSize
                if bodyBytes % itemSize != 0 || bodyBytes > available {
                    throw BinaryDecodingError.truncated
                }
                value.reservePackedCapacity(Int(truncatingIfNeeded: itemCount))
                for _ in 1...itemCount {
                    value.append(try decodeFloat())
                }
            }
            consumed = true

        default:
            return
        }
    }

    internal mutating func decodeSingularDoubleField(value: inout Double) throws {
        guard fieldWireFormat == WireFormat.fixed64 else {
            return
        }
        value = try decodeDouble()
        consumed = true
    }

    internal mutating func decodeSingularDoubleField(value: inout Double?) throws {
        guard fieldWireFormat == WireFormat.fixed64 else {
            return
        }
        value = try decodeDouble()
        consumed = true
    }

    internal mutating func decodeRepeatedDoubleField(value: inout [Double]) throws {
        switch fieldWireFormat {
        case WireFormat.fixed64:
            let i = try decodeDouble()
            value.append(i)
            consumed = true

        case WireFormat.lengthDelimited:
            let bodyBytes = try decodeVarint()
            if bodyBytes > 0 {
                let itemSize = UInt64(MemoryLayout<Double>.size)
                let itemCount = bodyBytes / itemSize
                if bodyBytes % itemSize != 0 || bodyBytes > available {
                    throw BinaryDecodingError.truncated
                }
                value.reservePackedCapacity(Int(truncatingIfNeeded: itemCount))
                for _ in 1...itemCount {
                    let i = try decodeDouble()
                    value.append(i)
                }
            }
            consumed = true

        default:
            return
        }
    }

    internal mutating func decodeSingularInt32Field(value: inout Int32) throws {
        guard fieldWireFormat == WireFormat.varint else {
            return
        }
        let varint = try decodeVarint()
        value = Int32(truncatingIfNeeded: varint)
        consumed = true
    }

    internal mutating func decodeSingularInt32Field(value: inout Int32?) throws {
        guard fieldWireFormat == WireFormat.varint else {
            return
        }
        let varint = try decodeVarint()
        value = Int32(truncatingIfNeeded: varint)
        consumed = true
    }

    internal mutating func decodeRepeatedInt32Field(value: inout [Int32]) throws {
        switch fieldWireFormat {
        case WireFormat.varint:
            let varint = try decodeVarint()
            value.append(Int32(truncatingIfNeeded: varint))
            consumed = true

        case WireFormat.lengthDelimited:
            var n: Int = 0
            let p = try unsafe getFieldBodyBytes(count: &n)
            let ints = unsafe Varint.countVarintsInBuffer(start: p, count: n)
            value.reservePackedCapacity(ints)
            var decoder = unsafe BinaryDecoder(forReadingFrom: p, count: n, parent: self)
            while !decoder.complete {
                let varint = try decoder.decodeVarint()
                value.append(Int32(truncatingIfNeeded: varint))
            }
            consumed = true

        default:
            return
        }
    }

    internal mutating func decodeSingularInt64Field(value: inout Int64) throws {
        guard fieldWireFormat == WireFormat.varint else {
            return
        }
        let v = try decodeVarint()
        value = Int64(bitPattern: v)
        consumed = true
    }

    internal mutating func decodeSingularInt64Field(value: inout Int64?) throws {
        guard fieldWireFormat == WireFormat.varint else {
            return
        }
        let varint = try decodeVarint()
        value = Int64(bitPattern: varint)
        consumed = true
    }

    internal mutating func decodeRepeatedInt64Field(value: inout [Int64]) throws {
        switch fieldWireFormat {
        case WireFormat.varint:
            let varint = try decodeVarint()
            value.append(Int64(bitPattern: varint))
            consumed = true

        case WireFormat.lengthDelimited:
            var n: Int = 0
            let p = try unsafe getFieldBodyBytes(count: &n)
            let ints = unsafe Varint.countVarintsInBuffer(start: p, count: n)
            value.reservePackedCapacity(ints)
            var decoder = unsafe BinaryDecoder(forReadingFrom: p, count: n, parent: self)
            while !decoder.complete {
                let varint = try decoder.decodeVarint()
                value.append(Int64(bitPattern: varint))
            }
            consumed = true

        default:
            return
        }
    }

    internal mutating func decodeSingularUInt32Field(value: inout UInt32) throws {
        guard fieldWireFormat == WireFormat.varint else {
            return
        }
        let varint = try decodeVarint()
        value = UInt32(truncatingIfNeeded: varint)
        consumed = true
    }

    internal mutating func decodeSingularUInt32Field(value: inout UInt32?) throws {
        guard fieldWireFormat == WireFormat.varint else {
            return
        }
        let varint = try decodeVarint()
        value = UInt32(truncatingIfNeeded: varint)
        consumed = true
    }

    internal mutating func decodeRepeatedUInt32Field(value: inout [UInt32]) throws {
        switch fieldWireFormat {
        case WireFormat.varint:
            let varint = try decodeVarint()
            value.append(UInt32(truncatingIfNeeded: varint))
            consumed = true

        case WireFormat.lengthDelimited:
            var n: Int = 0
            let p = try unsafe getFieldBodyBytes(count: &n)
            let ints = unsafe Varint.countVarintsInBuffer(start: p, count: n)
            value.reservePackedCapacity(ints)
            var decoder = unsafe BinaryDecoder(forReadingFrom: p, count: n, parent: self)
            while !decoder.complete {
                let t = try decoder.decodeVarint()
                value.append(UInt32(truncatingIfNeeded: t))
            }
            consumed = true

        default:
            return
        }
    }

    internal mutating func decodeSingularUInt64Field(value: inout UInt64) throws {
        guard fieldWireFormat == WireFormat.varint else {
            return
        }
        value = try decodeVarint()
        consumed = true
    }

    internal mutating func decodeSingularUInt64Field(value: inout UInt64?) throws {
        guard fieldWireFormat == WireFormat.varint else {
            return
        }
        value = try decodeVarint()
        consumed = true
    }

    internal mutating func decodeRepeatedUInt64Field(value: inout [UInt64]) throws {
        switch fieldWireFormat {
        case WireFormat.varint:
            let varint = try decodeVarint()
            value.append(varint)
            consumed = true

        case WireFormat.lengthDelimited:
            var n: Int = 0
            let p = try unsafe getFieldBodyBytes(count: &n)
            let ints = unsafe Varint.countVarintsInBuffer(start: p, count: n)
            value.reservePackedCapacity(ints)
            var decoder = unsafe BinaryDecoder(forReadingFrom: p, count: n, parent: self)
            while !decoder.complete {
                let t = try decoder.decodeVarint()
                value.append(t)
            }
            consumed = true

        default:
            return
        }
    }

    internal mutating func decodeSingularSInt32Field(value: inout Int32) throws {
        guard fieldWireFormat == WireFormat.varint else {
            return
        }
        let varint = try decodeVarint()
        let t = UInt32(truncatingIfNeeded: varint)
        value = ZigZag.decoded(t)
        consumed = true
    }

    internal mutating func decodeSingularSInt32Field(value: inout Int32?) throws {
        guard fieldWireFormat == WireFormat.varint else {
            return
        }
        let varint = try decodeVarint()
        let t = UInt32(truncatingIfNeeded: varint)
        value = ZigZag.decoded(t)
        consumed = true
    }

    internal mutating func decodeRepeatedSInt32Field(value: inout [Int32]) throws {
        switch fieldWireFormat {
        case WireFormat.varint:
            let varint = try decodeVarint()
            let t = UInt32(truncatingIfNeeded: varint)
            value.append(ZigZag.decoded(t))
            consumed = true

        case WireFormat.lengthDelimited:
            var n: Int = 0
            let p = try unsafe getFieldBodyBytes(count: &n)
            let ints = unsafe Varint.countVarintsInBuffer(start: p, count: n)
            value.reservePackedCapacity(ints)
            var decoder = unsafe BinaryDecoder(forReadingFrom: p, count: n, parent: self)
            while !decoder.complete {
                let varint = try decoder.decodeVarint()
                let t = UInt32(truncatingIfNeeded: varint)
                value.append(ZigZag.decoded(t))
            }
            consumed = true

        default:
            return
        }
    }

    internal mutating func decodeSingularSInt64Field(value: inout Int64) throws {
        guard fieldWireFormat == WireFormat.varint else {
            return
        }
        let varint = try decodeVarint()
        value = ZigZag.decoded(varint)
        consumed = true
    }

    internal mutating func decodeSingularSInt64Field(value: inout Int64?) throws {
        guard fieldWireFormat == WireFormat.varint else {
            return
        }
        let varint = try decodeVarint()
        value = ZigZag.decoded(varint)
        consumed = true
    }

    internal mutating func decodeRepeatedSInt64Field(value: inout [Int64]) throws {
        switch fieldWireFormat {
        case WireFormat.varint:
            let varint = try decodeVarint()
            value.append(ZigZag.decoded(varint))
            consumed = true

        case WireFormat.lengthDelimited:
            var n: Int = 0
            let p = try unsafe getFieldBodyBytes(count: &n)
            let ints = unsafe Varint.countVarintsInBuffer(start: p, count: n)
            value.reservePackedCapacity(ints)
            var decoder = unsafe BinaryDecoder(forReadingFrom: p, count: n, parent: self)
            while !decoder.complete {
                let varint = try decoder.decodeVarint()
                value.append(ZigZag.decoded(varint))
            }
            consumed = true

        default:
            return
        }
    }

    internal mutating func decodeSingularFixed32Field(value: inout UInt32) throws {
        guard fieldWireFormat == WireFormat.fixed32 else {
            return
        }
        value = try decodeLittleEndianInteger()
        consumed = true
    }

    internal mutating func decodeSingularFixed32Field(value: inout UInt32?) throws {
        guard fieldWireFormat == WireFormat.fixed32 else {
            return
        }
        value = try decodeLittleEndianInteger()
        consumed = true
    }

    internal mutating func decodeRepeatedFixed32Field(value: inout [UInt32]) throws {
        switch fieldWireFormat {
        case WireFormat.fixed32:
            value.append(try decodeLittleEndianInteger())
            consumed = true

        case WireFormat.lengthDelimited:
            var n: Int = 0
            let p = try unsafe getFieldBodyBytes(count: &n)
            value.reservePackedCapacity(n / MemoryLayout<UInt32>.size)
            var decoder = unsafe BinaryDecoder(forReadingFrom: p, count: n, parent: self)
            while !decoder.complete {
                value.append(try decoder.decodeLittleEndianInteger())
            }
            consumed = true

        default:
            return
        }
    }

    internal mutating func decodeSingularFixed64Field(value: inout UInt64) throws {
        guard fieldWireFormat == WireFormat.fixed64 else {
            return
        }
        value = try decodeLittleEndianInteger()
        consumed = true
    }

    internal mutating func decodeSingularFixed64Field(value: inout UInt64?) throws {
        guard fieldWireFormat == WireFormat.fixed64 else {
            return
        }
        value = try decodeLittleEndianInteger()
        consumed = true
    }

    internal mutating func decodeRepeatedFixed64Field(value: inout [UInt64]) throws {
        switch fieldWireFormat {
        case WireFormat.fixed64:
            value.append(try decodeLittleEndianInteger())
            consumed = true

        case WireFormat.lengthDelimited:
            var n: Int = 0
            let p = try unsafe getFieldBodyBytes(count: &n)
            value.reservePackedCapacity(n / MemoryLayout<UInt64>.size)
            var decoder = unsafe BinaryDecoder(forReadingFrom: p, count: n, parent: self)
            while !decoder.complete {
                value.append(try decoder.decodeLittleEndianInteger())
            }
            consumed = true

        default:
            return
        }
    }

    internal mutating func decodeSingularSFixed32Field(value: inout Int32) throws {
        guard fieldWireFormat == WireFormat.fixed32 else {
            return
        }
        value = try decodeLittleEndianInteger()
        consumed = true
    }

    internal mutating func decodeSingularSFixed32Field(value: inout Int32?) throws {
        guard fieldWireFormat == WireFormat.fixed32 else {
            return
        }
        value = try decodeLittleEndianInteger()
        consumed = true
    }

    internal mutating func decodeRepeatedSFixed32Field(value: inout [Int32]) throws {
        switch fieldWireFormat {
        case WireFormat.fixed32:
            value.append(try decodeLittleEndianInteger())
            consumed = true

        case WireFormat.lengthDelimited:
            var n: Int = 0
            let p = try unsafe getFieldBodyBytes(count: &n)
            value.reservePackedCapacity(n / MemoryLayout<Int32>.size)
            var decoder = unsafe BinaryDecoder(forReadingFrom: p, count: n, parent: self)
            while !decoder.complete {
                value.append(try decoder.decodeLittleEndianInteger())
            }
            consumed = true

        default:
            return
        }
    }

    internal mutating func decodeSingularSFixed64Field(value: inout Int64) throws {
        guard fieldWireFormat == WireFormat.fixed64 else {
            return
        }
        value = try decodeLittleEndianInteger()
        consumed = true
    }

    internal mutating func decodeSingularSFixed64Field(value: inout Int64?) throws {
        guard fieldWireFormat == WireFormat.fixed64 else {
            return
        }
        value = try decodeLittleEndianInteger()
        consumed = true
    }

    internal mutating func decodeRepeatedSFixed64Field(value: inout [Int64]) throws {
        switch fieldWireFormat {
        case WireFormat.fixed64:
            value.append(try decodeLittleEndianInteger())
            consumed = true

        case WireFormat.lengthDelimited:
            var n: Int = 0
            let p = try unsafe getFieldBodyBytes(count: &n)
            value.reservePackedCapacity(n / MemoryLayout<Int64>.size)
            var decoder = unsafe BinaryDecoder(forReadingFrom: p, count: n, parent: self)
            while !decoder.complete {
                value.append(try decoder.decodeLittleEndianInteger())
            }
            consumed = true

        default:
            return
        }
    }

    internal mutating func decodeSingularBoolField(value: inout Bool) throws {
        guard fieldWireFormat == WireFormat.varint else {
            return
        }
        value = try decodeVarint() != 0
        consumed = true
    }

    internal mutating func decodeSingularBoolField(value: inout Bool?) throws {
        guard fieldWireFormat == WireFormat.varint else {
            return
        }
        value = try decodeVarint() != 0
        consumed = true
    }

    internal mutating func decodeRepeatedBoolField(value: inout [Bool]) throws {
        switch fieldWireFormat {
        case WireFormat.varint:
            let varint = try decodeVarint()
            value.append(varint != 0)
            consumed = true

        case WireFormat.lengthDelimited:
            var n: Int = 0
            let p = try unsafe getFieldBodyBytes(count: &n)
            let ints = unsafe Varint.countVarintsInBuffer(start: p, count: n)
            value.reservePackedCapacity(ints)
            var decoder = unsafe BinaryDecoder(forReadingFrom: p, count: n, parent: self)
            while !decoder.complete {
                let t = try decoder.decodeVarint()
                value.append(t != 0)
            }
            consumed = true

        default:
            return
        }
    }

    internal mutating func decodeSingularStringField(value: inout String) throws {
        guard fieldWireFormat == WireFormat.lengthDelimited else {
            return
        }
        var n: Int = 0
        let p = try unsafe getFieldBodyBytes(count: &n)
        guard let s = unsafe utf8ToString(bytes: p, count: n) else {
            throw BinaryDecodingError.invalidUTF8
        }
        value = s
        consumed = true
    }

    internal mutating func decodeSingularStringField(value: inout String?) throws {
        guard fieldWireFormat == WireFormat.lengthDelimited else {
            return
        }
        var n: Int = 0
        let p = try unsafe getFieldBodyBytes(count: &n)
        guard let s = unsafe utf8ToString(bytes: p, count: n) else {
            throw BinaryDecodingError.invalidUTF8
        }
        value = s
        consumed = true
    }

    internal mutating func decodeRepeatedStringField(value: inout [String]) throws {
        switch fieldWireFormat {
        case WireFormat.lengthDelimited:
            var n: Int = 0
            let p = try unsafe getFieldBodyBytes(count: &n)
            guard let s = unsafe utf8ToString(bytes: p, count: n) else {
                throw BinaryDecodingError.invalidUTF8
            }
            value.append(s)
            consumed = true

        default:
            return
        }
    }

    internal mutating func decodeSingularBytesField(value: inout Data) throws {
        guard fieldWireFormat == WireFormat.lengthDelimited else {
            return
        }
        var n: Int = 0
        let p = try unsafe getFieldBodyBytes(count: &n)
        value = unsafe Data(bytes: p, count: n)
        consumed = true
    }

    internal mutating func decodeSingularBytesField(value: inout Data?) throws {
        guard fieldWireFormat == WireFormat.lengthDelimited else {
            return
        }
        var n: Int = 0
        let p = try unsafe getFieldBodyBytes(count: &n)
        value = unsafe Data(bytes: p, count: n)
        consumed = true
    }

    internal mutating func decodeRepeatedBytesField(value: inout [Data]) throws {
        switch fieldWireFormat {
        case WireFormat.lengthDelimited:
            var n: Int = 0
            let p = try unsafe getFieldBodyBytes(count: &n)
            unsafe value.append(Data(bytes: p, count: n))
            consumed = true

        default:
            return
        }
    }

    internal mutating func decodeSingularEnumField<E: Enum>(value: inout E?) throws where E.RawValue == Int {
        guard fieldWireFormat == WireFormat.varint else {
            return
        }
        let varint = try decodeVarint()
        if let v = E(rawValue: Int(Int32(truncatingIfNeeded: varint))) {
            value = v
            consumed = true
        }
    }

    internal mutating func decodeSingularEnumField<E: Enum>(value: inout E) throws where E.RawValue == Int {
        guard fieldWireFormat == WireFormat.varint else {
            return
        }
        let varint = try decodeVarint()
        if let v = E(rawValue: Int(Int32(truncatingIfNeeded: varint))) {
            value = v
            consumed = true
        }
    }

    internal mutating func decodeRepeatedEnumField<E: Enum>(value: inout [E]) throws where E.RawValue == Int {
        switch fieldWireFormat {
        case WireFormat.varint:
            let varint = try decodeVarint()
            if let v = E(rawValue: Int(Int32(truncatingIfNeeded: varint))) {
                value.append(v)
                consumed = true
            }

        case WireFormat.lengthDelimited:
            var n: Int = 0
            var extras: [Int32]?
            let p = try unsafe getFieldBodyBytes(count: &n)
            let ints = unsafe Varint.countVarintsInBuffer(start: p, count: n)
            value.reservePackedCapacity(ints)
            var subdecoder = unsafe BinaryDecoder(forReadingFrom: p, count: n, parent: self)
            while !subdecoder.complete {
                let u64 = try subdecoder.decodeVarint()
                let i32 = Int32(truncatingIfNeeded: u64)
                if let v = E(rawValue: Int(i32)) {
                    value.append(v)
                } else if !options.discardUnknownFields {
                    if extras == nil {
                        extras = []
                    }
                    extras!.append(i32)
                }
            }
            if let extras {
                let fieldTag = FieldTag(fieldNumber: fieldNumber, wireFormat: .lengthDelimited)
                let bodySize = extras.reduce(0) { $0 + Varint.encodedSize(of: Int64($1)) }
                let fieldSize =
                    Varint.encodedSize(of: fieldTag.rawValue) + Varint.encodedSize(of: Int64(bodySize)) + bodySize
                var field = Data(count: fieldSize)
                unsafe field.withUnsafeMutableBytes { (body: UnsafeMutableRawBufferPointer) in
                    var encoder = unsafe BinaryEncoder(forWritingInto: body)
                    encoder.startField(tag: fieldTag)
                    encoder.putVarInt(value: Int64(bodySize))
                    for v in extras {
                        encoder.putVarInt(value: Int64(v))
                    }
                }
                unknownOverride = field
            }
            consumed = true

        default:
            return
        }
    }

    internal mutating func decodeSingularMessageField<M: Message>(value: inout M?) throws {
        guard fieldWireFormat == WireFormat.lengthDelimited else {
            return
        }
        var count: Int = 0
        let p = try unsafe getFieldBodyBytes(count: &count)
        if value == nil {
            value = M()
        }
        var subDecoder = unsafe BinaryDecoder(forReadingFrom: p, count: count, parent: self)
        try subDecoder.decodeFullMessage(message: &value!)
        consumed = true
    }

    internal mutating func decodeRepeatedMessageField<M: Message>(value: inout [M]) throws {
        guard fieldWireFormat == WireFormat.lengthDelimited else {
            return
        }
        var count: Int = 0
        let p = try unsafe getFieldBodyBytes(count: &count)
        var newValue = M()
        var subDecoder = unsafe BinaryDecoder(forReadingFrom: p, count: count, parent: self)
        try subDecoder.decodeFullMessage(message: &newValue)
        value.append(newValue)
        consumed = true
    }

    internal mutating func decodeFullMessage<M: Message>(message: inout M) throws {
        assert(unknownData == nil)
        try incrementRecursionDepth()
        try message.decodeMessage(decoder: &self)
        if M.self == Google_Protobuf_Any.self {
            var any = message as! Google_Protobuf_Any
            message = Google_Protobuf_Any() as! M
            any.recordDecodedBinaryDepthBudget(recursionBudget)
            message = any as! M
        }
        decrementRecursionDepth()
        guard complete else {
            throw BinaryDecodingError.trailingGarbage
        }
        if let unknownData {
            message.unknownFields.append(protobufData: unknownData)
        }
    }

    internal mutating func decodeSingularGroupField<G: Message>(value: inout G?) throws {
        guard fieldWireFormat == WireFormat.startGroup else {
            return
        }
        if value == nil {
            value = G()
        }
        try decodeFullGroup(group: &value!, fieldNumber: fieldNumber)
        consumed = true
    }

    internal mutating func decodeRepeatedGroupField<G: Message>(value: inout [G]) throws {
        guard fieldWireFormat == WireFormat.startGroup else {
            return
        }
        var group = G()
        try decodeFullGroup(group: &group, fieldNumber: fieldNumber)
        value.append(group)
        consumed = true
    }

    private mutating func decodeFullGroup<G: Message>(group: inout G, fieldNumber: Int) throws {
        assert(fieldWireFormat == WireFormat.startGroup)
        try incrementRecursionDepth()

        var subDecoder = self
        subDecoder.groupFieldNumber = fieldNumber
        subDecoder.consumed = true
        subDecoder.unknownData = nil
        try group.decodeMessage(decoder: &subDecoder)
        guard subDecoder.fieldNumber == fieldNumber && subDecoder.fieldWireFormat == .endGroup else {
            throw BinaryDecodingError.truncated
        }
        if let groupUnknowns = subDecoder.unknownData {
            group.unknownFields.append(protobufData: groupUnknowns)
        }
        consume(length: available - subDecoder.available)
        assert(recursionBudget == subDecoder.recursionBudget)
        decrementRecursionDepth()
    }

    internal mutating func decodeMapField<KeyType, ValueType: MapValueType>(
        fieldType: _ProtobufMap<KeyType, ValueType>.Type,
        value: inout _ProtobufMap<KeyType, ValueType>.BaseType
    ) throws {
        guard fieldWireFormat == WireFormat.lengthDelimited else {
            return
        }
        var k: KeyType.BaseType?
        var v: ValueType.BaseType?
        var count: Int = 0
        let p = try unsafe getFieldBodyBytes(count: &count)
        var subdecoder = unsafe BinaryDecoder(forReadingFrom: p, count: count, parent: self)
        while let tag = try subdecoder.getTag() {
            if tag.wireFormat == .endGroup {
                throw BinaryDecodingError.malformedProtobuf
            }
            subdecoder.consumed = false
            let fieldNumber = tag.fieldNumber
            switch fieldNumber {
            case 1:
                try KeyType.decodeSingular(value: &k, from: &subdecoder)

            case 2:
                try ValueType.decodeSingular(value: &v, from: &subdecoder)

            default:
                break
            }
            if !subdecoder.consumed {
                try subdecoder.skip()
            }
        }
        if !subdecoder.complete {
            throw BinaryDecodingError.trailingGarbage
        }
        value[k ?? KeyType.proto3DefaultValue] = v ?? ValueType.proto3DefaultValue
        consumed = true
    }

    internal mutating func decodeMapField<KeyType, ValueType>(
        fieldType: _ProtobufEnumMap<KeyType, ValueType>.Type,
        value: inout _ProtobufEnumMap<KeyType, ValueType>.BaseType
    ) throws where ValueType.RawValue == Int {
        guard fieldWireFormat == WireFormat.lengthDelimited else {
            return
        }
        var k: KeyType.BaseType?
        var v: ValueType?
        var hasUnknownEnumValue = false
        var count: Int = 0
        let p = try unsafe getFieldBodyBytes(count: &count)
        var subdecoder = unsafe BinaryDecoder(forReadingFrom: p, count: count, parent: self)
        while let tag = try subdecoder.getTag() {
            if tag.wireFormat == .endGroup {
                throw BinaryDecodingError.malformedProtobuf
            }
            subdecoder.consumed = false
            let fieldNumber = tag.fieldNumber
            switch fieldNumber {
            case 1:
                try KeyType.decodeSingular(value: &k, from: &subdecoder)

            case 2:
                try subdecoder.decodeSingularEnumField(value: &v)
                if !subdecoder.consumed && tag.wireFormat == .varint {
                    hasUnknownEnumValue = true
                }

            default:
                break
            }
            if !subdecoder.consumed {
                try subdecoder.skip()
            }
        }
        if !subdecoder.complete {
            throw BinaryDecodingError.trailingGarbage
        }
        if hasUnknownEnumValue {
            return
        }
        value[k ?? KeyType.proto3DefaultValue] = v ?? ValueType()
        consumed = true
    }

    internal mutating func decodeMapField<KeyType, ValueType>(
        fieldType: _ProtobufMessageMap<KeyType, ValueType>.Type,
        value: inout _ProtobufMessageMap<KeyType, ValueType>.BaseType
    ) throws {
        guard fieldWireFormat == WireFormat.lengthDelimited else {
            return
        }
        var k: KeyType.BaseType?
        var v: ValueType?
        var count: Int = 0
        let p = try unsafe getFieldBodyBytes(count: &count)
        var subdecoder = unsafe BinaryDecoder(forReadingFrom: p, count: count, parent: self)
        while let tag = try subdecoder.getTag() {
            if tag.wireFormat == .endGroup {
                throw BinaryDecodingError.malformedProtobuf
            }
            subdecoder.consumed = false
            let fieldNumber = tag.fieldNumber
            switch fieldNumber {
            case 1:
                try KeyType.decodeSingular(value: &k, from: &subdecoder)

            case 2:
                try subdecoder.decodeSingularMessageField(value: &v)

            default:
                break
            }
            if !subdecoder.consumed {
                try subdecoder.skip()
            }
        }
        if !subdecoder.complete {
            throw BinaryDecodingError.trailingGarbage
        }
        value[k ?? KeyType.proto3DefaultValue] = v ?? ValueType()
        consumed = true
    }

    internal mutating func decodeExtensionField(
        values: inout ExtensionFieldValueSet,
        messageType: any Message.Type,
        fieldNumber: Int
    ) throws {
        if let ext = extensions?[messageType, fieldNumber] {
            try decodeExtensionField(
                values: &values,
                messageType: messageType,
                fieldNumber: fieldNumber,
                messageExtension: ext
            )
        }
    }

    private mutating func decodeExtensionField(
        values: inout ExtensionFieldValueSet,
        messageType: any Message.Type,
        fieldNumber: Int,
        messageExtension ext: any AnyMessageExtension
    ) throws {
        assert(!consumed)
        assert(fieldNumber == ext.fieldNumber)

        try values.modify(index: fieldNumber) { fieldValue in
            if fieldValue != nil {
                try fieldValue!.decodeExtensionField(decoder: &self)
            } else {
                fieldValue = try ext._protobuf_newField(decoder: &self)
            }
            if consumed && fieldValue == nil {
                throw BinaryDecodingError.internalExtensionError
            }
        }
    }

    internal mutating func decodeExtensionFieldsAsMessageSet(
        values: inout ExtensionFieldValueSet,
        messageType: any Message.Type
    ) throws {
        while let fieldNumber = try self.nextFieldNumber() {
            if fieldNumber == WireFormat.MessageSet.FieldNumbers.item && fieldWireFormat == WireFormat.startGroup {

                try incrementRecursionDepth()
                var subDecoder = self
                subDecoder.groupFieldNumber = fieldNumber
                subDecoder.consumed = true

                let itemResult = try subDecoder.decodeMessageSetItem(
                    values: &values,
                    messageType: messageType
                )
                switch itemResult {
                case .success:
                    consume(length: available - subDecoder.available)
                    consumed = true

                case .handleAsUnknown:
                    break

                case .malformed:
                    throw BinaryDecodingError.malformedProtobuf
                }

                assert(recursionBudget == subDecoder.recursionBudget)
                decrementRecursionDepth()
            } else if fieldWireFormat == WireFormat.lengthDelimited,
                let ext = extensions?[messageType, fieldNumber]
            {
                try decodeExtensionField(
                    values: &values,
                    messageType: messageType,
                    fieldNumber: fieldNumber,
                    messageExtension: ext
                )
                if !consumed {
                    throw BinaryDecodingError.malformedProtobuf
                }
            }
        }
    }

    private enum DecodeMessageSetItemResult {
        case success
        case handleAsUnknown
        case malformed
    }

    private mutating func decodeMessageSetItem(
        values: inout ExtensionFieldValueSet,
        messageType: any Message.Type
    ) throws -> DecodeMessageSetItemResult {

        var msgExtension: (any AnyMessageExtension)?
        var fieldData: Data?
        var gotData: Bool = false

        while let fieldNumber = try self.nextFieldNumber() {
            switch fieldNumber {
            case WireFormat.MessageSet.FieldNumbers.typeId:
                var extensionFieldNumber: Int32 = 0
                try decodeSingularInt32Field(value: &extensionFieldNumber)
                if extensionFieldNumber == 0 { return .malformed }
                if let _ = msgExtension {
                    continue
                }
                guard let ext = extensions?[messageType, Int(extensionFieldNumber)] else {
                    return .handleAsUnknown
                }
                msgExtension = ext

                if let data = fieldData {
                    var wasDecoded = false
                    try unsafe data.withUnsafeBytes { (body: UnsafeRawBufferPointer) in
                        if let baseAddress = body.baseAddress, body.count > 0 {
                            var extDecoder = unsafe BinaryDecoder(
                                forReadingFrom: baseAddress,
                                count: body.count,
                                parent: self
                            )
                            extDecoder.consumed = false
                            extDecoder.fieldWireFormat = .lengthDelimited
                            try extDecoder.decodeExtensionField(
                                values: &values,
                                messageType: messageType,
                                fieldNumber: ext.fieldNumber,
                                messageExtension: ext
                            )
                            wasDecoded = extDecoder.consumed
                        }
                    }
                    if !wasDecoded {
                        return .malformed
                    }
                    fieldData = nil
                }

            case WireFormat.MessageSet.FieldNumbers.message:
                if gotData {
                    guard fieldWireFormat == .lengthDelimited else { return .malformed }
                    try skip()
                    consumed = true
                } else if let ext = msgExtension {
                    assert(consumed == false)
                    gotData = true
                    try decodeExtensionField(
                        values: &values,
                        messageType: messageType,
                        fieldNumber: ext.fieldNumber,
                        messageExtension: ext
                    )
                    if !consumed {
                        return .malformed
                    }
                } else {
                    assert(fieldData == .none)
                    var d: Data?
                    try decodeSingularBytesField(value: &d)
                    guard let data = d else { return .malformed }
                    let payloadSize = Varint.encodedSize(of: Int64(data.count)) + data.count
                    var payload = Data(count: payloadSize)
                    unsafe payload.withUnsafeMutableBytes { (body: UnsafeMutableRawBufferPointer) in
                        var encoder = unsafe BinaryEncoder(forWritingInto: body)
                        encoder.putBytesValue(value: data)
                    }
                    fieldData = payload
                    gotData = true
                }

            default:
                try skip()
                consumed = true
            }
        }

        return .success
    }

    private mutating func consume(length: Int) {
        available -= length
        unsafe p += length
    }

    private mutating func skipOver(tag: FieldTag) throws {
        switch tag.wireFormat {
        case .varint:
            let _ = try decodeVarint()

        case .i64:
            if available < 8 {
                throw BinaryDecodingError.truncated
            }
            unsafe p += 8
            available -= 8

        case .len:
            let n = try decodeVarint()
            guard n <= UInt64(available) else {
                throw BinaryDecodingError.truncated
            }
            unsafe p += Int(n)
            available -= Int(n)

        case .sgroup:
            try incrementRecursionDepth()
            while true {
                guard let innerTag = try getTagWithoutUpdatingFieldStart() else {
                    throw BinaryDecodingError.truncated
                }
                if innerTag.wireFormat == .endGroup {
                    guard innerTag.fieldNumber == tag.fieldNumber else {
                        throw BinaryDecodingError.malformedProtobuf
                    }
                    decrementRecursionDepth()
                    break
                } else {
                    try skipOver(tag: innerTag)
                }
            }

        case .egroup:
            throw BinaryDecodingError.truncated

        case .i32:
            if available < 4 {
                throw BinaryDecodingError.truncated
            }
            unsafe p += 4
            available -= 4
        }
    }

    private mutating func skip() throws {
        if let end = unsafe fieldEndP {
            unsafe p = unsafe end
        } else {
            unsafe available += p - fieldStartP
            unsafe p = unsafe fieldStartP
            guard let tag = try getTagWithoutUpdatingFieldStart() else {
                throw BinaryDecodingError.truncated
            }
            try skipOver(tag: tag)
            unsafe fieldEndP = unsafe p
        }
    }

    private mutating func decodeVarint() throws -> UInt64 {
        if available < 1 {
            throw BinaryDecodingError.truncated
        }
        var start = unsafe p
        var length = available
        var c = unsafe start.load(fromByteOffset: 0, as: UInt8.self)
        unsafe start += 1
        length &-= 1
        if c & 0x80 == 0 {
            unsafe p = unsafe start
            available = length
            return UInt64(c)
        }
        var value = UInt64(c & 0x7f)
        var shift = UInt64(7)
        while true {
            if length < 1 || shift > 63 {
                throw BinaryDecodingError.malformedProtobuf
            }
            c = unsafe start.load(fromByteOffset: 0, as: UInt8.self)
            unsafe start += 1
            length &-= 1
            value |= UInt64(c & 0x7f) &<< shift
            if c & 0x80 == 0 {
                unsafe p = unsafe start
                available = length
                return value
            }
            shift &+= 7
        }
    }

    internal mutating func getTag() throws -> FieldTag? {
        unsafe fieldStartP = unsafe p
        unsafe fieldEndP = nil
        return try getTagWithoutUpdatingFieldStart()
    }

    private mutating func getTagWithoutUpdatingFieldStart() throws -> FieldTag? {
        if available < 1 {
            return nil
        }
        let t = try decodeVarint()
        guard t < UInt64(UInt32.max) else {
            throw BinaryDecodingError.malformedProtobuf
        }
        guard let tag = FieldTag(rawValue: UInt32(truncatingIfNeeded: t)) else {
            throw BinaryDecodingError.malformedProtobuf
        }
        fieldWireFormat = tag.wireFormat
        fieldNumber = tag.fieldNumber
        return tag
    }

    private mutating func getRawField() throws -> Data {
        try skip()
        return unsafe Data(bytes: fieldStartP, count: p - fieldStartP)
    }

    private mutating func decodeLittleEndianInteger<T: FixedWidthInteger>() throws -> T {
        let size = MemoryLayout<T>.size
        assert(size == 4 || size == 8)
        guard available >= size else { throw BinaryDecodingError.truncated }
        defer { consume(length: size) }
        return unsafe T(littleEndian: p.loadUnaligned(as: T.self))
    }

    private mutating func decodeFloat() throws -> Float {
        let nativeEndianBytes: UInt32 = try decodeLittleEndianInteger()
        return Float(bitPattern: nativeEndianBytes)
    }

    private mutating func decodeDouble() throws -> Double {
        let nativeEndianBytes: UInt64 = try decodeLittleEndianInteger()
        return Double(bitPattern: nativeEndianBytes)
    }

    private mutating func getFieldBodyBytes(count: inout Int) throws -> UnsafeRawPointer {
        let length = try decodeVarint()

        guard length < 0x7fff_ffff else {
            throw BinaryDecodingError.malformedProtobuf
        }

        guard length <= UInt64(available) else {
            throw BinaryDecodingError.truncated
        }

        count = Int(length)
        let body = unsafe p
        consume(length: count)
        return unsafe body
    }
}
