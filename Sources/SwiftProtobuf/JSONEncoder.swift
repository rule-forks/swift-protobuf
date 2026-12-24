// Sources/SwiftProtobuf/JSONEncoder.swift - JSON Encoding support
//
// Copyright (c) 2014 - 2019 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.
///
/// JSON serialization engine.
///
// -----------------------------------------------------------------------------

internal import Google_Protocol_Buffers
internal import IETF_RFC_4648

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

private let asciiZero = UInt8(ascii: "0")
private let asciiOne = UInt8(ascii: "1")
private let asciiTwo = UInt8(ascii: "2")
private let asciiThree = UInt8(ascii: "3")
private let asciiFour = UInt8(ascii: "4")
private let asciiFive = UInt8(ascii: "5")
private let asciiSix = UInt8(ascii: "6")
private let asciiSeven = UInt8(ascii: "7")
private let asciiEight = UInt8(ascii: "8")
private let asciiNine = UInt8(ascii: "9")
private let asciiMinus = UInt8(ascii: "-")
private let asciiColon = UInt8(ascii: ":")
private let asciiComma = UInt8(ascii: ",")
private let asciiDoubleQuote = UInt8(ascii: "\"")
private let asciiBackslash = UInt8(ascii: "\\")
private let asciiOpenSquareBracket = UInt8(ascii: "[")
private let asciiCloseSquareBracket = UInt8(ascii: "]")
private let asciiOpenCurlyBracket = UInt8(ascii: "{")
private let asciiCloseCurlyBracket = UInt8(ascii: "}")
private let asciiUpperA = UInt8(ascii: "A")
private let asciiUpperB = UInt8(ascii: "B")
private let asciiUpperC = UInt8(ascii: "C")
private let asciiUpperD = UInt8(ascii: "D")
private let asciiUpperE = UInt8(ascii: "E")
private let asciiUpperF = UInt8(ascii: "F")

private let hexDigits: [UInt8] = {
    var digits = [UInt8]()
    digits.append(contentsOf: asciiZero...asciiNine)
    digits.append(contentsOf: asciiUpperA...asciiUpperF)
    return digits
}()

internal struct JSONEncoder {
    private var data = [UInt8]()
    private var separator: UInt8?

    internal init() {}
}

extension JSONEncoder {

    internal var dataResult: [UInt8] { data }

    internal var stringResult: String {
        String(decoding: data, as: UTF8.self)
    }

    internal var bytesResult: [UInt8] { data }

    internal mutating func append(staticText: StaticString) {
        let buff = unsafe UnsafeBufferPointer(start: staticText.utf8Start, count: staticText.utf8CodeUnitCount)
        unsafe data.append(contentsOf: buff)
    }

    internal mutating func appendQuoted(name: _NameMap.Name) {
        data.append(asciiDoubleQuote)
        unsafe appendEscapedStringValue(utf8Buffer: name.utf8Buffer)
        data.append(asciiDoubleQuote)
    }

    internal mutating func append(text: String) {
        data.append(contentsOf: text.utf8)
    }

    internal mutating func append(utf8Bytes: [UInt8]) {
        data.append(contentsOf: utf8Bytes)
    }

    internal mutating func startField(name: _NameMap.Name) {
        if let s = separator {
            data.append(s)
        }
        appendQuoted(name: name)
        data.append(asciiColon)
        separator = asciiComma
    }

    internal mutating func startField(name: String) {
        if let s = separator {
            data.append(s)
        }
        putStringValue(value: name)
        data.append(asciiColon)
        separator = asciiComma
    }

    internal mutating func startExtensionField(name: String) {
        if let s = separator {
            data.append(s)
        }
        append(staticText: "\"[")
        appendEscapedStringValue(string: name)
        append(staticText: "]\":")
        separator = asciiComma
    }

    internal mutating func startArray() {
        data.append(asciiOpenSquareBracket)
        separator = nil
    }

    internal mutating func endArray() {
        data.append(asciiCloseSquareBracket)
        separator = asciiComma
    }

    internal mutating func comma() {
        data.append(asciiComma)
    }

    internal mutating func startArrayObject() {
        if let s = separator {
            data.append(s)
        }
        data.append(asciiOpenCurlyBracket)
        separator = nil
    }

    internal mutating func startObject() {
        data.append(asciiOpenCurlyBracket)
        separator = nil
    }

    internal mutating func endObject() {
        data.append(asciiCloseCurlyBracket)
        separator = asciiComma
    }

    internal mutating func putNullValue() {
        append(staticText: "null")
    }

    internal mutating func putFloatValue(value: Float) {
        if value.isNaN {
            append(staticText: "\"NaN\"")
        } else if !value.isFinite {
            if value < 0 {
                append(staticText: "\"-Infinity\"")
            } else {
                append(staticText: "\"Infinity\"")
            }
        } else {
            data.append(contentsOf: value.debugDescription.utf8)
        }
    }

    internal mutating func putDoubleValue(value: Double) {
        if value.isNaN {
            append(staticText: "\"NaN\"")
        } else if !value.isFinite {
            if value < 0 {
                append(staticText: "\"-Infinity\"")
            } else {
                append(staticText: "\"Infinity\"")
            }
        } else {
            data.append(contentsOf: value.debugDescription.utf8)
        }
    }

    private mutating func appendUInt(value: UInt64) {
        if value >= 10 {
            appendUInt(value: value / 10)
        }
        data.append(asciiZero + UInt8(value % 10))
    }

    private mutating func appendInt(value: Int64) {
        if value < 0 {
            data.append(asciiMinus)
            appendUInt(value: 1 + ~UInt64(bitPattern: value))
        } else {
            appendUInt(value: UInt64(bitPattern: value))
        }
    }

    internal mutating func putEnumInt(value: Int) {
        appendInt(value: Int64(Int32(truncatingIfNeeded: value)))
    }

    internal mutating func putQuotedInt64(value: Int64) {
        data.append(asciiDoubleQuote)
        appendInt(value: value)
        data.append(asciiDoubleQuote)
    }

    internal mutating func putNonQuotedInt64(value: Int64) {
        appendInt(value: value)
    }

    internal mutating func putQuotedInt32(value: Int32) {
        data.append(asciiDoubleQuote)
        appendInt(value: Int64(value))
        data.append(asciiDoubleQuote)
    }

    internal mutating func putNonQuotedInt32(value: Int32) {
        appendInt(value: Int64(value))
    }

    internal mutating func putQuotedUInt64(value: UInt64) {
        data.append(asciiDoubleQuote)
        appendUInt(value: value)
        data.append(asciiDoubleQuote)
    }

    internal mutating func putNonQuotedUInt64(value: UInt64) {
        appendUInt(value: value)
    }

    internal mutating func putQuotedUInt32(value: UInt32) {
        data.append(asciiDoubleQuote)
        appendUInt(value: UInt64(value))
        data.append(asciiDoubleQuote)
    }

    internal mutating func putNonQuotedUInt32(value: UInt32) {
        appendUInt(value: UInt64(value))
    }

    internal mutating func putQuotedBoolValue(value: Bool) {
        data.append(asciiDoubleQuote)
        putNonQuotedBoolValue(value: value)
        data.append(asciiDoubleQuote)
    }

    internal mutating func putNonQuotedBoolValue(value: Bool) {
        if value {
            append(staticText: "true")
        } else {
            append(staticText: "false")
        }
    }

    private mutating func appendEscapedStringValue(utf8Buffer: UnsafeRawBufferPointer) {
        for unsafe b in unsafe utf8Buffer {
            switch b {
            case 8: append(staticText: "\\b")
            case 9: append(staticText: "\\t")
            case 10: append(staticText: "\\n")
            case 12: append(staticText: "\\f")
            case 13: append(staticText: "\\r")
            case 34: append(staticText: "\\\"")
            case 92: append(staticText: "\\\\")

            case 0...31, 127:
                append(staticText: "\\u00")
                data.append(hexDigits[Int(b / 16)])
                data.append(hexDigits[Int(b & 15)])

            default:
                data.append(b)
            }
        }
    }

    private mutating func appendEscapedStringValue(string: String) {
        for c in string.unicodeScalars {
            switch c.value {
            case 8: append(staticText: "\\b")
            case 9: append(staticText: "\\t")
            case 10: append(staticText: "\\n")
            case 12: append(staticText: "\\f")
            case 13: append(staticText: "\\r")
            case 34: append(staticText: "\\\"")
            case 92: append(staticText: "\\\\")

            case 0...31, 127...159:
                append(staticText: "\\u00")
                data.append(hexDigits[Int(c.value / 16)])
                data.append(hexDigits[Int(c.value & 15)])

            case 23...126:
                data.append(UInt8(truncatingIfNeeded: c.value))

            case 0x80...0x7ff:
                data.append(0xc0 + UInt8(truncatingIfNeeded: c.value >> 6))
                data.append(0x80 + UInt8(truncatingIfNeeded: c.value & 0x3f))

            case 0x800...0xffff:
                data.append(0xe0 + UInt8(truncatingIfNeeded: c.value >> 12))
                data.append(0x80 + UInt8(truncatingIfNeeded: (c.value >> 6) & 0x3f))
                data.append(0x80 + UInt8(truncatingIfNeeded: c.value & 0x3f))

            default:
                data.append(0xf0 + UInt8(truncatingIfNeeded: c.value >> 18))
                data.append(0x80 + UInt8(truncatingIfNeeded: (c.value >> 12) & 0x3f))
                data.append(0x80 + UInt8(truncatingIfNeeded: (c.value >> 6) & 0x3f))
                data.append(0x80 + UInt8(truncatingIfNeeded: c.value & 0x3f))
            }
        }
    }

    internal mutating func putStringValue(value: String) {
        data.append(asciiDoubleQuote)
        appendEscapedStringValue(string: value)
        data.append(asciiDoubleQuote)
    }

    internal mutating func putBytesValue<Bytes: SwiftProtobufContiguousBytes>(value: Bytes) {
        data.append(asciiDoubleQuote)
        unsafe value.withUnsafeBytes { body in
            var codes: [ASCII.Code] = []
            codes.reserveCapacity((body.count + 2) / 3 * 4)
            unsafe IETF.RFC.`4648`.Base64.encode(body.lazy.map { Byte(bitPattern: $0) }, into: &codes)
            data.append(contentsOf: codes.lazy.map(\.underlying))
        }
        data.append(asciiDoubleQuote)
    }
}
