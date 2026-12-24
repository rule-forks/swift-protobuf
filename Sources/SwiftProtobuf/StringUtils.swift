// Sources/SwiftProtobuf/StringUtils.swift - String utility functions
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
/// Utility functions for converting UTF8 bytes into Strings.
/// These functions must:
///  * Accept any valid UTF8, including a zero byte (which is
///    a valid UTF8 encoding of U+0000)
///  * Return nil for any invalid UTF8
///  * Be fast (since they're extensively used by all decoders
///    and even some of the encoders)
///
// -----------------------------------------------------------------------------

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

internal func utf8ToString(
    bytes: UnsafeRawBufferPointer,
    start: UnsafeRawBufferPointer.Index,
    end: UnsafeRawBufferPointer.Index
) -> String? {
    guard let base = bytes.baseAddress else { return "" }
    return unsafe utf8ToString(bytes: base + start, count: end - start)
}

internal func isValidUTF8(bytes: UnsafeRawBufferPointer) -> Bool {
    var parser = Unicode.UTF8.ForwardParser()
    var iterator = unsafe bytes.makeIterator()
    while true {
        switch unsafe parser.parseScalar(from: &iterator) {
        case .valid:
            break

        case .error:
            return false

        case .emptyInput:
            return true
        }
    }
}

internal func utf8ToString(bytes: UnsafeRawPointer, count: Int) -> String? {
    if count == 0 {
        return String()
    }
    let codeUnits = unsafe UnsafeRawBufferPointer(start: bytes, count: count)

    guard unsafe isValidUTF8(bytes: codeUnits) else {
        return nil
    }

    return unsafe String(decoding: codeUnits, as: Unicode.UTF8.self)
}

extension Unicode.Scalar {
    var uppercasedAssumingASCII: Unicode.Scalar {
        guard "a" <= self && self <= "z" else {
            return self
        }
        return Self(value & 0x5f)!
    }
}
