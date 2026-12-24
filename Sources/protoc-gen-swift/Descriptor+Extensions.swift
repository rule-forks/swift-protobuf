// Sources/protoc-gen-swift/Descriptor+Extensions.swift - Additions to Descriptors
//
// Copyright (c) 2014 - 2017 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

internal import SwiftProtobuf

package import SwiftProtobufPluginLibrary

extension FileDescriptor {
    var isBundledProto: Bool {
        SwiftProtobufInfo.isBundledProto(file: self)
    }

    var needsFoundationImport: Bool {
        if extensions.contains(where: { $0.type == .bytes }) {
            return true
        }

        if messages.contains(where: { $0.needsFoundationImport }) {
            return true
        }

        return false
    }

    package func computeImports(
        namer: SwiftProtobufNamer,
        directive: GeneratorOptions.ImportDirective,
        reexportPublicImports: Bool
    ) -> String {
        assert(namer.targetModule == (namer.mappings.moduleName(forFile: self) ?? ""))
        assert(!reexportPublicImports || directive != .implementationOnly)

        guard namer.mappings.hasMappings else {
            return ""
        }

        if dependencies.isEmpty {
            return ""
        }

        let importSnippet = directive.snippet
        var imports = Set<String>()
        for dependency in dependencies {
            if SwiftProtobufInfo.isBundledProto(file: dependency) {
                continue
            }
            if reexportPublicImports && publicDependencies.contains(where: { $0 === dependency }) {
                continue
            }
            if let depModule = namer.mappings.moduleName(forFile: dependency),
                depModule != namer.targetModule
            {
                imports.insert("\(importSnippet) \(depModule)")
            }
        }

        let exportingImports: [String] =
            reexportPublicImports
            ? computeSymbolReExports(
                namer: namer,
                useAccessLevelOnImports: directive.isAccessLevel
            )
            : [String]()

        var result = imports.sorted().joined(separator: "\n")
        if !exportingImports.isEmpty {
            if !result.isEmpty {
                result.append("\n")
            }
            result.append("// Use of 'import public' causes re-exports:\n")
            result.append(exportingImports.sorted().joined(separator: "\n"))
        }
        return result
    }

    private func computeSymbolReExports(namer: SwiftProtobufNamer, useAccessLevelOnImports: Bool) -> [String] {
        var result = [String]()

        var toScan = publicDependencies
        var visited = Set<String>()
        let exportedImportDirective = "@_exported\(useAccessLevelOnImports ? " public" : "") import"
        while let dependency = toScan.popLast() {
            let dependencyName = dependency.name
            if visited.contains(dependencyName) { continue }
            visited.insert(dependencyName)

            if SwiftProtobufInfo.isBundledProto(file: dependency) {
                continue
            }
            guard let depModule = namer.mappings.moduleName(forFile: dependency) else {
                continue
            }
            if depModule == namer.targetModule {
                continue
            }

            toScan.append(contentsOf: dependency.publicDependencies)

            for m in dependency.messages {
                result.append("\(exportedImportDirective) struct \(namer.fullName(message: m))")
            }
            for e in dependency.enums {
                result.append("\(exportedImportDirective) enum \(namer.fullName(enum: e))")
            }
            for e in dependency.extensions {
                result.append("\(exportedImportDirective) let \(namer.fullName(extensionField: e))")
            }
        }
        return result
    }
}

extension Descriptor {
    var useMessageSetWireFormat: Bool { options.messageSetWireFormat }

    var needsFoundationImport: Bool {
        if fields.contains(where: { $0.type == .bytes }) {
            return true
        }
        if extensions.contains(where: { $0.type == .bytes }) {
            return true
        }

        if messages.contains(where: { $0.needsFoundationImport }) {
            return true
        }

        return false
    }

    func containsRequiredFields() -> Bool {
        var alreadySeen = Set<String>()

        func helper(_ descriptor: Descriptor) -> Bool {
            if alreadySeen.contains(descriptor.fullName) {
                return false
            }
            alreadySeen.insert(descriptor.fullName)

            if !descriptor.messageExtensionRanges.isEmpty {
                return true
            }

            for f in descriptor.fields {
                if f.isRequired {
                    return true
                }
                if let messageType = f.messageType, helper(messageType) {
                    return true
                }
            }

            return false
        }

        return helper(self)
    }

    package var _normalizedExtensionRanges: [Range<Int32>] {
        self.messageExtensionRanges.map({ $0.start..<$0.end }).sortAndMergeContinuous()
    }

    package var _ambitiousExtensionRanges: [Range<Int32>] {
        var merged = self._normalizedExtensionRanges
        if merged.count > 1 {
            var fieldNumbersReversedIterator =
                self.fields.map({ Int($0.number) }).sorted(by: { $0 > $1 }).makeIterator()
            var nextFieldNumber = fieldNumbersReversedIterator.next()
            while nextFieldNumber != nil && merged.last!.lowerBound < nextFieldNumber! {
                nextFieldNumber = fieldNumbersReversedIterator.next()
            }

            for i in (0..<(merged.count - 1)).reversed() {
                if nextFieldNumber == nil || merged[i].lowerBound > nextFieldNumber! {
                    merged[i] = merged[i].lowerBound..<merged[i + 1].upperBound
                    merged.remove(at: i + 1)
                } else {
                    while nextFieldNumber != nil && merged[i].lowerBound < nextFieldNumber! {
                        nextFieldNumber = fieldNumbersReversedIterator.next()
                    }
                }
            }
        }
        return merged
    }
}

extension FieldDescriptor {
    func swiftType(namer: SwiftProtobufNamer) -> String {
        if case (let keyField, let valueField)? = messageType?.mapKeyAndValue {
            let keyType = keyField.swiftType(namer: namer)
            let valueType = valueField.swiftType(namer: namer)
            return "Dictionary<" + keyType + "," + valueType + ">"
        }

        let result: String
        switch type {
        case .double: result = "Double"
        case .float: result = "Float"
        case .int64: result = "Int64"
        case .uint64: result = "UInt64"
        case .int32: result = "Int32"
        case .fixed64: result = "UInt64"
        case .fixed32: result = "UInt32"
        case .bool: result = "Bool"
        case .string: result = "String"
        case .group: result = namer.fullName(message: messageType!)
        case .message: result = namer.fullName(message: messageType!)
        case .bytes: result = "Data"
        case .uint32: result = "UInt32"
        case .enum: result = namer.fullName(enum: enumType!)
        case .sfixed32: result = "Int32"
        case .sfixed64: result = "Int64"
        case .sint32: result = "Int32"
        case .sint64: result = "Int64"
        }

        if isRepeated {
            return "[\(result)]"
        }
        return result
    }

    func swiftStorageType(namer: SwiftProtobufNamer) -> String {
        let swiftType = self.swiftType(namer: namer)
        if isRepeated {
            return swiftType
        }
        guard realContainingOneof == nil else {
            return swiftType
        }
        guard hasPresence else {
            return swiftType
        }
        return "\(swiftType)?"
    }

    var protoGenericType: String {
        precondition(!isMap)

        switch type {
        case .double: return "Double"
        case .float: return "Float"
        case .int64: return "Int64"
        case .uint64: return "UInt64"
        case .int32: return "Int32"
        case .fixed64: return "Fixed64"
        case .fixed32: return "Fixed32"
        case .bool: return "Bool"
        case .string: return "String"
        case .group: return "Group"
        case .message: return "Message"
        case .bytes: return "Bytes"
        case .uint32: return "UInt32"
        case .enum: return "Enum"
        case .sfixed32: return "SFixed32"
        case .sfixed64: return "SFixed64"
        case .sint32: return "SInt32"
        case .sint64: return "SInt64"
        }
    }

    func swiftDefaultValue(namer: SwiftProtobufNamer) -> String {
        if isMap {
            return "[:]"
        }
        if isRepeated {
            return "[]"
        }

        if let defaultValue {
            switch type {
            case .double:
                switch defaultValue {
                case "inf": return "Double.infinity"
                case "-inf": return "-Double.infinity"
                case "nan": return "Double.nan"
                case "-nan": return "Double.nan"
                default: return defaultValue
                }

            case .float:
                switch defaultValue {
                case "inf": return "Float.infinity"
                case "-inf": return "-Float.infinity"
                case "nan": return "Float.nan"
                case "-nan": return "Float.nan"
                default: return defaultValue
                }

            case .string:
                return stringToEscapedStringLiteral(defaultValue)

            case .bytes:
                return escapedToDataLiteral(defaultValue)

            case .enum:
                let enumValue = enumType!.value(named: defaultValue)!
                return namer.dottedRelativeName(enumValue: enumValue)

            default:
                return defaultValue
            }
        }

        switch type {
        case .bool: return "false"
        case .string: return "String()"
        case .bytes: return "Data()"

        case .group, .message:
            return namer.fullName(message: messageType!) + "()"

        case .enum:
            return namer.dottedRelativeName(enumValue: enumType!.values.first!)

        default:
            return "0"
        }
    }

    func traitsType(namer: SwiftProtobufNamer) -> String {
        if case (let keyField, let valueField)? = messageType?.mapKeyAndValue {
            let keyTraits = keyField.traitsType(namer: namer)
            let valueTraits = valueField.traitsType(namer: namer)
            switch valueField.type {
            case .message:
                return "\(namer.swiftProtobufModulePrefix)_ProtobufMessageMap<\(keyTraits),\(valueTraits)>"

            case .enum:
                return "\(namer.swiftProtobufModulePrefix)_ProtobufEnumMap<\(keyTraits),\(valueTraits)>"

            default:
                return "\(namer.swiftProtobufModulePrefix)_ProtobufMap<\(keyTraits),\(valueTraits)>"
            }
        }
        switch type {
        case .double: return "\(namer.swiftProtobufModulePrefix)ProtobufDouble"
        case .float: return "\(namer.swiftProtobufModulePrefix)ProtobufFloat"
        case .int64: return "\(namer.swiftProtobufModulePrefix)ProtobufInt64"
        case .uint64: return "\(namer.swiftProtobufModulePrefix)ProtobufUInt64"
        case .int32: return "\(namer.swiftProtobufModulePrefix)ProtobufInt32"
        case .fixed64: return "\(namer.swiftProtobufModulePrefix)ProtobufFixed64"
        case .fixed32: return "\(namer.swiftProtobufModulePrefix)ProtobufFixed32"
        case .bool: return "\(namer.swiftProtobufModulePrefix)ProtobufBool"
        case .string: return "\(namer.swiftProtobufModulePrefix)ProtobufString"
        case .group, .message: return namer.fullName(message: messageType!)
        case .bytes: return "\(namer.swiftProtobufModulePrefix)ProtobufBytes"
        case .uint32: return "\(namer.swiftProtobufModulePrefix)ProtobufUInt32"
        case .enum: return namer.fullName(enum: enumType!)
        case .sfixed32: return "\(namer.swiftProtobufModulePrefix)ProtobufSFixed32"
        case .sfixed64: return "\(namer.swiftProtobufModulePrefix)ProtobufSFixed64"
        case .sint32: return "\(namer.swiftProtobufModulePrefix)ProtobufSInt32"
        case .sint64: return "\(namer.swiftProtobufModulePrefix)ProtobufSInt64"
        }
    }
}

extension EnumDescriptor {

    func value(named: String) -> EnumValueDescriptor? {
        for v in values {
            if v.name == named {
                return v
            }
        }
        return nil
    }

    package final class ValueAliasInfo {
        package let mainValues: [EnumValueDescriptor]

        package func aliases(_ value: EnumValueDescriptor) -> [EnumValueDescriptor]? {
            assert(mainValues.first!.enumType === value.enumType)
            return aliasesMap[value.index]
        }

        package func original(of: EnumValueDescriptor) -> EnumValueDescriptor? {
            assert(mainValues.first!.enumType === of.enumType)
            return aliasOfMap[of.index]
        }

        private let aliasesMap: [Int: [EnumValueDescriptor]]

        private let aliasOfMap: [Int: EnumValueDescriptor]

        package init(enumDescriptor descriptor: EnumDescriptor) {
            var mainValues = [EnumValueDescriptor]()
            var aliasesMap = [Int: [EnumValueDescriptor]]()
            var aliasOfMap = [Int: EnumValueDescriptor]()

            var firstValues = [Int32: EnumValueDescriptor]()
            for v in descriptor.values {
                if let aliasing = firstValues[v.number] {
                    aliasesMap[aliasing.index, default: []].append(v)
                    aliasOfMap[v.index] = aliasing
                } else {
                    firstValues[v.number] = v
                    mainValues.append(v)
                }
            }

            self.mainValues = mainValues
            self.aliasesMap = aliasesMap
            self.aliasOfMap = aliasOfMap
        }
    }

}
