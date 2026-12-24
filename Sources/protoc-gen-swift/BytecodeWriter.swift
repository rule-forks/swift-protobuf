// Sources/SwiftProtobufPluginLibrary/BytecodeCompiler.swift - Internal bytecode compiler
//
// Copyright (c) 2014 - 2025 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

import Foundation
import SwiftProtobuf

package struct BytecodeWriter<Instruction: RawRepresentable> where Instruction.RawValue == UInt64 {

    private var code: String = "" {
        didSet {
            hasData = true
        }
    }

    package var hasData: Bool = false

    package init() {
        writeUInt64(latestBytecodeProgramFormat)

        self.hasData = false
    }
}

extension BytecodeWriter {
    package var stringLiteral: String { #""\#(code)""# }

    package mutating func writeOpcode(of instruction: Instruction) {
        writeUInt64(instruction.rawValue)
    }

    package mutating func writeInt32(_ value: Int32) {
        writeUInt64(UInt64(UInt32(bitPattern: value)))
    }

    package mutating func writeUInt64(_ value: UInt64) {
        func append(_ value: UInt64) {
            if value == 0 {
                code.append("\\0")
            } else if isprint(Int32(truncatingIfNeeded: value)) != 0 {
                self.append(escapingIfNecessary: UnicodeScalar(UInt32(truncatingIfNeeded: value))!)
            } else {
                code.append("\\u{\(String(value, radix: 16))}")
            }
        }
        var v = value
        while v > 0x3f {
            append(v & 0x3f | 0x40)
            v &>>= 6
        }
        append(v)
    }

    package mutating func writeNullTerminatedString(_ string: String) {
        for scalar in string.unicodeScalars {
            append(escapingIfNecessary: scalar)
        }
        writeUInt64(0)
    }

    package mutating func writeNullTerminatedStringArray(_ strings: some Swift.Collection<String>) {
        writeUInt64(UInt64(strings.count))
        for string in strings {
            writeNullTerminatedString(string)
        }
    }

    private mutating func append(escapingIfNecessary scalar: Unicode.Scalar) {
        switch scalar {
        case "\\", "\"":
            code.unicodeScalars.append("\\")
            code.unicodeScalars.append(scalar)

        case "\0"..<" ", "\u{7f}":
            code.append("\\u{\(String(scalar.value, radix: 16))}")

        default:
            code.unicodeScalars.append(scalar)
        }
    }
}
