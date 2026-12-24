// Sources/SwiftProtobuf/DoubleParser.swift - Generally useful mathematical functions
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
/// Numeric parsing helper for float and double strings
///
// -----------------------------------------------------------------------------

#if canImport(Glibc)
    import Glibc
#elseif canImport(Musl)
    import Musl
#elseif canImport(Android)
    import Android
#elseif canImport(WASILibc)
    import WASILibc
#elseif canImport(Darwin)
    import Darwin
#elseif os(Windows)
    import CRT
#endif

@safe
internal class DoubleParser {
    private var work =
        UnsafeMutableBufferPointer<Int8>.allocate(capacity: 128)

    deinit {
        unsafe work.deallocate()
    }
}

extension DoubleParser {

    func utf8ToDouble(
        bytes: UnsafeRawBufferPointer,
        start: UnsafeRawBufferPointer.Index,
        end: UnsafeRawBufferPointer.Index
    ) -> Double? {
        unsafe utf8ToDouble(bytes: UnsafeRawBufferPointer(rebasing: bytes[start..<end]))
    }

    func utf8ToDouble(bytes: UnsafeRawBufferPointer, finiteOnly: Bool = true) -> Double? {
        guard bytes.count >= 1, unsafe bytes.count < work.count, let start = unsafe work.baseAddress else {
            return nil
        }

        unsafe UnsafeMutableRawBufferPointer(work).copyMemory(from: bytes)
        unsafe work[bytes.count] = 0

        var e: UnsafeMutablePointer<Int8>? = unsafe start
        var d = unsafe strtod(start, &e)

        if unsafe e != start + bytes.count {
            guard let v = unsafe Double(String(decoding: bytes, as: UTF8.self)) else {
                return nil
            }
            d = v
        }

        if finiteOnly && !d.isFinite {
            return nil
        }
        return d
    }
}
