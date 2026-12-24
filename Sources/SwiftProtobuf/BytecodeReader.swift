// Sources/SwiftProtobuf/BytecodeReader.swift - Internal bytecode reader
//
// Copyright (c) 2014 - 2025 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

@safe
package struct BytecodeReader<Instruction: RawRepresentable> where Instruction.RawValue == UInt64 {
    private var remainingProgram: UnsafeBufferPointer<UInt8>.SubSequence

    package init(remainingProgram: UnsafeBufferPointer<UInt8>.SubSequence) {
        unsafe self.remainingProgram = unsafe remainingProgram

        Self.checkProgramFormat(nextUInt64())
    }
}

package let latestBytecodeProgramFormat: UInt64 = 0

extension BytecodeReader {

    package var hasData: Bool {
        unsafe !remainingProgram.isEmpty
    }

    static func checkProgramFormat(_ programFormat: UInt64) {
        if programFormat > latestBytecodeProgramFormat {
            fatalError("Unexpected bytecode program format \(programFormat)")
        }
    }

    package mutating func nextInstruction() -> Instruction {
        precondition(hasData, "Unexpected end of bytecode stream")

        let opcode = nextUInt64()
        precondition(opcode != 0, "Opcode 0 is reserved; do not use it in your own instructions")
        guard let instruction = Instruction(rawValue: opcode) else {
            fatalError("Unexpected opcode \(opcode) for instruction set \(Instruction.self)")
        }
        return instruction
    }

    package mutating func nextInt32() -> Int32 {
        let uint64Value = nextUInt64()
        assert(uint64Value < UInt64(0x1_0000_0000), "nextInt32() read a value larger than 32 bits")
        return Int32(bitPattern: UInt32(truncatingIfNeeded: uint64Value))
    }

    private mutating func nextByte() -> UInt8 {
        guard let byte = unsafe remainingProgram.popFirst() else {
            preconditionFailure("Unexpected end of bytecode stream")
        }
        return byte
    }

    package mutating func nextUInt64() -> UInt64 {
        let byte = UInt64(nextByte())
        precondition(byte & 0x80 == 0, "Invalid integer leading byte \(byte)")

        if byte & 0x40 == 0 {
            return byte
        }
        var value: UInt64 = byte & 0x3f
        var shift: UInt64 = 6
        while true {
            let byte = nextByte()
            value |= UInt64(byte & 0x3f) &<< shift
            precondition(byte & 0x80 == 0, "Invalid integer leading byte \(byte)")
            if byte & 0x40 == 0 {
                return value
            }
            shift &+= 6
            guard shift < 64 else {
                fatalError("Bytecode value too large to fit into UInt64")
            }
        }
    }

    package mutating func nextNullTerminatedString() -> UnsafeBufferPointer<UInt8> {
        precondition(hasData, "Unexpected end of bytecode stream")

        guard let nullIndex = unsafe remainingProgram.firstIndex(of: 0) else {
            preconditionFailure("Unexpected end of bytecode stream while looking for end of string")
        }
        let endIndex = unsafe remainingProgram.index(after: nullIndex)
        defer { unsafe remainingProgram = unsafe remainingProgram[endIndex...] }
        return unsafe .init(rebasing: remainingProgram[..<nullIndex])
    }

    package mutating func nextNullTerminatedStringArray() -> [UnsafeBufferPointer<UInt8>] {
        precondition(hasData, "Unexpected end of bytecode stream")

        let count = Int(nextUInt64())
        return unsafe [UnsafeBufferPointer<UInt8>](unsafeUninitializedCapacity: count) { buffer, initializedCount in
            for index in 0..<count {
                unsafe buffer.initializeElement(at: index, to: nextNullTerminatedString())
            }
            initializedCount = count
        }
    }
}
