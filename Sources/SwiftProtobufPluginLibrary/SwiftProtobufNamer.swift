// Sources/SwiftProtobufPluginLibrary/SwiftProtobufNamer.swift - A helper that generates SwiftProtobuf names.
//
// Copyright (c) 2014 - 2017 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------
///
/// A helper that can generate SwiftProtobuf names from types.
///
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

import Foundation

public final class SwiftProtobufNamer {
    var filePrefixCache = [String: String]()
    var enumValueRelativeNameCache = [String: String]()
    public let mappings: ProtoFileToModuleMappings
    public let targetModule: String

    public convenience init() {
        self.init(protoFileToModuleMappings: ProtoFileToModuleMappings(), targetModule: "")
    }

    public convenience init(
        currentFile file: FileDescriptor,
        protoFileToModuleMappings mappings: ProtoFileToModuleMappings
    ) {
        let targetModule = mappings.moduleName(forFile: file) ?? ""
        self.init(protoFileToModuleMappings: mappings, targetModule: targetModule)
    }

    init(
        protoFileToModuleMappings mappings: ProtoFileToModuleMappings,
        targetModule: String
    ) {
        self.mappings = mappings
        self.targetModule = targetModule
    }
}

extension SwiftProtobufNamer {

    public var swiftProtobufModuleName: String { mappings.swiftProtobufModuleName }

    public var swiftProtobufModulePrefix: String {
        guard targetModule != mappings.swiftProtobufModuleName else {
            return ""
        }
        return "\(mappings.swiftProtobufModuleName)."
    }

    private var topLevelForbiddenTypeNames: Set<String> {
        [self.swiftProtobufModuleName, "any", "some", "each"]
    }

    public func relativeName(message: Descriptor) -> String {
        guard message.containingType != nil else {
            let prefix = typePrefix(forFile: message.file)
            return NamingUtils.sanitize(
                messageName: prefix + message.name,
                forbiddenTypeNames: self.topLevelForbiddenTypeNames
            )
        }
        return NamingUtils.sanitize(messageName: message.name, forbiddenTypeNames: [self.swiftProtobufModuleName])
    }

    public func fullName(message: Descriptor) -> String {
        let relativeName = self.relativeName(message: message)
        guard let containingType = message.containingType else {
            return modulePrefix(file: message.file) + relativeName
        }
        return fullName(message: containingType) + "." + relativeName
    }

    public func relativeName(enum e: EnumDescriptor) -> String {
        guard e.containingType != nil else {
            let prefix = typePrefix(forFile: e.file)
            return NamingUtils.sanitize(
                enumName: prefix + e.name,
                forbiddenTypeNames: self.topLevelForbiddenTypeNames
            )
        }
        return NamingUtils.sanitize(enumName: e.name, forbiddenTypeNames: [self.swiftProtobufModuleName])
    }

    public func fullName(enum e: EnumDescriptor) -> String {
        let relativeName = self.relativeName(enum: e)
        guard let containingType = e.containingType else {
            return modulePrefix(file: e.file) + relativeName
        }
        return fullName(message: containingType) + "." + relativeName
    }

    private func computeRelativeNames(enum e: EnumDescriptor) {
        let stripper = NamingUtils.PrefixStripper(prefix: e.name)

        func candidateName(_ enumValue: EnumValueDescriptor) -> String {
            let baseName = enumValue.name
            if let stripped = stripper.strip(from: baseName) {
                return NamingUtils.toLowerCamelCase(stripped)
            }
            return NamingUtils.toLowerCamelCase(baseName)
        }

        var rawBuckets: [(candidate: String, values: [EnumValueDescriptor])] = []
        var rawBucketIndices: [String: Int] = [:]
        for enumValue in e.values {
            let candidate = candidateName(enumValue)
            if let index = rawBucketIndices[candidate] {
                rawBuckets[index].values.append(enumValue)
            } else {
                rawBucketIndices[candidate] = rawBuckets.count
                rawBuckets.append((candidate: candidate, values: [enumValue]))
            }
        }

        var collidingBuckets: [(base: String, values: [EnumValueDescriptor])] = []
        var sanitizedBuckets: [(key: String, sanitized: String, values: [EnumValueDescriptor])] = []
        var sanitizedBucketIndices: [String: Int] = [:]
        for bucket in rawBuckets {
            let firstNumber = bucket.values[0].number
            let hasMultipleValues = bucket.values.contains(where: { $0.number != firstNumber })
            if hasMultipleValues {
                collidingBuckets.append((base: bucket.candidate, values: bucket.values))
            } else {
                let sanitized = NamingUtils.sanitize(enumCaseName: bucket.candidate)
                let key = NamingUtils.trimBackticks(sanitized)
                if let index = sanitizedBucketIndices[key] {
                    sanitizedBuckets[index].values.append(contentsOf: bucket.values)
                } else {
                    sanitizedBucketIndices[key] = sanitizedBuckets.count
                    sanitizedBuckets.append((key: key, sanitized: sanitized, values: bucket.values))
                }
            }
        }

        var usedNames: [String: (number: Int32, name: String)] = [:]
        for bucket in sanitizedBuckets {
            let firstNumber = bucket.values[0].number
            let hasMultipleValues = bucket.values.contains(where: { $0.number != firstNumber })
            if hasMultipleValues {
                collidingBuckets.append((base: bucket.key, values: bucket.values))
            } else {
                usedNames[bucket.key] = (number: firstNumber, name: bucket.sanitized)
                for enumValue in bucket.values {
                    enumValueRelativeNameCache[enumValue.fullName] = bucket.sanitized
                }
            }
        }
        collidingBuckets.sort(by: { $0.values[0].index < $1.values[0].index })

        for bucket in collidingBuckets {
            for enumValue in bucket.values {
                let suffix =
                    enumValue.number >= 0
                    ? "_\(enumValue.number)"
                    : "_n\(enumValue.number.magnitude)"
                var rawName = bucket.base + suffix
                while true {
                    let sanitized = NamingUtils.sanitize(enumCaseName: rawName)
                    let key = NamingUtils.trimBackticks(sanitized)
                    guard let existing = usedNames[key] else {
                        usedNames[key] = (number: enumValue.number, name: sanitized)
                        enumValueRelativeNameCache[enumValue.fullName] = sanitized
                        break
                    }
                    if existing.number == enumValue.number {
                        enumValueRelativeNameCache[enumValue.fullName] = existing.name
                        break
                    }
                    rawName = key + "_"
                }
            }
        }
    }

    public func relativeName(enumValue: EnumValueDescriptor) -> String {
        if let name = enumValueRelativeNameCache[enumValue.fullName] {
            return name
        }
        computeRelativeNames(enum: enumValue.enumType)
        return enumValueRelativeNameCache[enumValue.fullName]!
    }

    public func fullName(enumValue: EnumValueDescriptor) -> String {
        fullName(enum: enumValue.enumType) + "." + relativeName(enumValue: enumValue)
    }

    public func dottedRelativeName(enumValue: EnumValueDescriptor) -> String {
        let relativeName = self.relativeName(enumValue: enumValue)
        return "." + NamingUtils.trimBackticks(relativeName)
    }

    @available(*, deprecated, message: "Please open a GitHub issue if you think functionality is missing.")
    public func uniquelyNamedValues(enum e: EnumDescriptor) -> [EnumValueDescriptor] {
        e.values.filter {
            guard let aliasOf = $0.aliasOf else { return true }
            let relativeName = self.relativeName(enumValue: $0)
            let aliasOfRelativeName = self.relativeName(enumValue: aliasOf)
            guard relativeName != aliasOfRelativeName else { return false }
            let firstAlias = aliasOf.aliases.firstIndex {
                let otherRelativeName = self.relativeName(enumValue: $0)
                return relativeName == otherRelativeName
            }
            return aliasOf.aliases[firstAlias!] === $0
        }
    }

    public func relativeName(oneof: OneofDescriptor) -> String {
        let camelCase = NamingUtils.toUpperCamelCase(oneof.name)
        return NamingUtils.sanitize(oneofName: "OneOf_\(camelCase)", forbiddenTypeNames: [self.swiftProtobufModuleName])
    }

    public func fullName(oneof: OneofDescriptor) -> String {
        fullName(message: oneof.containingType) + "." + relativeName(oneof: oneof)
    }

    public func relativeName(extensionField field: FieldDescriptor) -> String {
        precondition(field.isExtension)

        guard field.extensionScope != nil else {
            let swiftPrefix = typePrefix(forFile: field.file)
            return swiftPrefix + "Extensions_" + field.namingBase
        }
        return NamingUtils.sanitize(messageScopedExtensionName: field.namingBase)
    }

    public func fullName(extensionField field: FieldDescriptor) -> String {
        precondition(field.isExtension)

        let relativeName = self.relativeName(extensionField: field)
        guard let extensionScope = field.extensionScope else {
            return modulePrefix(file: field.file) + relativeName
        }
        let extensionScopeSwiftFullName = fullName(message: extensionScope)
        let relativeNameNoBackticks = NamingUtils.trimBackticks(relativeName)
        return extensionScopeSwiftFullName + ".Extensions." + relativeNameNoBackticks
    }

    public typealias MessageFieldNames = (name: String, prefixed: String, has: String, clear: String)

    public func messagePropertyNames(
        field: FieldDescriptor,
        prefixed: String,
        includeHasAndClear: Bool
    ) -> MessageFieldNames {
        precondition(!field.isExtension)

        let lowerName = NamingUtils.toLowerCamelCase(field.namingBase)
        let fieldName = NamingUtils.sanitize(fieldName: lowerName)
        let prefixedFieldName =
            prefixed.isEmpty ? "" : NamingUtils.sanitize(fieldName: "\(prefixed)\(lowerName)", basedOn: lowerName)

        if !includeHasAndClear {
            return MessageFieldNames(name: fieldName, prefixed: prefixedFieldName, has: "", clear: "")
        }

        let upperName = NamingUtils.toUpperCamelCase(field.namingBase)
        let hasName = NamingUtils.sanitize(fieldName: "has\(upperName)", basedOn: lowerName)
        let clearName = NamingUtils.sanitize(fieldName: "clear\(upperName)", basedOn: lowerName)

        return MessageFieldNames(name: fieldName, prefixed: prefixedFieldName, has: hasName, clear: clearName)
    }

    public typealias OneofFieldNames = (name: String, prefixed: String)

    public func messagePropertyName(oneof: OneofDescriptor, prefixed: String = "_") -> OneofFieldNames {
        let lowerName = NamingUtils.toLowerCamelCase(oneof.name)
        let fieldName = NamingUtils.sanitize(fieldName: lowerName)
        let prefixedFieldName = NamingUtils.sanitize(fieldName: "\(prefixed)\(lowerName)", basedOn: lowerName)
        return OneofFieldNames(name: fieldName, prefixed: prefixedFieldName)
    }

    public typealias MessageExtensionNames = (value: String, has: String, clear: String)

    public func messagePropertyNames(extensionField field: FieldDescriptor) -> MessageExtensionNames {
        precondition(field.isExtension)

        let fieldBaseName = NamingUtils.toLowerCamelCase(field.namingBase)

        let fieldName: String
        let hasName: String
        let clearName: String

        if let extensionScope = field.extensionScope {
            let extensionScopeSwiftFullName = fullName(message: extensionScope)
            fieldName = NamingUtils.periodsToUnderscores(extensionScopeSwiftFullName + "_" + fieldBaseName)
            let fieldNameFirstUp = NamingUtils.uppercaseFirstCharacter(fieldName)
            hasName = "has" + fieldNameFirstUp
            clearName = "clear" + fieldNameFirstUp
        } else {
            let swiftPrefix = typePrefix(forFile: field.file)
            let prefixedName = swiftPrefix + fieldBaseName
            fieldName = NamingUtils.sanitize(fieldName: prefixedName)
            if swiftPrefix.isEmpty {
                let upperName = NamingUtils.toUpperCamelCase(field.namingBase)
                hasName = NamingUtils.sanitize(fieldName: "has\(upperName)", basedOn: fieldBaseName)
                clearName = NamingUtils.sanitize(fieldName: "clear\(upperName)", basedOn: fieldBaseName)
            } else {
                let fieldNameFirstUp = NamingUtils.uppercaseFirstCharacter(prefixedName)
                hasName = NamingUtils.sanitize(fieldName: "has\(fieldNameFirstUp)", basedOn: prefixedName)
                clearName = NamingUtils.sanitize(fieldName: "clear\(fieldNameFirstUp)", basedOn: prefixedName)
            }
        }

        return MessageExtensionNames(value: fieldName, has: hasName, clear: clearName)
    }

    public func typePrefix(forFile file: FileDescriptor) -> String {
        if let result = filePrefixCache[file.name] {
            return result
        }

        let result = NamingUtils.typePrefix(
            protoPackage: file.package,
            fileOptions: file.options
        )
        filePrefixCache[file.name] = result
        return result
    }

    func modulePrefix(file: FileDescriptor) -> String {
        guard let prefix = mappings.moduleName(forFile: file) else {
            return String()
        }

        if prefix == targetModule {
            return String()
        }

        return "\(prefix)."
    }
}
