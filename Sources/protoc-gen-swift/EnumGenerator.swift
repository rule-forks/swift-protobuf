// Sources/protoc-gen-swift/EnumGenerator.swift - Enum logic
//
// Copyright (c) 2014 - 2016 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------
///
/// This file handles the generation of a Swift enum for each .proto enum.
///
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

import Foundation
import SwiftProtobuf
import SwiftProtobufPluginLibrary

private let unrecognizedCaseName = "UNRECOGNIZED"

class EnumGenerator {

    private let enumDescriptor: EnumDescriptor
    private let generatorOptions: GeneratorOptions
    private let namer: SwiftProtobufNamer

    private let aliasInfo: EnumDescriptor.ValueAliasInfo
    private let mainEnumValueDescriptorsSorted: [EnumValueDescriptor]

    private let swiftRelativeName: String
    private let swiftFullName: String

    init(
        descriptor: EnumDescriptor,
        generatorOptions: GeneratorOptions,
        namer: SwiftProtobufNamer
    ) {
        self.enumDescriptor = descriptor
        self.generatorOptions = generatorOptions
        self.namer = namer
        aliasInfo = EnumDescriptor.ValueAliasInfo(enumDescriptor: descriptor)

        mainEnumValueDescriptorsSorted = aliasInfo.mainValues.sorted(by: {
            $0.number < $1.number
        })

        swiftRelativeName = namer.relativeName(enum: descriptor)
        swiftFullName = namer.fullName(enum: descriptor)
    }
}

extension EnumGenerator {
    private static let requiredProtocolConformancesForEnums = ["Swift.CaseIterable"].joined(separator: ", ")

    func generateMainEnum(printer p: inout CodePrinter) {
        let visibility = generatorOptions.visibilitySourceSnippet
        let comments = enumDescriptor.protoSourceCommentsWithDeprecation(generatorOptions: generatorOptions)
        let enumDecl =
            "\(visibility)nonisolated enum \(swiftRelativeName): \(enumDescriptor.isClosed ? "Int, " : "")\(namer.swiftProtobufModulePrefix)Enum, \(Self.requiredProtocolConformancesForEnums) {"

        if generatorOptions.enumGeneration != .none && !enumDescriptor.isClosed {
            let annotation = generatorOptions.enumAnnotation
            p.print(
                "",
                "\(comments)\(annotation)\(enumDecl)"
            )
        } else {
            p.print(
                "",
                "\(comments)\(enumDecl)"
            )
        }
        p.withIndentation { p in
            if !enumDescriptor.isClosed {
                p.print("\(visibility)typealias RawValue = Int")
            }

            generateCasesOrAliases(printer: &p)

            p.print(
                "",
                "\(visibility)init() {"
            )
            p.printIndented("self = \(namer.dottedRelativeName(enumValue: enumDescriptor.values.first!))")
            p.print("}")

            if !enumDescriptor.isClosed {
                p.print()
                generateInitRawValue(printer: &p)

                p.print()
                generateRawValueProperty(printer: &p)
            }

            maybeGenerateCaseIterable(printer: &p)

        }
        p.print(
            "",
            "}"
        )
    }

    func maybeGenerateCaseIterable(printer p: inout CodePrinter) {
        guard !enumDescriptor.isClosed else { return }

        let visibility = generatorOptions.visibilitySourceSnippet
        p.print(
            "",
            "// The compiler won't synthesize support with the \(unrecognizedCaseName) case.",
            "\(visibility)static let allCases: [\(swiftFullName)] = ["
        )
        p.withIndentation { p in
            for v in aliasInfo.mainValues {
                let dottedName = namer.dottedRelativeName(enumValue: v)
                p.print("\(dottedName),")
            }
        }
        p.print("]")
    }

    func generateRuntimeSupport(printer p: inout CodePrinter) {
        p.print(
            "",
            "nonisolated extension \(swiftFullName): \(namer.swiftProtobufModulePrefix)_ProtoNameProviding {"
        )
        p.withIndentation { p in
            generateProtoNameProviding(printer: &p)
        }
        p.print("}")
    }

    private func generateCasesOrAliases(printer p: inout CodePrinter) {
        let visibility = generatorOptions.visibilitySourceSnippet
        for enumValueDescriptor in namer.uniquelyNamedValues(valueAliasInfo: aliasInfo) {
            let comments = enumValueDescriptor.protoSourceCommentsWithDeprecation(generatorOptions: generatorOptions)
            if !comments.isEmpty {
                p.print()
            }
            let relativeName = namer.relativeName(enumValue: enumValueDescriptor)
            if let aliasOf = aliasInfo.original(of: enumValueDescriptor) {
                let aliasOfName = namer.relativeName(enumValue: aliasOf)
                p.print("\(comments)\(visibility)static let \(relativeName) = \(aliasOfName)")
            } else if enumDescriptor.isClosed {
                p.print("\(comments)case \(relativeName) = \(enumValueDescriptor.number)")
            } else {
                p.print("\(comments)case \(relativeName) // = \(enumValueDescriptor.number)")
            }
        }
        if !enumDescriptor.isClosed {
            p.print("case \(unrecognizedCaseName)(Int)")
        }
    }

    private func generateProtoNameProviding(printer p: inout CodePrinter) {
        let visibility = generatorOptions.visibilitySourceSnippet

        if generatorOptions.experimentalHiddenNames.contains(.enumValues) {
            p.print(
                "\(visibility)static let _protobuf_nameMap = \(namer.swiftProtobufModulePrefix)_NameMap()"
            )
            return
        }

        var writer = ProtoNameInstructionWriter()
        for v in mainEnumValueDescriptorsSorted {
            if v.options.hasPb_Enumvalue_json && v.options.Pb_Enumvalue_json.hasString,
                v.options.Pb_Enumvalue_json.string != v.name
            {
                if let aliases = aliasInfo.aliases(v) {
                    writer.writeAliased(v, aliases: aliases)
                }
                writer.writeUnique(number: v.number, protoName: v.name, jsonName: v.options.Pb_Enumvalue_json.string)
            } else if let aliases = aliasInfo.aliases(v) {
                writer.writeAliased(v, aliases: aliases)
            } else {
                writer.writeSame(number: v.number, name: v.name)
            }
        }
        p.print(
            "\(visibility)static let _protobuf_nameMap = \(namer.swiftProtobufModulePrefix)_NameMap(bytecode: \(writer.bytecode.stringLiteral))"
        )
    }

    private func generateInitRawValue(printer p: inout CodePrinter) {
        let visibility = generatorOptions.visibilitySourceSnippet

        p.print("\(visibility)init?(rawValue: Int) {")
        p.withIndentation { p in
            p.print("switch rawValue {")
            for v in mainEnumValueDescriptorsSorted {
                let dottedName = namer.dottedRelativeName(enumValue: v)
                p.print("case \(v.number): self = \(dottedName)")
            }
            if !enumDescriptor.isClosed {
                p.print("default: self = .\(unrecognizedCaseName)(rawValue)")
            } else {
                p.print("default: return nil")
            }
            p.print("}")
        }
        p.print("}")
    }

    private func generateRawValueProperty(printer p: inout CodePrinter) {
        let visibility = generatorOptions.visibilitySourceSnippet

        let maxCasesInSwitch = generatorOptions.maxCasesInSwitch
        let neededCases = mainEnumValueDescriptorsSorted.count + (enumDescriptor.isClosed ? 0 : 1)
        let useMultipleSwitches = neededCases > maxCasesInSwitch

        p.print("\(visibility)var rawValue: Int {")
        p.withIndentation { p in
            if useMultipleSwitches {
                for (i, v) in mainEnumValueDescriptorsSorted.enumerated() {
                    if (i % maxCasesInSwitch) == 0 {
                        if i > 0 {
                            p.print(
                                "default: break",
                                "}"
                            )
                        }
                        p.print("switch self {")
                    }
                    let dottedName = namer.dottedRelativeName(enumValue: v)
                    p.print("case \(dottedName): return \(v.number)")
                }
                if !enumDescriptor.isClosed {
                    p.print("case .\(unrecognizedCaseName)(let i): return i")
                }
                p.print(
                    """
                    default: break
                    }

                    // Can't get here, all the cases are listed in the above switches.
                    // See https://github.com/apple/swift-protobuf/issues/904 for more details.
                    fatalError()
                    """
                )
            } else {
                p.print("switch self {")
                for v in mainEnumValueDescriptorsSorted {
                    let dottedName = namer.dottedRelativeName(enumValue: v)
                    p.print("case \(dottedName): return \(v.number)")
                }
                if !enumDescriptor.isClosed {
                    p.print("case .\(unrecognizedCaseName)(let i): return i")
                }
                p.print("}")
            }

        }
        p.print("}")
    }
}
