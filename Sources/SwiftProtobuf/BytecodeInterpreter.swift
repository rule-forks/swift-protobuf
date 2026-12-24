// Sources/SwiftProtobuf/BytecodeInterpreter.swift - Internal bytecode interpreter
//
// Copyright (c) 2014 - 2025 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

package struct BytecodeInterpreter<Instruction: RawRepresentable>
where Instruction.RawValue == UInt64 {
    private let program: StaticString

    package init(program: StaticString) {
        self.program = program
    }
}

extension BytecodeInterpreter {

    package func execute(handleInstruction: (Instruction, inout BytecodeReader<Instruction>) -> Void) {
        guard program.hasPointerRepresentation else {
            BytecodeReader<Instruction>.checkProgramFormat(UInt64(program.unicodeScalar.value))
            return
        }
        program.withUTF8Buffer { programBuffer in
            var reader = unsafe BytecodeReader<Instruction>(remainingProgram: programBuffer[...])
            while reader.hasData {
                let instruction = reader.nextInstruction()
                handleInstruction(instruction, &reader)
            }
        }
    }
}
