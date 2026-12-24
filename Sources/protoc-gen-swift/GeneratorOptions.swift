// Sources/protoc-gen-swift/GeneratorOptions.swift - Wrapper for generator options
//
// Copyright (c) 2014 - 2017 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

internal import Foundation
package import SwiftProtobufPluginLibrary

package class GeneratorOptions {
    enum OutputNaming {
        case fullPath
        case pathToUnderscores
        case dropPath

        init?(flag: String) {
            switch flag.lowercased() {
            case "fullpath", "full_path":
                self = .fullPath

            case "pathtounderscores", "path_to_underscores":
                self = .pathToUnderscores

            case "droppath", "drop_path":
                self = .dropPath

            default:
                return nil
            }
        }
    }

    package enum EnumGeneration: String {
        case none
        case nonexhaustive
        case nonexhaustiveWarn

        init?(flag: String) {
            switch flag.lowercased() {
            case "none":
                self = .none

            case "nonexhaustive":
                self = .nonexhaustive

            case "nonexhaustivewarn":
                self = .nonexhaustiveWarn

            default:
                return nil
            }
        }
    }

    package enum Visibility: String {
        case `internal`
        case `public`
        case `package`

        init?(flag: String) {
            self.init(rawValue: flag.lowercased())
        }
    }

    package enum ImportDirective: Equatable {
        case accessLevel(Visibility)
        case plain
        case implementationOnly

        var isAccessLevel: Bool {
            switch self {
            case .accessLevel: return true
            default: return false
            }
        }

        var snippet: String {
            switch self {
            case .accessLevel(let visibility):
                return "\(visibility.rawValue) import"

            case .plain:
                return "import"

            case .implementationOnly:
                return "@_implementationOnly import"
            }
        }
    }

    package struct ExperimentalHiddenNames: OptionSet {
        package let rawValue: Int
        package init(rawValue: Int) {
            self.rawValue = rawValue
        }

        package static let fields = ExperimentalHiddenNames(rawValue: 1 << 0)
        package static let enumValues = ExperimentalHiddenNames(rawValue: 1 << 1)
        package static let types = ExperimentalHiddenNames(rawValue: 1 << 2)

        package static let all: ExperimentalHiddenNames = [.fields, .enumValues, .types]

        init?(flag: String) {
            var options: ExperimentalHiddenNames = []
            for part in flag.split(separator: ",") {
                switch part.trimmingCharacters(in: .whitespaces) {
                case "Fields":
                    options.insert(.fields)

                case "EnumValues":
                    options.insert(.enumValues)

                case "Types":
                    options.insert(.types)

                case "All":
                    options.insert(.all)

                default:
                    return nil
                }
            }
            self = options
        }
    }

    let outputNaming: OutputNaming
    let enumGeneration: EnumGeneration
    let protoToModuleMappings: ProtoFileToModuleMappings
    let visibility: Visibility
    let importDirective: ImportDirective
    let experimentalStripNonfunctionalCodegen: Bool
    package let experimentalHiddenNames: ExperimentalHiddenNames

    let maxCasesInSwitch = 500

    let visibilitySourceSnippet: String

    var enumAnnotation: String {
        switch enumGeneration {
        case .none: return ""
        case .nonexhaustive: return "@nonexhaustive "
        case .nonexhaustiveWarn: return "@nonexhaustive(warn) "
        }
    }

    package init(parameter: any CodeGeneratorParameter) throws {
        var outputNaming: OutputNaming = .fullPath
        var enumGeneration: EnumGeneration = .none
        var moduleMapPath: String?
        var visibility: Visibility = .internal
        var swiftProtobufModuleName: String? = nil
        var implementationOnlyImports: Bool = false
        var useAccessLevelOnImports = false
        var experimentalStripNonfunctionalCodegen: Bool = false
        var experimentalHiddenNames: ExperimentalHiddenNames = []

        for pair in parameter.parsedPairs {
            switch pair.key {
            case "FileNaming":
                guard let naming = OutputNaming(flag: pair.value) else {
                    throw GenerationError.invalidParameterValue(
                        name: pair.key,
                        value: pair.value
                    )
                }
                outputNaming = naming

            case "EnumGeneration":
                guard let generation = EnumGeneration(flag: pair.value) else {
                    throw GenerationError.invalidParameterValue(
                        name: pair.key,
                        value: pair.value
                    )
                }
                enumGeneration = generation

            case "ProtoPathModuleMappings":
                if !pair.value.isEmpty {
                    moduleMapPath = pair.value
                }

            case "Visibility":
                guard let value = Visibility(flag: pair.value) else {
                    throw GenerationError.invalidParameterValue(
                        name: pair.key,
                        value: pair.value
                    )
                }
                visibility = value

            case "SwiftProtobufModuleName":
                guard isValidSwiftIdentifier(pair.value) else {
                    throw GenerationError.invalidParameterValue(
                        name: pair.key,
                        value: pair.value
                    )
                }
                swiftProtobufModuleName = pair.value

            case "ImplementationOnlyImports":
                guard let value = Bool(pair.value) else {
                    throw GenerationError.invalidParameterValue(
                        name: pair.key,
                        value: pair.value
                    )
                }
                implementationOnlyImports = value

            case "UseAccessLevelOnImports":
                guard let value = Bool(pair.value) else {
                    throw GenerationError.invalidParameterValue(
                        name: pair.key,
                        value: pair.value
                    )
                }
                useAccessLevelOnImports = value

            case "experimental_strip_nonfunctional_codegen":
                if pair.value.isEmpty {
                    experimentalStripNonfunctionalCodegen = true
                } else if let value = Bool(pair.value) {
                    experimentalStripNonfunctionalCodegen = value
                } else {
                    throw GenerationError.invalidParameterValue(
                        name: pair.key,
                        value: pair.value
                    )
                }

            case "ExperimentalHiddenNames":
                guard let value = ExperimentalHiddenNames(flag: pair.value) else {
                    throw GenerationError.invalidParameterValue(
                        name: pair.key,
                        value: pair.value
                    )
                }
                experimentalHiddenNames = value

            default:
                throw GenerationError.unknownParameter(name: pair.key)
            }
        }

        if let moduleMapPath {
            do {
                self.protoToModuleMappings = try ProtoFileToModuleMappings(
                    path: moduleMapPath,
                    swiftProtobufModuleName: swiftProtobufModuleName
                )
            } catch let e {
                throw GenerationError.wrappedError(
                    message: "Parameter 'ProtoPathModuleMappings=\(moduleMapPath)'",
                    error: e
                )
            }
        } else {
            self.protoToModuleMappings = ProtoFileToModuleMappings(swiftProtobufModuleName: swiftProtobufModuleName)
        }

        self.outputNaming = outputNaming
        self.enumGeneration = enumGeneration
        self.visibility = visibility

        switch visibility {
        case .internal:
            visibilitySourceSnippet = ""

        case .public:
            visibilitySourceSnippet = "public "

        case .package:
            visibilitySourceSnippet = "package "
        }

        self.experimentalStripNonfunctionalCodegen = experimentalStripNonfunctionalCodegen
        self.experimentalHiddenNames = experimentalHiddenNames

        switch (implementationOnlyImports, useAccessLevelOnImports) {
        case (false, false): self.importDirective = .plain
        case (false, true): self.importDirective = .accessLevel(visibility)
        case (true, false): self.importDirective = .implementationOnly

        case (true, true):
            throw GenerationError.message(
                message: """
                    When using access levels on imports the @_implementationOnly option is unnecessary.
                    Disable @_implementationOnly imports.
                    """
            )
        }

        if implementationOnlyImports && self.visibility != .internal {
            throw GenerationError.message(
                message: """
                    Cannot use @_implementationOnly imports when the proto visibility is public or package.
                    Either change the visibility to internal, or disable @_implementationOnly imports.
                    """
            )
        }

    }
}
