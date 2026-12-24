// Sources/SwiftProtobufPluginLibrary/NamingUtils.swift - Utilities for generating names
//
// Copyright (c) 2014 - 2017 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.
///
/// This provides some utilities for generating names.
///
/// NOTE: Only a very small subset of this is public. The intent is for this to
/// expose a defined api within the PluginLib, but the the SwiftProtobufNamer
/// to be what exposes the reusable parts at a much higher level. This reduces
/// the changes of something being reimplemented but with minor differences.
///
// -----------------------------------------------------------------------------

internal import Foundation
internal import Google_Protocol_Buffers
package import SwiftProtobuf

private let reservedTypeNames: Set<String> = {
    () -> Set<String> in
    var names: Set<String> = []

    names.insert("SwiftProtobuf")

    names.insert("Extensions")

    names.insert("protoMessageName")

    names.insert("decodeMessage")
    names.insert("traverse")

    names.insert("isInitialized")
    names.insert("unknownFields")

    names.insert("debugDescription")
    names.insert("description")
    names.insert("dynamicType")
    names.insert("hashValue")

    names.insert("Type")
    names.insert("Protocol")

    names.insert("Swift")

    names.insert("Equatable")
    names.insert("Hashable")
    names.insert("Sendable")

    names = names.union(swiftKeywordsUsedInDeclarations)
    names = names.union(swiftKeywordsUsedInStatements)
    names = names.union(swiftKeywordsUsedInExpressionsAndTypes)
    names = names.union(swiftCommonTypes)
    names = names.union(swiftSpecialVariables)
    return names
}()

private let quotableFieldNames: Set<String> = {
    () -> Set<String> in
    var names: Set<String> = []

    names = names.union(swiftKeywordsUsedInDeclarations)
    names = names.union(swiftKeywordsUsedInStatements)
    names = names.union(swiftKeywordsUsedInExpressionsAndTypes)
    return names
}()

private let reservedFieldNames: Set<String> = {
    () -> Set<String> in
    var names: Set<String> = []

    names.insert("isInitialized")
    names.insert("unknownFields")

    names.insert("debugDescription")
    names.insert("description")
    names.insert("dynamicType")
    names.insert("hashValue")
    names.insert("init")
    names.insert("self")

    names.insert("Type")
    names.insert("Protocol")

    names = names.union(swiftCommonTypes)
    names = names.union(swiftSpecialVariables)
    return names
}()

private let quotableEnumCases: Set<String> = {
    () -> Set<String> in
    var names: Set<String> = []

    names.insert("associativity")
    names.insert("dynamicType")
    names.insert("optional")
    names.insert("required")

    names = names.union(swiftKeywordsUsedInDeclarations)
    names = names.union(swiftKeywordsUsedInStatements)
    names = names.union(swiftKeywordsUsedInExpressionsAndTypes)
    return names
}()

private let reservedEnumCases: Set<String> = [
    "allCases",
    "debugDescription",
    "description",
    "dynamicType",
    "hashValue",
    "init",
    "rawValue",
    "self",
]

private let quotableMessageScopedExtensionNames: Set<String> = quotableEnumCases
private let reservedMessageScopedExtensionNames: Set<String> = reservedEnumCases.union(["Protocol", "Type"])

private func isAllUnderscore(_ s: String) -> Bool {
    if s.isEmpty {
        return false
    }
    for c in s.unicodeScalars {
        if c != "_" { return false }
    }
    return true
}

private func sanitizeTypeName(_ s: String, disambiguator: String, forbiddenTypeNames: Set<String>) -> String {
    if reservedTypeNames.contains(s) {
        return s + disambiguator
    } else if isAllUnderscore(s) {
        return s + disambiguator
    } else if s.hasSuffix(disambiguator) {
        let e = s.index(s.endIndex, offsetBy: -disambiguator.count)
        let truncated = String(s[..<e])
        return sanitizeTypeName(truncated, disambiguator: disambiguator, forbiddenTypeNames: forbiddenTypeNames)
            + disambiguator
    } else if forbiddenTypeNames.contains(s) {
        return s + disambiguator
    } else {
        return s
    }
}

private func isCharacterUppercase(_ s: String, index: Int) -> Bool {
    let scalars = s.unicodeScalars
    let start = scalars.index(scalars.startIndex, offsetBy: index)
    if start == scalars.endIndex {
        return false
    }
    return scalars[start].isASCUppercase
}

private func makeUnicodeScalarView(
    from unicodeScalar: UnicodeScalar
) -> String.UnicodeScalarView {
    var view = String.UnicodeScalarView()
    view.append(unicodeScalar)
    return view
}

private enum CamelCaser {
    static let appreviations: Set<String> = ["url", "http", "https", "id"]

    enum CharClass {
        case digit
        case lower
        case upper
        case underscore
        case other

        init(_ from: UnicodeScalar) {
            switch from {
            case "0"..."9":
                self = .digit

            case "a"..."z":
                self = .lower

            case "A"..."Z":
                self = .upper

            case "_":
                self = .underscore

            default:
                self = .other
            }
        }
    }

    static func transform(_ s: String, initialUpperCase: Bool) -> String {
        var result = String()
        var current = String.UnicodeScalarView()
        var lastClass = CharClass("\0")

        func addCurrent() {
            guard !current.isEmpty else {
                return
            }
            var currentAsString = String(current)
            if result.isEmpty && !initialUpperCase {
            } else if appreviations.contains(currentAsString) {
                currentAsString = currentAsString.uppercased()
            } else {
                currentAsString = NamingUtils.uppercaseFirstCharacter(currentAsString)
            }
            result += String(currentAsString)
            current = String.UnicodeScalarView()
        }

        for scalar in s.unicodeScalars {
            let scalarClass = CharClass(scalar)
            switch scalarClass {
            case .digit:
                if lastClass != .digit {
                    addCurrent()
                }
                if result.isEmpty {
                    result += "_"
                }
                current.append(scalar)

            case .upper:
                if lastClass != .upper {
                    addCurrent()
                }
                current.append(scalar.ascLowercased())

            case .lower:
                if lastClass != .lower && lastClass != .upper {
                    addCurrent()
                }
                current.append(scalar)

            case .underscore:
                addCurrent()
                if lastClass == .underscore {
                    result += "_"
                }

            case .other:
                addCurrent()
                let escapeIt =
                    result.isEmpty
                    ? !isSwiftIdentifierHeadCharacter(scalar)
                    : !isSwiftIdentifierCharacter(scalar)
                if escapeIt {
                    result.append("_u\(scalar.value)")
                } else {
                    current.append(scalar)
                }
            }

            lastClass = scalarClass
        }

        addCurrent()

        if lastClass == .underscore {
            result += "_"
        }

        return result
    }
}

public enum NamingUtils {

    package static func typePrefix(protoPackage: String, fileOptions: Google_Protobuf_FileOptions) -> String {
        if fileOptions.hasSwiftPrefix {
            return fileOptions.swiftPrefix
        }

        if protoPackage.isEmpty {
            return String()
        }

        var prefix = String.UnicodeScalarView()
        var makeUpper = true
        for c in protoPackage.unicodeScalars {
            if c == "_" {
                makeUpper = true
            } else if c == "." {
                makeUpper = true
                prefix.append("_")
            } else {
                if prefix.isEmpty && c.isASCDigit {
                    prefix.append("_")
                }
                if makeUpper {
                    prefix.append(c.ascUppercased())
                    makeUpper = false
                } else {
                    prefix.append(c)
                }
            }
        }
        return String(prefix) + "_"
    }

    package struct PrefixStripper {
        private let prefixChars: String.UnicodeScalarView

        package init(prefix: String) {
            self.prefixChars = prefix.lowercased().replacingOccurrences(of: "_", with: "").unicodeScalars
        }

        package func strip(from: String) -> String? {
            var prefixIndex = prefixChars.startIndex
            let prefixEnd = prefixChars.endIndex

            let fromChars = from.lowercased().unicodeScalars
            var fromIndex = fromChars.startIndex
            let fromEnd = fromChars.endIndex

            while prefixIndex != prefixEnd {
                if fromIndex == fromEnd {
                    return nil
                }

                if fromChars[fromIndex] == "_" {
                    fromIndex = fromChars.index(after: fromIndex)
                    continue
                }

                if prefixChars[prefixIndex] != fromChars[fromIndex] {
                    return nil
                }

                prefixIndex = prefixChars.index(after: prefixIndex)
                fromIndex = fromChars.index(after: fromIndex)
            }

            while fromIndex != fromEnd && fromChars[fromIndex] == "_" {
                fromIndex = fromChars.index(after: fromIndex)
            }

            if fromIndex == fromEnd {
                return nil
            }

            guard fromChars[fromIndex].isASCLowercase else {
                return nil
            }

            let count = fromChars.distance(from: fromChars.startIndex, to: fromIndex)
            let idx = from.index(from.startIndex, offsetBy: count)
            return String(from[idx..<from.endIndex])
        }
    }

    package static func sanitize(messageName s: String, forbiddenTypeNames: Set<String>) -> String {
        sanitizeTypeName(s, disambiguator: "Message", forbiddenTypeNames: forbiddenTypeNames)
    }

    package static func sanitize(enumName s: String, forbiddenTypeNames: Set<String>) -> String {
        sanitizeTypeName(s, disambiguator: "Enum", forbiddenTypeNames: forbiddenTypeNames)
    }

    package static func sanitize(oneofName s: String, forbiddenTypeNames: Set<String>) -> String {
        sanitizeTypeName(s, disambiguator: "Oneof", forbiddenTypeNames: forbiddenTypeNames)
    }

    package static func sanitize(fieldName s: String, basedOn: String) -> String {
        if basedOn.hasPrefix("clear") && isCharacterUppercase(basedOn, index: 5) {
            return s + "_p"
        } else if basedOn.hasPrefix("has") && isCharacterUppercase(basedOn, index: 3) {
            return s + "_p"
        } else if reservedFieldNames.contains(basedOn) {
            return s + "_p"
        } else if basedOn == s && quotableFieldNames.contains(basedOn) {
            return "`\(s)`"
        } else if isAllUnderscore(basedOn) {
            return s + "__"
        } else {
            return s
        }
    }

    package static func sanitize(fieldName s: String) -> String {
        sanitize(fieldName: s, basedOn: s)
    }

    package static func sanitize(enumCaseName s: String) -> String {
        if reservedEnumCases.contains(s) {
            return "\(s)_"
        } else if quotableEnumCases.contains(s) {
            return "`\(s)`"
        } else if isAllUnderscore(s) {
            return s + "__"
        } else {
            return s
        }
    }

    package static func sanitize(messageScopedExtensionName s: String) -> String {
        if reservedMessageScopedExtensionNames.contains(s) {
            return "\(s)_"
        } else if quotableMessageScopedExtensionNames.contains(s) {
            return "`\(s)`"
        } else if isAllUnderscore(s) {
            return s + "__"
        } else {
            return s
        }
    }

    package static func uppercaseFirstCharacter(_ s: String) -> String {
        let out = s.unicodeScalars
        guard let first = out.first else {
            return s
        }
        var result = makeUnicodeScalarView(from: first.ascUppercased())
        result.append(
            contentsOf: out[out.index(after: out.startIndex)..<out.endIndex]
        )
        return String(result)
    }

    public static func toUpperCamelCase(_ s: String) -> String {
        CamelCaser.transform(s, initialUpperCase: true)
    }

    public static func toLowerCamelCase(_ s: String) -> String {
        CamelCaser.transform(s, initialUpperCase: false)
    }

    package static func trimBackticks(_ s: String) -> String {
        let backtick = "`"
        guard s.hasPrefix(backtick) else {
            assert(!s.hasSuffix(backtick))
            return s
        }
        assert(s.hasSuffix(backtick))
        let result = s.dropFirst().dropLast()
        assert(!result.hasPrefix(backtick) && !result.hasSuffix(backtick))
        return String(result)
    }

    static func periodsToUnderscores(_ s: String) -> String {
        s.replacingOccurrences(of: ".", with: "_")
    }

    public static func toJsonFieldName(_ s: String) -> String {
        Google.ProtocolBuffers.Schema.Field.jsonName(for: s)
    }

    public static func splitPath(pathname: String) -> (dir: String, base: String, suffix: String) {
        var dir = ""
        var base = ""
        var suffix = ""
        for c in pathname {
            if c == "/" {
                dir += base + suffix + String(c)
                base = ""
                suffix = ""
            } else if c == "." {
                base += suffix
                suffix = String(c)
            } else {
                suffix += String(c)
            }
        }
        let validSuffix = suffix.isEmpty || suffix.first == "."
        if !validSuffix {
            base += suffix
            suffix = ""
        }
        return (dir: dir, base: base, suffix: suffix)
    }

    public static func stripProto(filename: String) -> String {
        if filename.hasSuffix(".protodevel") {
            return String(filename.dropLast(11))
        } else if filename.hasSuffix(".proto") {
            return String(filename.dropLast(6))
        } else {
            return filename
        }
    }
}
