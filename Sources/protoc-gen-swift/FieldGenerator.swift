// Sources/protoc-gen-swift/FieldGenerator.swift - Base class for Field Generators
//
// Copyright (c) 2014 - 2017 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------
///
/// Code generation for the private storage class used inside copy-on-write
/// messages.
///
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

import Foundation
import SwiftProtobuf
import SwiftProtobufPluginLibrary

protocol FieldGenerator {
    var number: Int { get }

    func writeProtoNameInstruction(to writer: inout ProtoNameInstructionWriter)

    func generateInterface(printer: inout CodePrinter)

    func generateStorage(printer: inout CodePrinter)

    func generateStorageClassClone(printer: inout CodePrinter)

    func generateDecodeFieldCase(printer: inout CodePrinter)

    var generateTraverseUsesLocals: Bool { get }

    func generateTraverse(printer: inout CodePrinter)

    func generateFieldComparison(printer: inout CodePrinter)

    func generateRequiredFieldCheck(printer: inout CodePrinter)

    func generateIsInitializedCheck(printer: inout CodePrinter)
}

class FieldGeneratorBase {
    let number: Int
    let fieldDescriptor: FieldDescriptor

    func writeProtoNameInstruction(to writer: inout ProtoNameInstructionWriter) {
        let protoName: String
        if fieldDescriptor.isGroupLike {
            protoName = fieldDescriptor.messageType!.name
        } else {
            protoName = fieldDescriptor.name
        }
        let jsonName = fieldDescriptor.jsonName

        if fieldDescriptor.isGroupLike {
            assert(
                jsonName == protoName.lowercased(),
                "The JSON name of a group should always be the lowercased message name"
            )
            writer.writeGroup(number: Int32(number), name: protoName)
        } else if jsonName == protoName {
            writer.writeSame(number: Int32(number), name: protoName)
        } else {
            let libraryGeneratedJsonName = NamingUtils.toJsonFieldName(protoName)
            if jsonName == libraryGeneratedJsonName {
                writer.writeStandard(number: Int32(number), name: protoName)
            } else {
                writer.writeUnique(number: Int32(number), protoName: protoName, jsonName: jsonName)
            }
        }
    }

    init(descriptor: FieldDescriptor) {
        number = Int(descriptor.number)
        fieldDescriptor = descriptor
    }
}
