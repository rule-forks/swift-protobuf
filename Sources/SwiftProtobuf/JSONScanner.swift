// Sources/SwiftProtobuf/JSONScanner.swift - JSON format decoding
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
/// JSON format decoding engine.
///
// -----------------------------------------------------------------------------

internal import IETF_RFC_4648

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
private let asciiEqualSign = UInt8(ascii: "=")
private let asciiUnderscore = UInt8(ascii: "_")
private let asciiQuestionMark = UInt8(ascii: "?")
private let asciiSpace = UInt8(ascii: " ")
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
private let asciiUpperI = UInt8(ascii: "I")
private let asciiLowerL = UInt8(ascii: "l")
private let asciiLowerN = UInt8(ascii: "n")
private let asciiUpperN = UInt8(ascii: "N")
private let asciiLowerR = UInt8(ascii: "r")
private let asciiLowerS = UInt8(ascii: "s")
private let asciiLowerT = UInt8(ascii: "t")
private let asciiLowerU = UInt8(ascii: "u")
private let asciiLowerZ = UInt8(ascii: "z")
private let asciiUpperZ = UInt8(ascii: "Z")

private func parseFourHexDigits(_ bytes: UnsafeRawPointer) -> UInt32? {
    var result: UInt32 = 0
    for i in 0..<4 {
        let byte = unsafe bytes.load(fromByteOffset: i, as: UInt8.self)
        let digit: UInt32
        switch byte {
        case asciiZero...asciiNine:
            digit = UInt32(byte - asciiZero)

        case asciiUpperA...asciiUpperF:
            digit = UInt32(byte - asciiUpperA) + 10

        case asciiLowerA...asciiLowerF:
            digit = UInt32(byte - asciiLowerA) + 10

        default:
            return nil
        }
        result = (result << 4) | digit
    }
    return result
}

private func parseBytes(
    source: UnsafeRawBufferPointer,
    index: inout UnsafeRawBufferPointer.Index,
    end: UnsafeRawBufferPointer.Index
) throws -> Data {
    let c = unsafe source[index]
    if c != asciiDoubleQuote {
        throw JSONDecodingError.malformedString
    }
    unsafe source.formIndex(after: &index)

    var codes: [ASCII.Code] = []
    var sawSection4Characters = false
    var sawSection5Characters = false
    while index != end, unsafe source[index] != asciiDoubleQuote {
        var digit = unsafe source[index]
        unsafe source.formIndex(after: &index)
        switch digit {
        case asciiSpace:
            continue

        case asciiBackslash:
            guard index != end, unsafe source[index] == asciiForwardSlash else {
                throw JSONDecodingError.malformedString
            }
            digit = asciiForwardSlash
            unsafe source.formIndex(after: &index)
            sawSection4Characters = true

        case asciiPlus, asciiForwardSlash:
            sawSection4Characters = true

        case asciiMinus, asciiUnderscore:
            sawSection5Characters = true

        default:
            guard digit < 0x80 else { throw JSONDecodingError.malformedString }
        }
        codes.append(ASCII.Code(digit))
    }

    if index == end || (sawSection4Characters && sawSection5Characters) {
        throw JSONDecodingError.malformedString
    }
    unsafe source.formIndex(after: &index)

    let strictness = IETF.RFC.`4648`.Strictness(rejectWhitespace: true, rejectNonzeroTrailingBits: false)
    let bytes =
        sawSection5Characters
        ? IETF.RFC.`4648`.Base64.URL.decode(codes, strictness: strictness)
        : IETF.RFC.`4648`.Base64.decode(codes, strictness: strictness, padding: .optional)
    guard let bytes else { throw JSONDecodingError.malformedString }
    return bytes.withUnsafeBytes { unsafe Data($0) }
}

private func decodeEscapedUTF8(
    rawBytes: UnsafeRawBufferPointer,
    into out: UnsafeMutablePointer<UInt8>?
) -> Int? {
    guard let rawBase = rawBytes.baseAddress else {
        return 0
    }
    let count = rawBytes.count
    var i = 0
    var written = 0

    while i < count {
        let runStart = i
        while unsafe i < count && rawBase.load(fromByteOffset: i, as: UInt8.self) != asciiBackslash {
            i += 1
        }
        let runLength = i - runStart
        if runLength > 0 {
            if let out = unsafe out {
                unsafe UnsafeMutableRawPointer(out + written).copyMemory(
                    from: rawBase + runStart,
                    byteCount: runLength
                )
            }
            written += runLength
        }
        if i == count {
            break
        }

        i += 1
        guard i < count else {
            return nil
        }
        let escaped = unsafe rawBase.load(fromByteOffset: i, as: UInt8.self)
        i += 1

        if escaped == asciiLowerU {
            guard count - i >= 4, let codePoint = unsafe parseFourHexDigits(rawBase + i) else {
                return nil
            }
            i += 4

            let scalar: UnicodeScalar
            if let directScalar = UnicodeScalar(codePoint) {
                scalar = directScalar
            } else if codePoint < 0xD800 || codePoint >= 0xE000 {
                return nil
            } else if codePoint >= 0xDC00 {
                return nil
            } else {
                guard count - i >= 6,
                    unsafe rawBase.load(fromByteOffset: i, as: UInt8.self) == asciiBackslash,
                    unsafe rawBase.load(fromByteOffset: i + 1, as: UInt8.self) == asciiLowerU,
                    let follower = unsafe parseFourHexDigits(rawBase + i + 2),
                    0xDC00 <= follower && follower < 0xE000
                else {
                    return nil
                }
                i += 6
                let high = codePoint - 0xD800
                let low = follower - 0xDC00
                let composed = 0x1_0000 + (high << 10) + low
                guard let composedScalar = UnicodeScalar(composed) else {
                    return nil
                }
                scalar = composedScalar
            }

            if let out = unsafe out {
                Unicode.UTF8.encode(scalar) { byte in
                    unsafe (out + written).initialize(to: byte)
                    written += 1
                }
            } else {
                written += Unicode.UTF8.width(scalar)
            }
        } else {
            let decodedByte: UInt8
            switch escaped {
            case asciiLowerB:
                decodedByte = asciiBackspace

            case asciiLowerF:
                decodedByte = asciiFormFeed

            case asciiLowerN:
                decodedByte = asciiNewLine

            case asciiLowerR:
                decodedByte = asciiCarriageReturn

            case asciiLowerT:
                decodedByte = asciiTab

            case asciiDoubleQuote, asciiBackslash, asciiForwardSlash:
                decodedByte = escaped

            default:
                return nil
            }
            if let out = unsafe out {
                unsafe (out + written).initialize(to: decodedByte)
            }
            written += 1
        }
    }
    return written
}

@safe
internal struct JSONScanner {
    private let source: UnsafeRawBufferPointer
    private var index: UnsafeRawBufferPointer.Index
    private var numberParser = DoubleParser()
    internal let options: JSONDecodingOptions
    internal let extensions: any ExtensionMap
    internal var recursionBudget: Int

    internal init(
        source: UnsafeRawBufferPointer,
        options: JSONDecodingOptions,
        extensions: (any ExtensionMap)?
    ) {
        unsafe self.source = unsafe source
        self.index = source.startIndex
        self.recursionBudget = options.messageDepthLimit
        self.options = options
        self.extensions = extensions ?? SimpleExtensionMap()
    }
}

extension JSONScanner {

    internal var complete: Bool {
        mutating get {
            skipWhitespace()
            return !hasMoreContent
        }
    }

    private var hasMoreContent: Bool {
        unsafe index != source.endIndex
    }

    private var currentByte: UInt8 {
        unsafe source[index]
    }

    internal mutating func incrementRecursionDepth() throws {
        recursionBudget -= 1
        if recursionBudget < 0 {
            throw JSONDecodingError.messageDepthLimit
        }
    }

    internal mutating func decrementRecursionDepth() {
        recursionBudget += 1
        if recursionBudget > options.messageDepthLimit {
            fatalError("Somehow JSONDecoding unwound more objects than it started")
        }
    }

    private mutating func advance() {
        unsafe source.formIndex(after: &index)
    }

    private mutating func skipWhitespace() {
        while hasMoreContent {
            let u = currentByte
            switch u {
            case asciiSpace, asciiTab, asciiNewLine, asciiCarriageReturn:
                advance()

            default:
                return
            }
        }
    }

    internal mutating func peekOneCharacter() throws -> Character {
        skipWhitespace()
        guard hasMoreContent else {
            throw JSONDecodingError.truncated
        }
        return Character(UnicodeScalar(UInt32(currentByte))!)
    }

    private func parseBareUInt64(
        source: UnsafeRawBufferPointer,
        index: inout UnsafeRawBufferPointer.Index,
        end: UnsafeRawBufferPointer.Index
    ) throws -> UInt64? {
        if index == end {
            throw JSONDecodingError.truncated
        }
        let start = index
        let c = unsafe source[index]
        switch c {
        case asciiZero:
            unsafe source.formIndex(after: &index)
            if index != end {
                let after = unsafe source[index]
                switch after {
                case asciiZero...asciiNine:
                    throw JSONDecodingError.leadingZero

                case asciiPeriod, asciiLowerE, asciiUpperE:
                    index = start
                    if let d = try unsafe parseBareDouble(
                        source: source,
                        index: &index,
                        end: end
                    ) {
                        if let u = UInt64(exactly: d) {
                            return u
                        }
                    }
                    throw JSONDecodingError.malformedNumber

                case asciiBackslash:
                    return nil

                default:
                    return 0
                }
            }
            return 0

        case asciiOne...asciiNine:
            var n = 0 as UInt64
            while index != end {
                let digit = unsafe source[index]
                switch digit {
                case asciiZero...asciiNine:
                    let val = UInt64(digit - asciiZero)
                    if n > UInt64.max / 10 || n * 10 > UInt64.max - val {
                        throw JSONDecodingError.numberRange
                    }
                    unsafe source.formIndex(after: &index)
                    n = n * 10 + val

                case asciiPeriod, asciiLowerE, asciiUpperE:
                    index = start
                    if let d = try unsafe parseBareDouble(
                        source: source,
                        index: &index,
                        end: end
                    ) {
                        if let u = UInt64(exactly: d) {
                            return u
                        }
                    }
                    throw JSONDecodingError.malformedNumber

                case asciiBackslash:
                    return nil

                default:
                    return n
                }
            }
            return n

        case asciiBackslash:
            return nil

        default:
            throw JSONDecodingError.malformedNumber
        }
    }

    private func parseBareSInt64(
        source: UnsafeRawBufferPointer,
        index: inout UnsafeRawBufferPointer.Index,
        end: UnsafeRawBufferPointer.Index
    ) throws -> Int64? {
        if index == end {
            throw JSONDecodingError.truncated
        }
        let c = unsafe source[index]
        if c == asciiMinus {
            unsafe source.formIndex(after: &index)
            if index == end {
                throw JSONDecodingError.truncated
            }
            let digit = unsafe source[index]
            if digit < asciiZero || digit > asciiNine {
                throw JSONDecodingError.malformedNumber
            }
            guard let n = try unsafe parseBareUInt64(source: source, index: &index, end: end) else {
                return nil
            }
            let limit: UInt64 = 0x8000_0000_0000_0000
            if n >= limit {
                guard n > limit else {
                    return Int64.min
                }
                throw JSONDecodingError.numberRange
            }
            return -Int64(bitPattern: n)
        } else if let n = try unsafe parseBareUInt64(source: source, index: &index, end: end) {
            if n > UInt64(bitPattern: Int64.max) {
                throw JSONDecodingError.numberRange
            }
            return Int64(bitPattern: n)
        } else {
            return nil
        }
    }

    private func parseBareDouble(
        source: UnsafeRawBufferPointer,
        index: inout UnsafeRawBufferPointer.Index,
        end: UnsafeRawBufferPointer.Index
    ) throws -> Double? {
        if index == end {
            throw JSONDecodingError.truncated
        }
        let start = index
        var c = unsafe source[index]
        if c == asciiBackslash {
            return nil
        }

        if c == asciiMinus {
            unsafe source.formIndex(after: &index)
            if index == end {
                index = start
                throw JSONDecodingError.truncated
            }
            c = unsafe source[index]
            if c == asciiBackslash {
                return nil
            }
        } else if c == asciiUpperN {
            return nil
        }

        if c == asciiUpperI {
            return nil
        }

        switch c {
        case asciiZero:
            unsafe source.formIndex(after: &index)
            if index == end {
                return 0.0
            }
            c = unsafe source[index]
            if c == asciiBackslash {
                return nil
            }
            if c >= asciiZero && c <= asciiNine {
                throw JSONDecodingError.leadingZero
            }

        case asciiOne...asciiNine:
            while c >= asciiZero && c <= asciiNine {
                unsafe source.formIndex(after: &index)
                if index == end {
                    guard let d = unsafe numberParser.utf8ToDouble(bytes: source, start: start, end: index) else {
                        throw JSONDecodingError.invalidUTF8
                    }
                    return d
                }
                c = unsafe source[index]
                if c == asciiBackslash {
                    return nil
                }
            }

        default:
            throw JSONDecodingError.malformedNumber
        }

        if c == asciiPeriod {
            unsafe source.formIndex(after: &index)
            if index == end {
                throw JSONDecodingError.truncated
            }
            c = unsafe source[index]
            switch c {
            case asciiZero...asciiNine:
                while c >= asciiZero && c <= asciiNine {
                    unsafe source.formIndex(after: &index)
                    if index == end {
                        guard let d = unsafe numberParser.utf8ToDouble(bytes: source, start: start, end: index) else {
                            throw JSONDecodingError.invalidUTF8
                        }
                        return d
                    }
                    c = unsafe source[index]
                    if c == asciiBackslash {
                        return nil
                    }
                }

            case asciiBackslash:
                return nil

            default:
                throw JSONDecodingError.malformedNumber
            }
        }

        if c == asciiLowerE || c == asciiUpperE {
            unsafe source.formIndex(after: &index)
            if index == end {
                throw JSONDecodingError.truncated
            }
            c = unsafe source[index]
            if c == asciiBackslash {
                return nil
            }
            if c == asciiPlus || c == asciiMinus {
                unsafe source.formIndex(after: &index)
                if index == end {
                    throw JSONDecodingError.truncated
                }
                c = unsafe source[index]
                if c == asciiBackslash {
                    return nil
                }
            }
            switch c {
            case asciiZero...asciiNine:
                while c >= asciiZero && c <= asciiNine {
                    unsafe source.formIndex(after: &index)
                    if index == end {
                        guard let d = unsafe numberParser.utf8ToDouble(bytes: source, start: start, end: index) else {
                            throw JSONDecodingError.invalidUTF8
                        }
                        return d
                    }
                    c = unsafe source[index]
                    if c == asciiBackslash {
                        return nil
                    }
                }

            default:
                throw JSONDecodingError.malformedNumber
            }
        }
        guard let d = unsafe numberParser.utf8ToDouble(bytes: source, start: start, end: index) else {
            throw JSONDecodingError.invalidUTF8
        }
        return d
    }

    @inline(__always)
    private mutating func scanQuotedStringSlice() -> (UnsafeRawBufferPointer, Bool)? {
        var sawBackslash = false
        advance()
        let start = index
        while hasMoreContent {
            switch currentByte {
            case asciiDoubleQuote:
                let slice = unsafe UnsafeRawBufferPointer(rebasing: source[start..<index])
                advance()
                return unsafe (slice, sawBackslash)

            case asciiBackslash:
                advance()
                guard hasMoreContent else {
                    return nil
                }
                sawBackslash = true

            case 0..<asciiSpace:
                return nil

            default:
                break
            }
            advance()
        }
        return nil
    }

    private mutating func parseOptionalQuotedString() -> String? {
        guard let (slice, sawBackslash) = unsafe scanQuotedStringSlice() else {
            return nil
        }
        if !sawBackslash {
            guard let base = slice.baseAddress else {
                return String()
            }
            return unsafe utf8ToString(bytes: base, count: slice.count)
        }
        guard unsafe isValidUTF8(bytes: slice) else {
            return nil
        }
        guard #available(macOS 11.0, iOS 14.0, watchOS 7.0, tvOS 14.0, *) else {
            let buf = UnsafeMutableBufferPointer<UInt8>.allocate(capacity: slice.count)
            defer { unsafe buf.deallocate() }
            guard let base = buf.baseAddress,
                let written = unsafe decodeEscapedUTF8(rawBytes: slice, into: base)
            else {
                return nil
            }
            return unsafe String(
                decoding: UnsafeBufferPointer(start: base, count: written),
                as: Unicode.UTF8.self
            )
        }
        var ok = false
        let str = String(unsafeUninitializedCapacity: slice.count) { buf in
            guard let base = buf.baseAddress,
                let written = unsafe decodeEscapedUTF8(rawBytes: slice, into: base)
            else {
                return 0
            }
            ok = true
            return written
        }
        return ok ? str : nil
    }

    internal mutating func nextUInt() throws -> UInt64 {
        skipWhitespace()
        guard hasMoreContent else {
            throw JSONDecodingError.truncated
        }
        let c = currentByte
        if c == asciiDoubleQuote {
            let start = index
            advance()
            if let u = try unsafe parseBareUInt64(
                source: source,
                index: &index,
                end: source.endIndex
            ) {
                guard hasMoreContent else {
                    throw JSONDecodingError.truncated
                }
                if currentByte != asciiDoubleQuote {
                    throw JSONDecodingError.malformedNumber
                }
                advance()
                return u
            } else {
                index = start
                let s = try nextQuotedString()
                let raw = s.data(using: String.Encoding.utf8)!
                let n = try unsafe raw.withUnsafeBytes {
                    (body: UnsafeRawBufferPointer) -> UInt64? in
                    if body.count > 0 {
                        var index = body.startIndex
                        let end = body.endIndex
                        if let u = try unsafe parseBareUInt64(
                            source: body,
                            index: &index,
                            end: end
                        ) {
                            if index == end {
                                return u
                            }
                        }
                    }
                    return nil
                }
                if let n {
                    return n
                }
            }
        } else if let u = try unsafe parseBareUInt64(
            source: source,
            index: &index,
            end: source.endIndex
        ) {
            return u
        }
        throw JSONDecodingError.malformedNumber
    }

    internal mutating func nextSInt() throws -> Int64 {
        skipWhitespace()
        guard hasMoreContent else {
            throw JSONDecodingError.truncated
        }
        let c = currentByte
        if c == asciiDoubleQuote {
            let start = index
            advance()
            if let s = try unsafe parseBareSInt64(
                source: source,
                index: &index,
                end: source.endIndex
            ) {
                guard hasMoreContent else {
                    throw JSONDecodingError.truncated
                }
                if currentByte != asciiDoubleQuote {
                    throw JSONDecodingError.malformedNumber
                }
                advance()
                return s
            } else {
                index = start
                let s = try nextQuotedString()
                let raw = s.data(using: String.Encoding.utf8)!
                let n = try unsafe raw.withUnsafeBytes {
                    (body: UnsafeRawBufferPointer) -> Int64? in
                    if body.count > 0 {
                        var index = body.startIndex
                        let end = body.endIndex
                        if let s = try unsafe parseBareSInt64(
                            source: body,
                            index: &index,
                            end: end
                        ) {
                            if index == end {
                                return s
                            }
                        }
                    }
                    return nil
                }
                if let n {
                    return n
                }
            }
        } else if let s = try unsafe parseBareSInt64(
            source: source,
            index: &index,
            end: source.endIndex
        ) {
            return s
        }
        throw JSONDecodingError.malformedNumber
    }

    internal mutating func nextFloat() throws -> Float {
        skipWhitespace()
        guard hasMoreContent else {
            throw JSONDecodingError.truncated
        }
        let c = currentByte
        if c == asciiDoubleQuote {
            let start = index
            advance()
            if let d = try unsafe parseBareDouble(
                source: source,
                index: &index,
                end: source.endIndex
            ) {
                guard hasMoreContent else {
                    throw JSONDecodingError.truncated
                }
                if currentByte != asciiDoubleQuote {
                    throw JSONDecodingError.malformedNumber
                }
                advance()
                let f = Float(d)
                if f.isFinite {
                    return f
                }
                throw JSONDecodingError.malformedNumber
            } else {
                index = start
                let s = try nextQuotedString()
                switch s {
                case "NaN": return Float.nan
                case "Inf": return Float.infinity
                case "-Inf": return -Float.infinity
                case "Infinity": return Float.infinity
                case "-Infinity": return -Float.infinity

                default:
                    let raw = s.data(using: String.Encoding.utf8)!
                    let n = try unsafe raw.withUnsafeBytes {
                        (body: UnsafeRawBufferPointer) -> Float? in
                        if body.count > 0 {
                            var index = body.startIndex
                            let end = body.endIndex
                            if let d = try unsafe parseBareDouble(
                                source: body,
                                index: &index,
                                end: end
                            ) {
                                let f = Float(d)
                                if index == end && f.isFinite {
                                    return f
                                }
                            }
                        }
                        return nil
                    }
                    if let n {
                        return n
                    }
                }
            }
        } else {
            if let d = try unsafe parseBareDouble(
                source: source,
                index: &index,
                end: source.endIndex
            ) {
                let f = Float(d)
                if f.isFinite {
                    return f
                }
            }
        }
        throw JSONDecodingError.malformedNumber
    }

    internal mutating func nextDouble() throws -> Double {
        skipWhitespace()
        guard hasMoreContent else {
            throw JSONDecodingError.truncated
        }
        let c = currentByte
        if c == asciiDoubleQuote {
            let start = index
            advance()
            if let d = try unsafe parseBareDouble(
                source: source,
                index: &index,
                end: source.endIndex
            ) {
                guard hasMoreContent else {
                    throw JSONDecodingError.truncated
                }
                if currentByte != asciiDoubleQuote {
                    throw JSONDecodingError.malformedNumber
                }
                advance()
                return d
            } else {
                index = start
                let s = try nextQuotedString()
                switch s {
                case "NaN": return Double.nan
                case "Inf": return Double.infinity
                case "-Inf": return -Double.infinity
                case "Infinity": return Double.infinity
                case "-Infinity": return -Double.infinity

                default:
                    let raw = s.data(using: String.Encoding.utf8)!
                    let n = try unsafe raw.withUnsafeBytes {
                        (body: UnsafeRawBufferPointer) -> Double? in
                        if body.count > 0 {
                            var index = body.startIndex
                            let end = body.endIndex
                            if let d = try unsafe parseBareDouble(
                                source: body,
                                index: &index,
                                end: end
                            ) {
                                if index == end {
                                    return d
                                }
                            }
                        }
                        return nil
                    }
                    if let n {
                        return n
                    }
                }
            }
        } else {
            if let d = try unsafe parseBareDouble(
                source: source,
                index: &index,
                end: source.endIndex
            ) {
                return d
            }
        }
        throw JSONDecodingError.malformedNumber
    }

    internal mutating func nextQuotedString() throws -> String {
        skipWhitespace()
        guard hasMoreContent else {
            throw JSONDecodingError.truncated
        }
        let c = currentByte
        if c != asciiDoubleQuote {
            throw JSONDecodingError.malformedString
        }
        guard let s = parseOptionalQuotedString() else {
            throw JSONDecodingError.malformedString
        }
        return s
    }

    internal mutating func nextOptionalQuotedString() throws -> String? {
        skipWhitespace()
        guard hasMoreContent else {
            return nil
        }
        let c = currentByte
        if c != asciiDoubleQuote {
            return nil
        }
        return try nextQuotedString()
    }

    internal mutating func nextBytesValue() throws -> Data {
        skipWhitespace()
        guard hasMoreContent else {
            throw JSONDecodingError.truncated
        }
        return try unsafe parseBytes(source: source, index: &index, end: source.endIndex)
    }

    private mutating func skipOptionalKeyword(bytes: [UInt8]) -> Bool {
        let start = index
        for b in bytes {
            guard hasMoreContent else {
                index = start
                return false
            }
            let c = currentByte
            if c != b {
                index = start
                return false
            }
            advance()
        }
        if hasMoreContent {
            let c = currentByte
            if (c >= asciiUpperA && c <= asciiUpperZ) || (c >= asciiLowerA && c <= asciiLowerZ) {
                index = start
                return false
            }
        }
        return true
    }

    internal mutating func skipOptionalNull() -> Bool {
        skipWhitespace()
        if hasMoreContent && currentByte == asciiLowerN {
            return skipOptionalKeyword(bytes: [
                asciiLowerN, asciiLowerU, asciiLowerL, asciiLowerL,
            ])
        }
        return false
    }

    internal mutating func nextBool() throws -> Bool {
        skipWhitespace()
        guard hasMoreContent else {
            throw JSONDecodingError.truncated
        }
        let c = currentByte
        switch c {
        case asciiLowerF:
            if skipOptionalKeyword(bytes: [
                asciiLowerF, asciiLowerA, asciiLowerL, asciiLowerS, asciiLowerE,
            ]) {
                return false
            }

        case asciiLowerT:
            if skipOptionalKeyword(bytes: [
                asciiLowerT, asciiLowerR, asciiLowerU, asciiLowerE,
            ]) {
                return true
            }

        default:
            break
        }
        throw JSONDecodingError.malformedBool
    }

    internal mutating func nextQuotedBool() throws -> Bool {
        skipWhitespace()
        guard hasMoreContent else {
            throw JSONDecodingError.truncated
        }
        if currentByte != asciiDoubleQuote {
            throw JSONDecodingError.unquotedMapKey
        }
        if let s = parseOptionalQuotedString() {
            switch s {
            case "false": return false
            case "true": return true
            default: break
            }
        }
        throw JSONDecodingError.malformedBool
    }

    private mutating func nextOptionalKey() throws -> UnsafeRawBufferPointer? {
        skipWhitespace()
        let stringStart = index
        guard hasMoreContent else {
            throw JSONDecodingError.truncated
        }
        if currentByte != asciiDoubleQuote {
            return nil
        }
        advance()
        let nameStart = index
        while hasMoreContent && currentByte != asciiDoubleQuote {
            if currentByte == asciiBackslash || currentByte < asciiSpace {
                index = stringStart
                return nil
            }
            advance()
        }
        guard hasMoreContent else {
            throw JSONDecodingError.truncated
        }
        let buff = unsafe UnsafeRawBufferPointer(
            start: source.baseAddress! + nameStart,
            count: index - nameStart
        )
        advance()
        return unsafe buff
    }

    internal mutating func nextFieldNumber(
        names: _NameMap,
        messageType: any Message.Type
    ) throws -> Int? {
        while true {
            var fieldName: String
            if let key = try unsafe nextOptionalKey() {
                try skipRequiredCharacter(asciiColon)
                if let fieldNumber = unsafe names.number(forJSONName: key) {
                    return fieldNumber
                }
                guard let s = unsafe utf8ToString(bytes: key, start: 0, end: key.count) else {
                    throw JSONDecodingError.invalidUTF8
                }
                fieldName = s
            } else {
                fieldName = try nextQuotedString()
                try skipRequiredCharacter(asciiColon)
                if let fieldNumber = names.number(forJSONName: fieldName) {
                    return fieldNumber
                }
            }
            if let first = fieldName.utf8.first, first == UInt8(ascii: "["),
                let last = fieldName.utf8.last, last == UInt8(ascii: "]")
            {
                fieldName.removeFirst()
                fieldName.removeLast()
                if let fieldNumber = extensions.fieldNumberForProto(messageType: messageType, protoFieldName: fieldName) {
                    return fieldNumber
                }
            }
            if !options.ignoreUnknownFields {
                throw JSONDecodingError.unknownField(fieldName)
            }
            try skipValue()
            if skipOptionalObjectEnd() {
                return nil
            }
            try skipRequiredComma()
        }
    }

    internal mutating func nextEnumValue<E: Enum>() throws -> E? {
        func throwOrIgnore() throws -> E? {
            guard options.ignoreUnknownFields else {
                throw JSONDecodingError.unrecognizedEnumValue
            }
            return nil
        }
        skipWhitespace()
        guard hasMoreContent else {
            throw JSONDecodingError.truncated
        }
        if currentByte == asciiDoubleQuote {
            if let name = try unsafe nextOptionalKey() {
                guard let e = unsafe E(forJSONName: name) else {
                    guard unsafe isValidUTF8(bytes: name) else {
                        throw JSONDecodingError.malformedString
                    }
                    return try throwOrIgnore()
                }
                return e
            }
            let name = try nextQuotedString()
            guard let e = E(forJSONName: name) else {
                return try throwOrIgnore()
            }
            return e
        } else {
            let n = try nextSInt()
            guard n >= Int64(Int32.min) && n <= Int64(Int32.max) else {
                throw JSONDecodingError.numberRange
            }
            guard let e = E(rawValue: Int(n)) else {
                return try throwOrIgnore()
            }
            return e
        }
    }

    private mutating func skipRequiredCharacter(_ required: UInt8) throws {
        skipWhitespace()
        guard hasMoreContent else {
            throw JSONDecodingError.truncated
        }
        let next = currentByte
        if next == required {
            advance()
            return
        }
        throw JSONDecodingError.failure
    }

    internal mutating func skipRequiredObjectStart() throws {
        try skipRequiredCharacter(asciiOpenCurlyBracket)
        try incrementRecursionDepth()
    }

    internal mutating func skipRequiredComma() throws {
        try skipRequiredCharacter(asciiComma)
    }

    internal mutating func skipRequiredColon() throws {
        try skipRequiredCharacter(asciiColon)
    }

    internal mutating func skipRequiredArrayStart() throws {
        try skipRequiredCharacter(asciiOpenSquareBracket)
    }

    private mutating func skipOptionalCharacter(_ c: UInt8) -> Bool {
        skipWhitespace()
        if hasMoreContent && currentByte == c {
            advance()
            return true
        }
        return false
    }

    internal mutating func skipOptionalArrayStart() -> Bool {
        skipOptionalCharacter(asciiOpenSquareBracket)
    }

    internal mutating func skipOptionalArrayEnd() -> Bool {
        skipOptionalCharacter(asciiCloseSquareBracket)
    }

    internal mutating func skipOptionalObjectEnd() -> Bool {
        let result = skipOptionalCharacter(asciiCloseCurlyBracket)
        if result {
            decrementRecursionDepth()
        }
        return result
    }

    internal mutating func skip() throws -> String {
        skipWhitespace()
        let start = index
        try skipValue()
        guard let s = unsafe utf8ToString(bytes: source, start: start, end: index) else {
            throw JSONDecodingError.invalidUTF8
        }
        return s
    }

    private mutating func skipValue() throws {
        skipWhitespace()
        var totalArrayDepth = 0
        while true {
            var arrayDepth = 0
            while skipOptionalArrayStart() {
                arrayDepth += 1
            }
            guard hasMoreContent else {
                throw JSONDecodingError.truncated
            }
            switch currentByte {
            case asciiDoubleQuote:
                try skipString()

            case asciiOpenCurlyBracket:
                try skipObject()

            case asciiCloseSquareBracket:
                if arrayDepth == 0 {
                    throw JSONDecodingError.failure
                }
                while arrayDepth > 0 && skipOptionalArrayEnd() {
                    arrayDepth -= 1
                }

            case asciiLowerN:
                if !skipOptionalKeyword(bytes: [
                    asciiLowerN, asciiLowerU, asciiLowerL, asciiLowerL,
                ]) {
                    throw JSONDecodingError.truncated
                }

            case asciiLowerF:
                if !skipOptionalKeyword(bytes: [
                    asciiLowerF, asciiLowerA, asciiLowerL, asciiLowerS, asciiLowerE,
                ]) {
                    throw JSONDecodingError.truncated
                }

            case asciiLowerT:
                if !skipOptionalKeyword(bytes: [
                    asciiLowerT, asciiLowerR, asciiLowerU, asciiLowerE,
                ]) {
                    throw JSONDecodingError.truncated
                }

            default:
                _ = try nextDouble()
            }
            totalArrayDepth += arrayDepth
            while totalArrayDepth > 0 && skipOptionalArrayEnd() {
                totalArrayDepth -= 1
            }
            guard totalArrayDepth > 0 else {
                return
            }
            try skipRequiredComma()
        }
    }

    private mutating func skipObject() throws {
        try skipRequiredObjectStart()
        if skipOptionalObjectEnd() {
            return
        }
        while true {
            skipWhitespace()
            try skipString()
            try skipRequiredColon()
            try skipValue()
            if skipOptionalObjectEnd() {
                return
            }
            try skipRequiredComma()
        }
    }

    private mutating func skipString() throws {
        guard hasMoreContent else {
            throw JSONDecodingError.truncated
        }
        guard currentByte == asciiDoubleQuote,
            let (slice, sawBackslash) = unsafe scanQuotedStringSlice(),
            unsafe isValidUTF8(bytes: slice)
        else {
            throw JSONDecodingError.malformedString
        }
        if unsafe sawBackslash && decodeEscapedUTF8(rawBytes: slice, into: nil) == nil {
            throw JSONDecodingError.malformedString
        }
    }
}
