// Sources/protoc-gen-swift/MessageGenerator.swift - Per-message logic
//
// Copyright (c) 2014 - 2016 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------
///
/// This provides the overall support for building Swift structs to represent
/// a proto message.  In particular, this handles the copy-on-write deferred
/// for messages that require it.
///
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

import Foundation
import SwiftProtobuf
import SwiftProtobufPluginLibrary

class MessageGenerator {
    private let descriptor: Descriptor
    private let generatorOptions: GeneratorOptions
    private let namer: SwiftProtobufNamer
    private let visibility: String
    private let swiftFullName: String
    private let swiftRelativeName: String
    private let fields: [any FieldGenerator]
    private let fieldsSortedByNumber: [any FieldGenerator]
    private let oneofs: [OneofGenerator]
    private let storage: MessageStorageClassGenerator?
    private let enums: [EnumGenerator]
    private let messages: [MessageGenerator]
    private let isExtensible: Bool

    init(
        descriptor: Descriptor,
        generatorOptions: GeneratorOptions,
        namer: SwiftProtobufNamer,
        extensionSet: ExtensionSetGenerator
    ) {
        self.descriptor = descriptor
        self.generatorOptions = generatorOptions
        self.namer = namer

        visibility = generatorOptions.visibilitySourceSnippet
        isExtensible = !descriptor.messageExtensionRanges.isEmpty
        swiftRelativeName = namer.relativeName(message: descriptor)
        swiftFullName = namer.fullName(message: descriptor)

        let useHeapStorage =
            MessageStorageDecision.shouldUseHeapStorage(descriptor: descriptor)

        oneofs = descriptor.realOneofs.map {
            OneofGenerator(
                descriptor: $0,
                generatorOptions: generatorOptions,
                namer: namer,
                usesHeapStorage: useHeapStorage
            )
        }

        let factory = MessageFieldFactory(
            generatorOptions: generatorOptions,
            namer: namer,
            useHeapStorage: useHeapStorage,
            oneofGenerators: oneofs
        )
        fields = descriptor.fields.map {
            factory.make(forFieldDescriptor: $0)
        }
        fieldsSortedByNumber = fields.sorted { $0.number < $1.number }

        extensionSet.add(extensionFields: descriptor.extensions)

        enums = descriptor.enums.map {
            EnumGenerator(descriptor: $0, generatorOptions: generatorOptions, namer: namer)
        }

        messages = descriptor.messages.filter { !$0.options.mapEntry }.map {
            MessageGenerator(
                descriptor: $0,
                generatorOptions: generatorOptions,
                namer: namer,
                extensionSet: extensionSet
            )
        }

        if descriptor.wellKnownType == .any {
            precondition(useHeapStorage)
            storage = AnyMessageStorageClassGenerator(fields: fields)
        } else if useHeapStorage {
            storage = MessageStorageClassGenerator(fields: fields)
        } else {
            storage = nil
        }
    }
}

private struct MessageFieldFactory {
    private let generatorOptions: GeneratorOptions
    private let namer: SwiftProtobufNamer
    private let useHeapStorage: Bool
    private let oneofs: [OneofGenerator]

    init(
        generatorOptions: GeneratorOptions,
        namer: SwiftProtobufNamer,
        useHeapStorage: Bool,
        oneofGenerators: [OneofGenerator]
    ) {
        self.generatorOptions = generatorOptions
        self.namer = namer
        self.useHeapStorage = useHeapStorage
        oneofs = oneofGenerators
    }
}

extension MessageGenerator {

    func generateMainStruct(
        printer p: inout CodePrinter,
        parent: MessageGenerator?,
        errorString: inout String?
    ) {
        if descriptor.useMessageSetWireFormat {
            guard fields.isEmpty else {
                errorString = "\(descriptor.fullName) has the option message_set_wire_format but it also has fields."
                return
            }
        }
        for e in descriptor.extensions {
            guard e.containingType.useMessageSetWireFormat else { continue }

            guard e.type == .message else {
                errorString =
                    "\(e.containingType.fullName) has the option message_set_wire_format but \(e.fullName) is a non message extension field."
                return
            }
            guard !e.isRequired && !e.isRepeated else {
                errorString =
                    "\(e.containingType.fullName) has the option message_set_wire_format but \(e.fullName) cannot be required nor repeated extension field."
                return
            }
        }

        var conformances = [String]()
        if isExtensible {
            conformances.append("\(namer.swiftProtobufModulePrefix)ExtensibleMessage")
        }

        let needsUnchecked = storage != nil
        conformances.append(needsUnchecked ? "@unchecked Sendable" : "Sendable")

        p.print(
            "",
            "\(descriptor.protoSourceCommentsWithDeprecation(generatorOptions: generatorOptions))\(visibility)nonisolated struct \(swiftRelativeName): \(conformances.joined(separator: ", ")) {"
        )
        p.withIndentation { p in
            p.print(
                """
                // \(namer.swiftProtobufModuleName).Message conformance is added in an extension below. See the
                // `Message` and `Message+*Additions` files in the SwiftProtobuf library for
                // methods supported on all messages.
                """
            )

            for f in fields {
                f.generateInterface(printer: &p)
            }

            p.print(
                "",
                "\(visibility)var unknownFields = \(namer.swiftProtobufModulePrefix)UnknownStorage()"
            )

            for o in oneofs {
                o.generateMainEnum(printer: &p)
            }

            for e in enums {
                e.generateMainEnum(printer: &p)
            }

            for m in messages {
                m.generateMainStruct(printer: &p, parent: self, errorString: &errorString)
            }

            p.print(
                "",
                "\(visibility)init() {}"
            )

            if isExtensible {
                p.print(
                    "",
                    "\(visibility)var _protobuf_extensionFieldValues = \(namer.swiftProtobufModulePrefix)ExtensionFieldValueSet()"
                )
            }
            if let storage {
                if !isExtensible {
                    p.print()
                }
                p.print("\(storage.storageVisibility) var _storage = _StorageClass.defaultInstance")
            } else {
                var subMessagePrinter = CodePrinter(p)
                for f in fields {
                    f.generateStorage(printer: &subMessagePrinter)
                }
                if !subMessagePrinter.isEmpty {
                    if !isExtensible {
                        p.print()
                    }
                    p.append(subMessagePrinter)
                }
            }
        }
        p.print("}")
    }

    func generateRuntimeSupport(printer p: inout CodePrinter, file: FileGenerator, parent: MessageGenerator?) {
        p.print(
            "",
            "nonisolated extension \(swiftFullName): \(namer.swiftProtobufModulePrefix)Message, \(namer.swiftProtobufModulePrefix)_MessageImplementationBase, \(namer.swiftProtobufModulePrefix)_ProtoNameProviding {"
        )
        p.withIndentation { p in
            if generatorOptions.experimentalHiddenNames.contains(.types) {
                p.print("\(visibility)static let protoMessageName: String = \"\"")
            } else if let parent {
                p.print(
                    "\(visibility)static let protoMessageName: String = \(parent.swiftFullName).protoMessageName + \".\(descriptor.name)\""
                )
            } else if !descriptor.file.package.isEmpty {
                p.print(
                    "\(visibility)static let protoMessageName: String = _protobuf_package + \".\(descriptor.name)\""
                )
            } else {
                p.print("\(visibility)static let protoMessageName: String = \"\(descriptor.name)\"")
            }
            generateProtoNameProviding(printer: &p)
            if let storage {
                p.print()
                storage.generateTypeDeclaration(printer: &p)
                p.print()
                storage.generateUniqueStorage(printer: &p)
            }
            p.print()
            generateIsInitialized(printer: &p)
            generateDecodeMessage(printer: &p)
            p.print()
            generateTraverse(printer: &p)
            p.print()
            generateMessageEquality(printer: &p)
        }
        p.print("}")

        for e in enums {
            e.generateRuntimeSupport(printer: &p)
        }
        for m in messages {
            m.generateRuntimeSupport(printer: &p, file: file, parent: self)
        }
    }

    private func generateProtoNameProviding(printer p: inout CodePrinter) {
        if generatorOptions.experimentalHiddenNames.contains(.fields) {
            p.print("\(visibility)static let _protobuf_nameMap = \(namer.swiftProtobufModulePrefix)_NameMap()")
            return
        }
        var writer = ProtoNameInstructionWriter()
        for f in fieldsSortedByNumber {
            f.writeProtoNameInstruction(to: &writer)
        }
        for name in descriptor.reservedNames {
            writer.writeReservedName(name)
        }
        for range in descriptor.reservedRanges {
            writer.writeReservedNumbers(range)
        }
        if writer.shouldUseEmptyNameMapInitializer {
            p.print("\(visibility)static let _protobuf_nameMap = \(namer.swiftProtobufModulePrefix)_NameMap()")
        } else {
            p.print(
                "\(visibility)static let _protobuf_nameMap = \(namer.swiftProtobufModulePrefix)_NameMap(bytecode: \(writer.bytecode.stringLiteral))"
            )
        }
    }

    private func generateDecodeMessage(printer p: inout CodePrinter) {
        p.print(
            "\(visibility)mutating func decodeMessage<D: \(namer.swiftProtobufModulePrefix)Decoder>(decoder: inout D) throws {"
        )
        p.withIndentation { p in
            if storage != nil {
                p.print("_ = _uniqueStorage()")
            }

            if descriptor.useMessageSetWireFormat && isExtensible {

                p.print(
                    "try decoder.decodeExtensionFieldsAsMessageSet(values: &_protobuf_extensionFieldValues, messageType: \(swiftFullName).self)"
                )

            } else {

                if fields.isEmpty && !isExtensible {
                    p.print(
                        "// Load everything into unknown fields",
                        "while try decoder.nextFieldNumber() != nil {}"
                    )
                } else {
                    generateWithLifetimeExtension(printer: &p, throws: true) { p in
                        p.print("while let fieldNumber = try decoder.nextFieldNumber() {")
                        p.withIndentation { p in
                            let normalizedExtensionRanges = descriptor._normalizedExtensionRanges
                            if !fields.isEmpty || normalizedExtensionRanges.count > 3 {
                                p.print(
                                    """
                                    // The use of inline closures is to circumvent an issue where the compiler
                                    // allocates stack space for every case branch when no optimizations are
                                    // enabled. https://github.com/apple/swift-protobuf/issues/1034
                                    switch fieldNumber {
                                    """
                                )
                                for f in fieldsSortedByNumber {
                                    f.generateDecodeFieldCase(printer: &p)
                                }
                                if isExtensible {
                                    p.print("case \(normalizedExtensionRanges.swiftCaseExpression):")
                                    p.printIndented(
                                        "try { try decoder.decodeExtensionField(values: &_protobuf_extensionFieldValues, messageType: \(swiftFullName).self, fieldNumber: fieldNumber) }()"
                                    )
                                }
                                p.print(
                                    "default: break",
                                    "}"
                                )
                            } else if isExtensible {
                                p.print(
                                    "if \(normalizedExtensionRanges.swiftBooleanExpression(variable: "fieldNumber")) {"
                                )
                                p.printIndented(
                                    "try decoder.decodeExtensionField(values: &_protobuf_extensionFieldValues, messageType: \(swiftFullName).self, fieldNumber: fieldNumber)"
                                )
                                p.print("}")
                            }
                        }
                        p.print("}")
                    }
                }

            }
        }
        p.print("}")
    }

    private func generateTraverse(printer p: inout CodePrinter) {
        p.print("\(visibility)func traverse<V: \(namer.swiftProtobufModulePrefix)Visitor>(visitor: inout V) throws {")
        p.withIndentation { p in
            generateWithLifetimeExtension(printer: &p, throws: true) { p in
                if let storage {
                    storage.generatePreTraverse(printer: &p)
                }

                let visitExtensionsName =
                    descriptor.useMessageSetWireFormat ? "visitExtensionFieldsAsMessageSet" : "visitExtensionFields"

                let usesLocals = fields.reduce(false) { $0 || $1.generateTraverseUsesLocals }
                if usesLocals {
                    p.print(
                        """
                        // The use of inline closures is to circumvent an issue where the compiler
                        // allocates stack space for every if/case branch local when no optimizations
                        // are enabled. https://github.com/apple/swift-protobuf/issues/1034 and
                        // https://github.com/apple/swift-protobuf/issues/1182
                        """
                    )
                }

                var ranges = descriptor._ambitiousExtensionRanges.makeIterator()
                var nextRange = ranges.next()
                for f in fieldsSortedByNumber {
                    while nextRange != nil && Int(nextRange!.lowerBound) < f.number {
                        p.print(
                            "try visitor.\(visitExtensionsName)(fields: _protobuf_extensionFieldValues, start: \(nextRange!.lowerBound), end: \(nextRange!.upperBound))"
                        )
                        nextRange = ranges.next()
                    }
                    f.generateTraverse(printer: &p)
                }
                while nextRange != nil {
                    p.print(
                        "try visitor.\(visitExtensionsName)(fields: _protobuf_extensionFieldValues, start: \(nextRange!.lowerBound), end: \(nextRange!.upperBound))"
                    )
                    nextRange = ranges.next()
                }
            }
            p.print("try unknownFields.traverse(visitor: &visitor)")
        }
        p.print("}")
    }

    private func generateMessageEquality(printer p: inout CodePrinter) {
        p.print("\(visibility)static func ==(lhs: \(swiftFullName), rhs: \(swiftFullName)) -> Bool {")
        p.withIndentation { p in
            var compareFields = true
            if let storage {
                p.print("if lhs._storage !== rhs._storage {")
                p.indent()
                p.print("let storagesAreEqual: Bool = ", newlines: false)
                if storage.storageProvidesEqualTo {
                    p.print("lhs._storage.isEqualTo(other: rhs._storage)")
                    compareFields = false
                }
            }
            if compareFields {
                generateWithLifetimeExtension(
                    printer: &p,
                    alsoCapturing: "rhs",
                    selfQualifier: "lhs"
                ) { p in
                    for f in fields {
                        f.generateFieldComparison(printer: &p)
                    }
                    if storage != nil {
                        p.print("return true")
                    }
                }
            }
            if storage != nil {
                p.print("if !storagesAreEqual {return false}")
                p.outdent()
                p.print("}")
            }
            p.print("if lhs.unknownFields != rhs.unknownFields {return false}")
            if isExtensible {
                p.print("if lhs._protobuf_extensionFieldValues != rhs._protobuf_extensionFieldValues {return false}")
            }
            p.print("return true")
        }
        p.print("}")
    }

    private func generateIsInitialized(printer p: inout CodePrinter) {

        var fieldCheckPrinter = CodePrinter(addNewlines: true)

        for f in fields {
            f.generateRequiredFieldCheck(printer: &fieldCheckPrinter)
        }

        for f in fields {
            f.generateIsInitializedCheck(printer: &fieldCheckPrinter)
        }

        let generatedChecks = !fieldCheckPrinter.isEmpty

        if !isExtensible && !generatedChecks {
            return
        }

        p.print("public var isInitialized: Bool {")
        p.withIndentation { p in
            if isExtensible {
                p.print("if !_protobuf_extensionFieldValues.isInitialized {return false}")
            }
            if generatedChecks {
                generateWithLifetimeExtension(printer: &p, returns: true) { p in
                    p.append(fieldCheckPrinter, indenting: true)
                    p.print("return true")
                }
            } else {
                p.print("return true")
            }
        }
        p.print(
            "}",
            ""
        )
    }

    private func generateWithLifetimeExtension(
        printer p: inout CodePrinter,
        throws canThrow: Bool = false,
        returns: Bool = false,
        alsoCapturing capturedVariable: String? = nil,
        selfQualifier qualifier: String? = nil,
        body: (inout CodePrinter) -> Void
    ) {
        if storage != nil {
            let prefixKeywords = "\(returns ? "return " : "")\(canThrow ? "try " : "")"

            let selfQualifier: String
            if let qualifier {
                selfQualifier = "\(qualifier)."
            } else {
                selfQualifier = ""
            }

            if let capturedVariable {
                let actualArgs = "(\(selfQualifier)_storage, \(capturedVariable)._storage)"
                let formalArgs = "(_args: (_StorageClass, _StorageClass))"
                p.print("\(prefixKeywords)withExtendedLifetime(\(actualArgs)) { \(formalArgs) in")
                p.indent()
                p.print("let _storage = _args.0")
                p.print("let \(capturedVariable)_storage = _args.1")
            } else {
                p.print(
                    "\(prefixKeywords)withExtendedLifetime(\(selfQualifier)_storage) { (_storage: _StorageClass) in"
                )
                p.indent()
            }
        }

        body(&p)

        if storage != nil {
            p.outdent()
            p.print("}")
        }
    }
}

extension MessageFieldFactory {

    func make(forFieldDescriptor field: FieldDescriptor) -> any FieldGenerator {
        guard field.realContainingOneof == nil else {
            return oneofs[Int(field.oneofIndex!)].fieldGenerator(forFieldNumber: Int(field.number))
        }
        return MessageFieldGenerator(
            descriptor: field,
            generatorOptions: generatorOptions,
            namer: namer,
            usesHeapStorage: useHeapStorage
        )
    }
}
