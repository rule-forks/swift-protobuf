// Sources/SwiftProtobuf/TextFormatScanner.swift - Text format decoding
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
/// Test format decoding engine.
///
// -----------------------------------------------------------------------------

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

private let asciiBell = UInt8(7)
private let asciiBackspace = UInt8(8)
private let asciiTab = UInt8(9)
private let asciiNewLine = UInt8(10)
private let asciiVerticalTab = UInt8(11)
private let asciiFormFeed = UInt8(12)
private let asciiCarriageReturn = UInt8(13)
private let asciiZero = UInt8(ascii: "0")
private let asciiOne = UInt8(ascii: "1")
private let asciiThree = UInt8(ascii: "3")
private let asciiSeven = UInt8(ascii: "7")
private let asciiNine = UInt8(ascii: "9")
private let asciiColon = UInt8(ascii: ":")
private let asciiPeriod = UInt8(ascii: ".")
private let asciiPlus = UInt8(ascii: "+")
private let asciiComma = UInt8(ascii: ",")
private let asciiSemicolon = UInt8(ascii: ";")
private let asciiDoubleQuote = UInt8(ascii: "\"")
private let asciiSingleQuote = UInt8(ascii: "\'")
private let asciiBackslash = UInt8(ascii: "\\")
private let asciiForwardSlash = UInt8(ascii: "/")
private let asciiHash = UInt8(ascii: "#")
private let asciiUnderscore = UInt8(ascii: "_")
private let asciiQuestionMark = UInt8(ascii: "?")
private let asciiTilde = UInt8(ascii: "~")
private let asciiPercent = UInt8(ascii: "%")
private let asciiExclamation: UInt8 = UInt8(ascii: "!")
private let asciiDollarSign: UInt8 = UInt8(ascii: "$")
private let asciiAmpersand: UInt8 = UInt8(ascii: "&")
private let asciiAsterisk: UInt8 = UInt8(ascii: "*")
private let asciiEquals: UInt8 = UInt8(ascii: "=")
private let asciiSpace = UInt8(ascii: " ")
private let asciiOpenParenthesis: UInt8 = UInt8(ascii: "(")
private let asciiCloseParenthesis: UInt8 = UInt8(ascii: ")")
private let asciiOpenSquareBracket = UInt8(ascii: "[")
private let asciiCloseSquareBracket = UInt8(ascii: "]")
private let asciiOpenCurlyBracket = UInt8(ascii: "{")
private let asciiCloseCurlyBracket = UInt8(ascii: "}")
private let asciiOpenAngleBracket = UInt8(ascii: "<")
private let asciiCloseAngleBracket = UInt8(ascii: ">")
private let asciiMinus = UInt8(ascii: "-")
private let asciiLowerA = UInt8(ascii: "a")
private let asciiUpperA = UInt8(ascii: "A")
private let asciiLowerB = UInt8(ascii: "b")
private let asciiLowerE = UInt8(ascii: "e")
private let asciiUpperE = UInt8(ascii: "E")
private let asciiLowerF = UInt8(ascii: "f")
private let asciiUpperF = UInt8(ascii: "F")
private let asciiLowerI = UInt8(ascii: "i")
private let asciiLowerL = UInt8(ascii: "l")
private let asciiLowerN = UInt8(ascii: "n")
private let asciiLowerR = UInt8(ascii: "r")
private let asciiLowerS = UInt8(ascii: "s")
private let asciiLowerT = UInt8(ascii: "t")
private let asciiUpperT = UInt8(ascii: "T")
private let asciiLowerU = UInt8(ascii: "u")
private let asciiUpperU = UInt8(ascii: "U")
private let asciiLowerV = UInt8(ascii: "v")
private let asciiLowerX = UInt8(ascii: "x")
private let asciiLowerY = UInt8(ascii: "y")
private let asciiLowerZ = UInt8(ascii: "z")
private let asciiUpperZ = UInt8(ascii: "Z")

private let maxFieldNumLength: Int = 9

private func fromHexDigit(_ c: UInt8) -> UInt8? {
    if c >= asciiZero && c <= asciiNine {
        return c - asciiZero
    }
    if c >= asciiUpperA && c <= asciiUpperF {
        return c - asciiUpperA + UInt8(10)
    }
    if c >= asciiLowerA && c <= asciiLowerF {
        return c - asciiLowerA + UInt8(10)
    }
    return nil
}

private func uint32FromHexDigit(_ c: UInt8) -> UInt32? {
    guard let u8 = fromHexDigit(c) else {
        return nil
    }
    return UInt32(u8)
}

private func decodeString(_ s: String) -> String? {

    func read4HexDigits(_ i: inout String.UTF8View.Iterator) -> UInt32? {
        if let digit1 = i.next(),
            let d1 = uint32FromHexDigit(digit1),
            let digit2 = i.next(),
            let d2 = uint32FromHexDigit(digit2),
            let digit3 = i.next(),
            let d3 = uint32FromHexDigit(digit3),
            let digit4 = i.next(),
            let d4 = uint32FromHexDigit(digit4)
        {
            return (d1 << 12) + (d2 << 8) + (d3 << 4) + d4
        }
        return nil
    }

    var out = [UInt8]()
    var bytes = s.utf8.makeIterator()
    while let byte = bytes.next() {
        switch byte {
        case asciiBackslash:
            guard let escaped = bytes.next() else {
                return nil
            }
            switch escaped {
            case asciiZero...asciiSeven:
                let savedPosition = bytes
                let digit1 = escaped
                let digit1Value = digit1 - asciiZero
                if let digit2 = bytes.next(),
                    digit2 >= asciiZero && digit2 <= asciiSeven
                {
                    let digit2Value = digit2 - asciiZero
                    let innerSavedPosition = bytes
                    if let digit3 = bytes.next(),
                        digit3 >= asciiZero && digit3 <= asciiSeven
                    {
                        let digit3Value = digit3 - asciiZero
                        let n = digit1Value &* 64 &+ digit2Value &* 8 &+ digit3Value
                        out.append(n)
                    } else {
                        let n = digit1Value * 8 + digit2Value
                        out.append(n)
                        bytes = innerSavedPosition
                    }
                } else {
                    let n = digit1Value
                    out.append(n)
                    bytes = savedPosition
                }

            case asciiLowerU, asciiUpperU:
                guard let first = read4HexDigits(&bytes) else { return nil }
                var codePoint = first
                if escaped == asciiUpperU {
                    guard let second = read4HexDigits(&bytes) else { return nil }
                    codePoint = (codePoint << 16) + second
                }
                switch codePoint {
                case 0...0x7f:
                    out.append(UInt8(truncatingIfNeeded: codePoint))

                case 0x80...0x7ff:
                    out.append(0xC0 + UInt8(truncatingIfNeeded: codePoint >> 6))
                    out.append(0x80 + UInt8(truncatingIfNeeded: codePoint & 0x3F))

                case 0x800...0xffff:
                    out.append(0xE0 + UInt8(truncatingIfNeeded: codePoint >> 12))
                    out.append(0x80 + UInt8(truncatingIfNeeded: (codePoint >> 6) & 0x3F))
                    out.append(0x80 + UInt8(truncatingIfNeeded: codePoint & 0x3F))

                case 0x10000...0x10FFFF:
                    out.append(0xF0 + UInt8(truncatingIfNeeded: codePoint >> 18))
                    out.append(0x80 + UInt8(truncatingIfNeeded: (codePoint >> 12) & 0x3F))
                    out.append(0x80 + UInt8(truncatingIfNeeded: (codePoint >> 6) & 0x3F))
                    out.append(0x80 + UInt8(truncatingIfNeeded: codePoint & 0x3F))

                default:
                    return nil
                }

            case asciiLowerX:
                guard let byte = bytes.next(), let digit = fromHexDigit(byte) else {
                    return nil
                }
                var n = digit
                let savedPosition = bytes
                if let byte = bytes.next(), let digit = fromHexDigit(byte) {
                    n = n &* 16 + digit
                } else {
                    bytes = savedPosition
                }
                out.append(n)

            case asciiLowerA:
                out.append(asciiBell)

            case asciiLowerB:
                out.append(asciiBackspace)

            case asciiLowerF:
                out.append(asciiFormFeed)

            case asciiLowerN:
                out.append(asciiNewLine)

            case asciiLowerR:
                out.append(asciiCarriageReturn)

            case asciiLowerT:
                out.append(asciiTab)

            case asciiLowerV:
                out.append(asciiVerticalTab)

            case asciiDoubleQuote,
                asciiSingleQuote,
                asciiQuestionMark,
                asciiBackslash:
                out.append(escaped)

            default:
                return nil
            }

        default:
            out.append(byte)
        }
    }
    return out.withUnsafeBufferPointer { ptr in
        guard let addr = ptr.baseAddress else {
            return String()
        }
        return unsafe utf8ToString(bytes: addr, count: ptr.count)
    }
}

@safe
internal struct TextFormatScanner {
    internal let extensions: (any ExtensionMap)?
    private var p: UnsafeRawPointer
    private let end: UnsafeRawPointer
    private let doubleParser = DoubleParser()

    internal let options: TextFormatDecodingOptions
    internal var recursionBudget: Int

    internal var complete: Bool { unsafe p == end }

    internal init(
        utf8Pointer: UnsafeRawPointer,
        count: Int,
        options: TextFormatDecodingOptions,
        extensions: (any ExtensionMap)? = nil
    ) {
        unsafe p = unsafe utf8Pointer
        unsafe end = unsafe p + count
        self.extensions = extensions
        self.options = options
        recursionBudget = options.messageDepthLimit - 1
        skipWhitespace()
    }

    private mutating func incrementRecursionDepth() throws {
        recursionBudget -= 1
        if recursionBudget < 0 {
            throw TextFormatDecodingError.messageDepthLimit
        }
    }

    private mutating func decrementRecursionDepth() {
        recursionBudget += 1
        if recursionBudget > options.messageDepthLimit {
            fatalError("Somehow TextFormatDecoding unwound more objects than it started")
        }
    }

    private mutating func skipWhitespace() {
        while unsafe p != end {
            let u = unsafe p[0]
            switch u {
            case asciiSpace,
                asciiTab,
                asciiNewLine,
                asciiVerticalTab,
                asciiFormFeed,
                asciiCarriageReturn:
                unsafe p += 1

            case asciiHash:
                unsafe p += 1
                while unsafe p != end {
                    let c = unsafe p[0]
                    unsafe p += 1
                    if c == asciiNewLine || c == asciiCarriageReturn {
                        break
                    }
                }

            default:
                return
            }
        }
    }

    private mutating func parseUTF8Identifier() -> UnsafeRawBufferPointer {
        let start = unsafe p
        loop: while unsafe p != end {
            let c = unsafe p[0]
            switch c {
            case asciiLowerA...asciiLowerZ,
                asciiUpperA...asciiUpperZ,
                asciiZero...asciiNine,
                asciiUnderscore:
                unsafe p += 1

            default:
                break loop
            }
        }
        let s = unsafe UnsafeRawBufferPointer(start: start, count: p - start)
        skipWhitespace()
        return unsafe s
    }

    private mutating func parseIdentifier() -> String {
        let buff = unsafe parseUTF8Identifier()
        return unsafe String(decoding: buff, as: UTF8.self)
    }

    private mutating func validateAndCountBytesFromString(terminator: UInt8, sawBackslash: inout Bool) throws -> Int {
        var count = 0
        let start = unsafe p
        sawBackslash = false
        while unsafe p != end {
            let byte = unsafe p[0]
            unsafe p += 1
            if byte == terminator {
                unsafe p = unsafe start
                return count
            }
            switch byte {
            case asciiNewLine, asciiCarriageReturn:
                throw TextFormatDecodingError.malformedText

            case asciiBackslash:
                sawBackslash = true
                if unsafe p != end {
                    let escaped = unsafe p[0]
                    unsafe p += 1
                    switch escaped {
                    case asciiZero...asciiSeven:
                        if unsafe p != end, unsafe p[0] >= asciiZero, unsafe p[0] <= asciiSeven {
                            unsafe p += 1
                            if unsafe p != end, unsafe p[0] >= asciiZero, unsafe p[0] <= asciiSeven {
                                if escaped > asciiThree {
                                    throw TextFormatDecodingError.malformedText
                                }
                                unsafe p += 1
                            }
                        }
                        count += 1

                    case asciiLowerU, asciiUpperU:
                        let numDigits = (escaped == asciiLowerU) ? 4 : 8
                        guard unsafe (end - p) >= numDigits else {
                            throw TextFormatDecodingError.malformedText
                        }
                        var codePoint: UInt32 = 0
                        for i in 0..<numDigits {
                            guard let digit = unsafe uint32FromHexDigit(p[i]) else {
                                throw TextFormatDecodingError.malformedText
                            }
                            codePoint = (codePoint << 4) + digit
                        }
                        unsafe p += numDigits
                        switch codePoint {
                        case 0...0x7f:
                            count += 1

                        case 0x80...0x7ff:
                            count += 2

                        case 0xD800...0xDFFF:
                            throw TextFormatDecodingError.malformedText

                        case 0x800...0xffff:
                            count += 3

                        case 0x10000...0x10FFFF:
                            count += 4

                        default:
                            throw TextFormatDecodingError.malformedText
                        }

                    case asciiLowerX:
                        guard unsafe p != end && fromHexDigit(p[0]) != nil else {
                            throw TextFormatDecodingError.malformedText
                        }
                        unsafe p += 1
                        if unsafe p != end && fromHexDigit(p[0]) != nil {
                            unsafe p += 1
                        }
                        count += 1

                    case asciiLowerA,
                        asciiLowerB,
                        asciiLowerF,
                        asciiLowerN,
                        asciiLowerR,
                        asciiLowerT,
                        asciiLowerV,
                        asciiSingleQuote,
                        asciiDoubleQuote,
                        asciiQuestionMark,
                        asciiBackslash:
                        count += 1

                    default:
                        throw TextFormatDecodingError.malformedText
                    }
                }

            default:
                count += 1
            }
        }
        throw TextFormatDecodingError.malformedText
    }

    private mutating func parseBytesFromString(terminator: UInt8, into data: inout Data) {
        unsafe data.withUnsafeMutableBytes {
            (body: UnsafeMutableRawBufferPointer) in
            if var out = body.baseAddress, body.count > 0 {
                while unsafe p[0] != terminator {
                    let byte = unsafe p[0]
                    unsafe p += 1
                    switch byte {
                    case asciiBackslash:
                        let escaped = unsafe p[0]
                        unsafe p += 1
                        switch escaped {
                        case asciiZero...asciiSeven:
                            let digit1Value = escaped - asciiZero
                            let digit2 = unsafe p[0]
                            if digit2 >= asciiZero, digit2 <= asciiSeven {
                                unsafe p += 1
                                let digit2Value = digit2 - asciiZero
                                let digit3 = unsafe p[0]
                                if digit3 >= asciiZero, digit3 <= asciiSeven {
                                    unsafe p += 1
                                    let digit3Value = digit3 - asciiZero
                                    unsafe out[0] = digit1Value &* 64 + digit2Value * 8 + digit3Value
                                    unsafe out += 1
                                } else {
                                    unsafe out[0] = digit1Value * 8 + digit2Value
                                    unsafe out += 1
                                }
                            } else {
                                unsafe out[0] = digit1Value
                                unsafe out += 1
                            }

                        case asciiLowerU, asciiUpperU:
                            let numDigits = (escaped == asciiLowerU) ? 4 : 8
                            var codePoint: UInt32 = 0
                            for i in 0..<numDigits {
                                guard let digit = unsafe uint32FromHexDigit(p[i]) else { preconditionFailure("the escape was validated") }
                                codePoint = (codePoint << 4) + digit
                            }
                            unsafe p += numDigits
                            switch codePoint {
                            case 0...0x7f:
                                unsafe out[0] = UInt8(truncatingIfNeeded: codePoint)
                                unsafe out += 1

                            case 0x80...0x7ff:
                                unsafe out[0] = 0xC0 + UInt8(truncatingIfNeeded: codePoint >> 6)
                                unsafe out[1] = 0x80 + UInt8(truncatingIfNeeded: codePoint & 0x3F)
                                unsafe out += 2

                            case 0x800...0xffff:
                                unsafe out[0] = 0xE0 + UInt8(truncatingIfNeeded: codePoint >> 12)
                                unsafe out[1] = 0x80 + UInt8(truncatingIfNeeded: (codePoint >> 6) & 0x3F)
                                unsafe out[2] = 0x80 + UInt8(truncatingIfNeeded: codePoint & 0x3F)
                                unsafe out += 3

                            case 0x10000...0x10FFFF:
                                unsafe out[0] = 0xF0 + UInt8(truncatingIfNeeded: codePoint >> 18)
                                unsafe out[1] = 0x80 + UInt8(truncatingIfNeeded: (codePoint >> 12) & 0x3F)
                                unsafe out[2] = 0x80 + UInt8(truncatingIfNeeded: (codePoint >> 6) & 0x3F)
                                unsafe out[3] = 0x80 + UInt8(truncatingIfNeeded: codePoint & 0x3F)
                                unsafe out += 4

                            default:
                                preconditionFailure()
                            }

                        case asciiLowerX:
                            guard var n = unsafe fromHexDigit(p[0]) else { preconditionFailure("the escape was validated") }
                            unsafe p += 1
                            if let digit = unsafe fromHexDigit(p[0]) {
                                n = n &* 16 &+ digit
                                unsafe p += 1
                            }
                            unsafe out[0] = n
                            unsafe out += 1

                        case asciiLowerA:
                            unsafe out[0] = asciiBell
                            unsafe out += 1

                        case asciiLowerB:
                            unsafe out[0] = asciiBackspace
                            unsafe out += 1

                        case asciiLowerF:
                            unsafe out[0] = asciiFormFeed
                            unsafe out += 1

                        case asciiLowerN:
                            unsafe out[0] = asciiNewLine
                            unsafe out += 1

                        case asciiLowerR:
                            unsafe out[0] = asciiCarriageReturn
                            unsafe out += 1

                        case asciiLowerT:
                            unsafe out[0] = asciiTab
                            unsafe out += 1

                        case asciiLowerV:
                            unsafe out[0] = asciiVerticalTab
                            unsafe out += 1

                        default:
                            unsafe out[0] = escaped
                            unsafe out += 1
                        }

                    default:
                        unsafe out[0] = byte
                        unsafe out += 1
                    }
                }
                unsafe p += 1
            }
        }
    }

    private mutating func parseStringSegment(terminator: UInt8) -> String? {
        let start = unsafe p
        var sawBackslash = false
        while unsafe p != end {
            let c = unsafe p[0]
            if c == terminator {
                let s = unsafe utf8ToString(bytes: start, count: p - start)
                unsafe p += 1
                skipWhitespace()
                guard let s, sawBackslash else {
                    return s
                }
                return decodeString(s)
            }
            unsafe p += 1
            if c == asciiBackslash {
                if unsafe p == end {
                    return nil
                }
                sawBackslash = true
                unsafe p += 1
            }
            if c == asciiNewLine || c == asciiCarriageReturn {
                return nil
            }
        }
        return nil
    }

    private func isAlphanumericNext() -> Bool {
        if unsafe p == end {
            return false
        }
        let c = unsafe p[0]
        return (c >= asciiLowerA && c <= asciiLowerZ)
            || (c >= asciiUpperA && c <= asciiUpperZ)
            || (c >= asciiZero && c <= asciiNine)
            || c == asciiUnderscore
    }

    internal mutating func nextUInt() throws -> UInt64 {
        if unsafe p == end {
            throw TextFormatDecodingError.malformedNumber
        }
        let c = unsafe p[0]
        unsafe p += 1
        if c == asciiZero {
            if unsafe p == end {
                return 0
            }
            guard unsafe p[0] == asciiLowerX else {
                var n: UInt64 = 0
                while unsafe p != end {
                    let digit = unsafe p[0]
                    if digit < asciiZero || digit > asciiSeven {
                        if isAlphanumericNext() {
                            throw TextFormatDecodingError.malformedNumber
                        }
                        skipWhitespace()
                        return n
                    }
                    let val = UInt64(digit - asciiZero)
                    if n > UInt64.max / 8 {
                        throw TextFormatDecodingError.malformedNumber
                    }
                    unsafe p += 1
                    n = n * 8 + val
                }
                skipWhitespace()
                return n
            }
            unsafe p += 1
            let digitsStart = unsafe p
            var n: UInt64 = 0
            while unsafe p != end {
                let digit = unsafe p[0]
                let val: UInt64
                switch digit {
                case asciiZero...asciiNine:
                    val = UInt64(digit - asciiZero)

                case asciiLowerA...asciiLowerF:
                    val = UInt64(digit - asciiLowerA + 10)

                case asciiUpperA...asciiUpperF:
                    val = UInt64(digit - asciiUpperA + 10)

                default:
                    if unsafe p == digitsStart || isAlphanumericNext() {
                        throw TextFormatDecodingError.malformedNumber
                    }
                    skipWhitespace()
                    return n
                }
                if n > UInt64.max / 16 {
                    throw TextFormatDecodingError.malformedNumber
                }
                unsafe p += 1
                n = n * 16 + val
            }
            if unsafe p == digitsStart {
                throw TextFormatDecodingError.malformedNumber
            }
            skipWhitespace()
            return n
        } else if c > asciiZero && c <= asciiNine {
            var n = UInt64(c - asciiZero)
            while unsafe p != end {
                let digit = unsafe p[0]
                if digit < asciiZero || digit > asciiNine {
                    if isAlphanumericNext() {
                        throw TextFormatDecodingError.malformedNumber
                    }
                    skipWhitespace()
                    return n
                }
                let val = UInt64(digit - asciiZero)
                if n > UInt64.max / 10 || n * 10 > UInt64.max - val {
                    throw TextFormatDecodingError.malformedNumber
                }
                unsafe p += 1
                n = n * 10 + val
            }
            skipWhitespace()
            return n
        }
        throw TextFormatDecodingError.malformedNumber
    }

    internal mutating func nextSInt() throws -> Int64 {
        if unsafe p == end {
            throw TextFormatDecodingError.malformedNumber
        }
        let c = unsafe p[0]
        guard c == asciiMinus else {
            let n = try nextUInt()
            if n > UInt64(bitPattern: Int64.max) {
                throw TextFormatDecodingError.malformedNumber
            }
            return Int64(bitPattern: n)
        }
        unsafe p += 1
        if unsafe p == end {
            throw TextFormatDecodingError.malformedNumber
        }
        let digit = unsafe p[0]
        if digit < asciiZero || digit > asciiNine {
            throw TextFormatDecodingError.malformedNumber
        }
        let n = try nextUInt()
        let limit: UInt64 = 0x8000_0000_0000_0000
        if n >= limit {
            guard n > limit else {
                return Int64.min
            }
            throw TextFormatDecodingError.malformedNumber
        }
        return -Int64(bitPattern: n)
    }

    internal mutating func nextStringValue() throws -> String {
        var result: String
        skipWhitespace()
        if unsafe p == end {
            throw TextFormatDecodingError.malformedText
        }
        let c = unsafe p[0]
        if c != asciiSingleQuote && c != asciiDoubleQuote {
            throw TextFormatDecodingError.malformedText
        }
        unsafe p += 1
        guard let s = parseStringSegment(terminator: c) else {
            throw TextFormatDecodingError.malformedText
        }
        result = s

        while true {
            if unsafe p == end {
                return result
            }
            let c = unsafe p[0]
            if c != asciiSingleQuote && c != asciiDoubleQuote {
                return result
            }
            unsafe p += 1
            guard let s = parseStringSegment(terminator: c) else {
                throw TextFormatDecodingError.malformedText
            }
            result.append(s)
        }
    }

    internal mutating func nextBytesValue() throws -> Data {
        var result: Data
        skipWhitespace()
        if unsafe p == end {
            throw TextFormatDecodingError.malformedText
        }
        let c = unsafe p[0]
        if c != asciiSingleQuote && c != asciiDoubleQuote {
            throw TextFormatDecodingError.malformedText
        }
        unsafe p += 1
        var sawBackslash = false
        let n = try validateAndCountBytesFromString(terminator: c, sawBackslash: &sawBackslash)
        if sawBackslash {
            result = Data(count: n)
            parseBytesFromString(terminator: c, into: &result)
        } else {
            result = unsafe Data(bytes: p, count: n)
            unsafe p += n + 1
        }

        while true {
            skipWhitespace()
            if unsafe p == end {
                return result
            }
            let c = unsafe p[0]
            if c != asciiSingleQuote && c != asciiDoubleQuote {
                return result
            }
            unsafe p += 1
            var sawBackslash = false
            let n = try validateAndCountBytesFromString(terminator: c, sawBackslash: &sawBackslash)
            if sawBackslash {
                var b = Data(count: n)
                parseBytesFromString(terminator: c, into: &b)
                result.append(b)
            } else {
                unsafe result.append(Data(bytes: p, count: n))
                unsafe p += n + 1
            }
        }
    }

    private mutating func tryParseFloatString() -> Double? {
        guard unsafe p != end else { return nil }
        let start = unsafe p
        var c = unsafe p[0]
        if c == asciiMinus {
            unsafe p += 1
            guard unsafe p != end else {
                unsafe p = unsafe start
                return nil
            }
            c = unsafe p[0]
        }
        switch c {
        case asciiZero:
            unsafe p += 1
            guard unsafe p != end else { break }
            c = unsafe p[0]
            if c >= asciiZero && c <= asciiNine {
                unsafe p = unsafe start
                return nil
            }

        case asciiPeriod:
            unsafe p += 1
            guard unsafe p != end else {
                unsafe p = unsafe start
                return nil
            }
            c = unsafe p[0]
            if c < asciiZero || c > asciiNine {
                unsafe p = unsafe start
                return nil
            }

        case asciiOne...asciiNine:
            break

        default:
            unsafe p = unsafe start
            return nil
        }
        loop: while unsafe p != end {
            let c = unsafe p[0]
            switch c {
            case asciiZero...asciiNine,
                asciiPeriod,
                asciiPlus,
                asciiMinus,
                asciiLowerE,
                asciiUpperE:
                unsafe p += 1

            case asciiLowerF, asciiUpperF:
                let d = unsafe doubleParser.utf8ToDouble(
                    bytes: UnsafeRawBufferPointer(
                        start: start,
                        count: p - start
                    ),
                    finiteOnly: false
                )
                unsafe p += 1
                if isAlphanumericNext() {
                    unsafe p = unsafe start
                    return nil
                }
                skipWhitespace()
                return d

            default:
                break loop
            }
        }
        if isAlphanumericNext() {
            unsafe p = unsafe start
            return nil
        }
        let d = unsafe doubleParser.utf8ToDouble(
            bytes: UnsafeRawBufferPointer(
                start: start,
                count: p - start
            ),
            finiteOnly: false
        )
        skipWhitespace()
        return d
    }

    private mutating func skipOptionalCharacters(bytes: [UInt8]) {
        let start = unsafe p
        for b in bytes {
            if unsafe p == end || p[0] != b {
                unsafe p = unsafe start
                return
            }
            unsafe p += 1
        }
    }

    private mutating func skipOptionalKeyword(bytes: [UInt8]) -> Bool {
        let start = unsafe p
        for b in bytes {
            if unsafe p == end {
                unsafe p = unsafe start
                return false
            }
            var c = unsafe p[0]
            if c >= asciiUpperA && c <= asciiUpperZ {
                c += asciiLowerA - asciiUpperA
            }
            if c != b {
                unsafe p = unsafe start
                return false
            }
            unsafe p += 1
        }
        if unsafe p == end {
            return true
        }
        let c = unsafe p[0]
        if (c >= asciiUpperA && c <= asciiUpperZ)
            || (c >= asciiLowerA && c <= asciiLowerZ)
        {
            unsafe p = unsafe start
            return false
        }
        skipWhitespace()
        return true
    }

    private mutating func skipOptionalNaN() -> Bool {
        let start = unsafe p
        if unsafe p != end && p[0] == asciiMinus {
            unsafe p += 1
        }
        guard skipOptionalKeyword(bytes: [asciiLowerN, asciiLowerA, asciiLowerN]) else {
            unsafe p = unsafe start
            return false
        }
        return true
    }

    private mutating func skipOptionalInfinity() -> Float? {
        if unsafe p == end {
            return nil
        }
        let start = unsafe p
        let c = unsafe p[0]
        let negated: Bool
        if c == asciiMinus {
            negated = true
            unsafe p += 1
        } else {
            negated = false
        }
        let inf = [asciiLowerI, asciiLowerN, asciiLowerF]
        let infinity = [
            asciiLowerI, asciiLowerN, asciiLowerF, asciiLowerI,
            asciiLowerN, asciiLowerI, asciiLowerT, asciiLowerY,
        ]
        if skipOptionalKeyword(bytes: inf)
            || skipOptionalKeyword(bytes: infinity)
        {
            return negated ? -Float.infinity : Float.infinity
        }
        unsafe p = unsafe start
        return nil
    }

    internal mutating func nextFloat() throws -> Float {
        if let d = tryParseFloatString() {
            return Float(d)
        }
        if skipOptionalNaN() {
            return Float.nan
        }
        if let inf = skipOptionalInfinity() {
            return inf
        }
        throw TextFormatDecodingError.malformedNumber
    }

    internal mutating func nextDouble() throws -> Double {
        if let d = tryParseFloatString() {
            return d
        }
        if skipOptionalNaN() {
            return Double.nan
        }
        if let inf = skipOptionalInfinity() {
            return Double(inf)
        }
        throw TextFormatDecodingError.malformedNumber
    }

    internal mutating func nextBool() throws -> Bool {
        skipWhitespace()
        if unsafe p == end {
            throw TextFormatDecodingError.malformedText
        }
        let c = unsafe p[0]
        unsafe p += 1
        let result: Bool
        switch c {
        case asciiZero:
            result = false

        case asciiOne:
            result = true

        case asciiLowerF, asciiUpperF:
            if unsafe p != end {
                let alse = [asciiLowerA, asciiLowerL, asciiLowerS, asciiLowerE]
                skipOptionalCharacters(bytes: alse)
            }
            result = false

        case asciiLowerT, asciiUpperT:
            if unsafe p != end {
                let rue = [asciiLowerR, asciiLowerU, asciiLowerE]
                skipOptionalCharacters(bytes: rue)
            }
            result = true

        default:
            throw TextFormatDecodingError.malformedText
        }
        if unsafe p == end {
            return result
        }
        switch unsafe p[0] {
        case asciiSpace,
            asciiTab,
            asciiNewLine,
            asciiCarriageReturn,
            asciiHash,
            asciiComma,
            asciiSemicolon,
            asciiCloseSquareBracket,
            asciiCloseCurlyBracket,
            asciiCloseAngleBracket:
            skipWhitespace()
            return result

        default:
            throw TextFormatDecodingError.malformedText
        }
    }

    internal mutating func nextOptionalEnumName() throws -> UnsafeRawBufferPointer? {
        skipWhitespace()
        if unsafe p == end {
            throw TextFormatDecodingError.malformedText
        }
        switch unsafe p[0] {
        case asciiLowerA...asciiLowerZ, asciiUpperA...asciiUpperZ, asciiUnderscore:
            return unsafe parseUTF8Identifier()

        default:
            return nil
        }
    }

    internal enum AnyField {
        case fieldNumber(Int)
        case anyURL(String)
    }

    internal mutating func nextAnyField(
        names: _NameMap,
        terminator: UInt8?
    ) throws -> AnyField? {
        guard
            let fieldNumber = try nextFieldNumber(
                names: names,
                messageType: Google_Protobuf_Any.self,
                terminator: terminator,
                stopAtAnyURL: true
            )
        else {
            return nil
        }
        if fieldNumber == 0 {
            return .anyURL(try parseComplexFieldName(allowAnyName: true))
        }
        return .fieldNumber(fieldNumber)
    }

    internal mutating func nextOptionalExtensionKey() throws -> String? {
        skipWhitespace()
        if unsafe p == end {
            return nil
        }
        guard unsafe p[0] == asciiOpenSquareBracket else {
            return nil
        }
        return try parseComplexFieldName(allowAnyName: false)
    }

    private mutating func parseComplexFieldName(allowAnyName: Bool) throws -> String {
        unsafe assert(p[0] == asciiOpenSquareBracket)
        unsafe p += 1
        skipWhitespace()
        if unsafe p == end {
            throw TextFormatDecodingError.malformedText
        }
        var start = unsafe p
        var sawPercentEncoding: Bool = false
        if allowAnyName {
            switch unsafe p[0] {
            case asciiLowerA...asciiLowerZ,
                asciiUpperA...asciiUpperZ,
                asciiZero...asciiNine,
                asciiUnderscore,
                asciiPeriod,
                asciiMinus,
                asciiTilde,
                asciiExclamation,
                asciiDollarSign,
                asciiAmpersand,
                asciiOpenParenthesis,
                asciiCloseParenthesis,
                asciiAsterisk,
                asciiEquals,
                asciiPlus,
                asciiComma,
                asciiSemicolon:
                unsafe p += 1

            case asciiPercent:
                sawPercentEncoding = true
                unsafe p += 1

            default:
                throw TextFormatDecodingError.malformedText
            }
        } else {
            switch unsafe p[0] {
            case asciiLowerA...asciiLowerZ,
                asciiUpperA...asciiUpperZ,
                asciiUnderscore:
                unsafe p += 1

            default:
                throw TextFormatDecodingError.malformedText
            }
        }
        var collector: String? = nil
        func appendCurrent() throws {
            guard unsafe p != start else { return }
            guard let complexName = unsafe utf8ToString(bytes: start, count: p - start) else {
                throw TextFormatDecodingError.malformedText
            }
            if collector == nil {
                collector = complexName
            } else {
                collector!.append(complexName)
            }
        }
        loop: while unsafe p != end {
            switch unsafe p[0] {
            case asciiLowerA...asciiLowerZ,
                asciiUpperA...asciiUpperZ,
                asciiZero...asciiNine,
                asciiUnderscore,
                asciiPeriod:
                unsafe p += 1

            case asciiCloseSquareBracket:
                break loop

            case asciiForwardSlash,
                asciiMinus,
                asciiTilde,
                asciiExclamation,
                asciiDollarSign,
                asciiAmpersand,
                asciiOpenParenthesis,
                asciiCloseParenthesis,
                asciiAsterisk,
                asciiEquals,
                asciiPlus,
                asciiComma,
                asciiSemicolon:
                guard allowAnyName else {
                    throw TextFormatDecodingError.malformedText
                }
                unsafe p += 1

            case asciiPercent:
                guard allowAnyName else {
                    throw TextFormatDecodingError.malformedText
                }
                sawPercentEncoding = true
                unsafe p += 1

            case asciiSpace,
                asciiTab,
                asciiNewLine,
                asciiVerticalTab,
                asciiFormFeed,
                asciiCarriageReturn,
                asciiHash:
                try appendCurrent()
                skipWhitespace()
                unsafe start = unsafe p

            default:
                throw TextFormatDecodingError.malformedText
            }
        }
        if unsafe p == end || p[0] != asciiCloseSquareBracket {
            throw TextFormatDecodingError.malformedText
        }
        try appendCurrent()
        guard let complexName = collector else {
            throw TextFormatDecodingError.malformedText
        }
        unsafe p += 1
        skipWhitespace()

        if sawPercentEncoding {
            func isValidHexDigit(_ c: UInt8) -> Bool {
                (c >= asciiZero && c <= asciiNine) || (c >= asciiUpperA && c <= asciiUpperF)
                    || (c >= asciiLowerA && c <= asciiLowerF)
            }
            var scan = complexName.utf8.makeIterator()
            while let byte = scan.next() {
                guard byte == asciiPercent else { continue }
                guard let firstHex = scan.next(), isValidHexDigit(firstHex),
                    let secondHex = scan.next(), isValidHexDigit(secondHex)
                else {
                    throw TextFormatDecodingError.malformedText
                }
            }
        }

        return complexName
    }

    internal mutating func nextKey(allowExtensions: Bool, allowAnyNames: Bool = false) throws -> String? {
        assert(allowExtensions || !allowAnyNames)
        skipWhitespace()
        if unsafe p == end {
            return nil
        }
        let c = unsafe p[0]
        switch c {
        case asciiOpenSquareBracket:
            if allowExtensions {
                return "[\(try parseComplexFieldName(allowAnyName: allowAnyNames))]"
            }
            throw TextFormatDecodingError.unknownField

        case asciiLowerA...asciiLowerZ,
            asciiUpperA...asciiUpperZ,
            asciiUnderscore:
            return parseIdentifier()

        case asciiOne...asciiNine:
            let start = unsafe p
            unsafe p += 1
            while unsafe p != end {
                let c = unsafe p[0]
                if c < asciiZero || c > asciiNine {
                    break
                }
                unsafe p += 1
                if unsafe p - start > maxFieldNumLength {
                    throw TextFormatDecodingError.malformedText
                }
            }
            let buff = unsafe UnsafeRawBufferPointer(start: start, count: p - start)
            skipWhitespace()
            return unsafe String(decoding: buff, as: UTF8.self)

        default:
            throw TextFormatDecodingError.malformedText
        }
    }

    internal mutating func nextFieldNumber(
        names: _NameMap,
        messageType: any Message.Type,
        terminator: UInt8?,
        stopAtAnyURL: Bool = false
    ) throws -> Int? {
        while true {
            skipWhitespace()
            if unsafe p == end {
                guard terminator == nil else {
                    throw TextFormatDecodingError.malformedText
                }
                return nil
            }
            var isReserved = false
            let c = unsafe p[0]
            switch c {
            case asciiLowerA...asciiLowerZ,
                asciiUpperA...asciiUpperZ,
                asciiUnderscore:
                let key = unsafe parseUTF8Identifier()
                if let fieldNumber = unsafe names.number(forProtoName: key) {
                    return fieldNumber
                }
                if !options.ignoreUnknownFields {
                    guard unsafe names.isReserved(name: key) else {
                        throw TextFormatDecodingError.unknownField
                    }
                    isReserved = true
                }

            case asciiOpenSquareBracket:
                if stopAtAnyURL {
                    return 0
                }
                let key = try parseComplexFieldName(allowAnyName: false)
                if let fieldNumber = extensions?.fieldNumberForProto(messageType: messageType, protoFieldName: key) {
                    return fieldNumber
                }
                if !options.ignoreUnknownExtensionFields {
                    throw TextFormatDecodingError.unknownField
                }

            case asciiOne...asciiNine:
                let start = unsafe p
                var fieldNum = Int(c) - Int(asciiZero)
                unsafe p += 1
                while unsafe p != end {
                    let c = unsafe p[0]
                    guard c >= asciiZero && c <= asciiNine else {
                        break
                    }
                    fieldNum = fieldNum &* 10 &+ (Int(c) - Int(asciiZero))
                    unsafe p += 1
                    if unsafe p - start > maxFieldNumLength {
                        throw TextFormatDecodingError.malformedText
                    }
                }
                skipWhitespace()
                if names.names(for: fieldNum) != nil {
                    return fieldNum
                }
                if !options.ignoreUnknownFields {
                    guard names.isReserved(number: Int32(truncatingIfNeeded: fieldNum)) else {
                        throw TextFormatDecodingError.unknownField
                    }
                    isReserved = true
                }

            default:
                if c == terminator {
                    let _ = skipOptionalObjectEnd(c)
                    return nil
                }
                throw TextFormatDecodingError.malformedText
            }

            assert(options.ignoreUnknownFields || options.ignoreUnknownExtensionFields || isReserved)
            try skipUnknownFieldValue()
            skipOptionalSeparator()
        }
    }

    internal mutating func skipUnknownFieldValue() throws {

        skipWhitespace()
        if skipOptionalColon() {
            if unsafe p == end {
                throw TextFormatDecodingError.malformedText
            }
            let c = unsafe p[0]
            if c != asciiOpenAngleBracket && c != asciiOpenCurlyBracket {
                try skipUnknownPrimativeFieldValue()
            } else {
                try skipUnknownMessageFieldValue()
            }
        } else {
            try skipUnknownMessageFieldValue()
        }
    }

    private func mustParseNumberAsDecimal() -> Bool {
        var scan = unsafe p
        var c = unsafe scan[0]

        if c == asciiMinus {
            unsafe scan += 1
            if unsafe scan == end { return false }
            c = unsafe scan[0]
        }

        if c == asciiPeriod {
            return false
        }

        if c == asciiZero {
            unsafe scan += 1
            if unsafe scan == end { return true }
            c = unsafe scan[0]
            if c == asciiLowerX
                || (c >= asciiZero && c <= asciiSeven)
            {
                return true
            }
            if c == asciiPeriod {
                return false
            }
        }

        return false
    }

    private mutating func skipUnknownPrimativeFieldValue(canBeList: Bool = true) throws {
        let c = unsafe p[0]

        if c == asciiSingleQuote || c == asciiDoubleQuote {
            let _ = try nextBytesValue()
            return
        }

        if skipOptionalBeginArray() {
            guard canBeList else {
                throw TextFormatDecodingError.malformedText
            }
            if skipOptionalEndArray() {
                return
            }
            while true {
                if unsafe p == end {
                    throw TextFormatDecodingError.malformedText
                }
                let c = unsafe p[0]
                if c != asciiOpenAngleBracket && c != asciiOpenCurlyBracket {
                    try skipUnknownPrimativeFieldValue(canBeList: false)
                } else {
                    try skipUnknownMessageFieldValue()
                }
                if skipOptionalEndArray() {
                    return
                }
                try skipRequiredComma()
            }
        }

        if let _ = try unsafe nextOptionalEnumName() {
            skipWhitespace()
            return
        }

        if mustParseNumberAsDecimal() {
            if c == asciiMinus {
                let _ = try nextSInt()
            } else {
                let _ = try nextUInt()
            }
        } else {
            let _ = try nextDouble()
        }
    }

    private mutating func skipUnknownMessageFieldValue() throws {

        let terminator = try skipObjectStart()
        while !skipOptionalObjectEnd(terminator) {
            if unsafe p == end {
                throw TextFormatDecodingError.malformedText
            }
            guard let _ = try nextKey(allowExtensions: true, allowAnyNames: true) else {
                throw TextFormatDecodingError.malformedText
            }
            try skipUnknownFieldValue()
            skipOptionalSeparator()
        }
    }

    private mutating func skipRequiredCharacter(_ c: UInt8) throws {
        skipWhitespace()
        guard unsafe p != end && p[0] == c else {
            throw TextFormatDecodingError.malformedText
        }
        unsafe p += 1
        skipWhitespace()
    }

    internal mutating func skipRequiredComma() throws {
        try skipRequiredCharacter(asciiComma)
    }

    internal mutating func skipRequiredColon() throws {
        try skipRequiredCharacter(asciiColon)
    }

    private mutating func skipOptionalCharacter(_ c: UInt8) -> Bool {
        if unsafe p != end && p[0] == c {
            unsafe p += 1
            skipWhitespace()
            return true
        }
        return false
    }

    internal mutating func skipOptionalColon() -> Bool {
        skipOptionalCharacter(asciiColon)
    }

    internal mutating func skipOptionalEndArray() -> Bool {
        skipOptionalCharacter(asciiCloseSquareBracket)
    }

    internal mutating func skipOptionalBeginArray() -> Bool {
        skipOptionalCharacter(asciiOpenSquareBracket)
    }

    internal mutating func skipOptionalObjectEnd(_ c: UInt8) -> Bool {
        let result = skipOptionalCharacter(c)
        if result {
            decrementRecursionDepth()
        }
        return result
    }

    internal mutating func skipOptionalSeparator() {
        if unsafe p != end {
            let c = unsafe p[0]
            if c == asciiComma || c == asciiSemicolon {
                unsafe p += 1
                skipWhitespace()
            }
        }
    }

    internal mutating func skipObjectStart() throws -> UInt8 {
        try incrementRecursionDepth()
        if unsafe p != end {
            let c = unsafe p[0]
            unsafe p += 1
            skipWhitespace()
            switch c {
            case asciiOpenCurlyBracket:
                return asciiCloseCurlyBracket

            case asciiOpenAngleBracket:
                return asciiCloseAngleBracket

            default:
                break
            }
        }
        throw TextFormatDecodingError.malformedText
    }
}
