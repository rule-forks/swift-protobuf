// Sources/SwiftProtobufPluginLibrary/SwiftLanguage.swift - Swift language utilities
//
// Copyright (c) 2014 - 2016 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------
///
/// Utility functions for dealing with Swift language issues
///
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

import Foundation

func isSwiftIdentifierHeadCharacter(_ c: UnicodeScalar) -> Bool {
    switch c.value {
    case 0x61...0x7a, 0x41...0x5a: return true
    case 0x5f: return true
    case 0xa8, 0xaa, 0xad, 0xaf, 0xb2...0xb5, 0xb7...0xba: return true
    case 0xbc...0xbe, 0xc0...0xd6, 0xd8...0xf6, 0xf8...0xff: return true
    case 0x100...0x2ff, 0x370...0x167f, 0x1681...0x180d, 0x180f...0x1dbf: return true
    case 0x1e00...0x1fff: return true
    case 0x200b...0x200d, 0x202a...0x202e, 0x203F, 0x2040, 0x2054, 0x2060...0x206f: return true
    case 0x2070...0x20cf, 0x2100...0x218f, 0x2460...0x24ff, 0x2776...0x2793: return true
    case 0x2c00...0x2dff, 0x2e80...0x2fff: return true
    case 0x3004...0x3007, 0x3021...0x302f, 0x3031...0x303f, 0x3040...0xd7ff: return true
    case 0xf900...0xfd3d, 0xfd40...0xfdcf, 0xfdf0...0xfe1f, 0xfe30...0xfe44: return true
    case 0xfe47...0xfffd: return true
    case 0x10000...0x1fffd, 0x20000...0x2fffd, 0x30000...0x3fffd, 0x40000...0x4fffd: return true
    case 0x50000...0x5fffd, 0x60000...0x6fffd, 0x70000...0x7fffd, 0x80000...0x8fffd: return true
    case 0x90000...0x9fffd, 0xa0000...0xafffd, 0xb0000...0xbfffd, 0xc0000...0xcfffd: return true
    case 0xd0000...0xdfffd, 0xe0000...0xefffd: return true

    default: return false
    }
}

func isSwiftIdentifierCharacter(_ c: UnicodeScalar) -> Bool {
    switch c.value {
    case 0x30...0x39: return true
    case 0x300...0x36F, 0x1dc0...0x1dff, 0x20d0...0x20ff, 0xfe20...0xfe2f: return true
    default: return isSwiftIdentifierHeadCharacter(c)
    }
}

public func isValidSwiftIdentifier(_ s: String, allowQuoted: Bool = false) -> Bool {
    var s = s
    if allowQuoted && s.hasPrefix("`") && s.hasSuffix("`") {
        s.removeFirst()
        s.removeLast()
    }
    if s == "_" {
        return false
    }
    var i = s.unicodeScalars.makeIterator()
    guard let first = i.next(), isSwiftIdentifierHeadCharacter(first) else {
        return false
    }
    while let c = i.next() {
        if !isSwiftIdentifierCharacter(c) {
            return false
        }
    }
    return true
}

public let swiftKeywordsUsedInDeclarations: Set<String> = [
    "associatedtype", "class", "deinit", "enum", "extension",
    "fileprivate", "func", "import", "init", "inout", "internal",
    "let", "open", "operator", "precedencegroup", "private", "protocol",
    "public", "static", "struct", "subscript", "typealias", "var",
]

public let swiftKeywordsUsedInStatements: Set<String> = [
    "break", "case",
    "continue", "default", "defer", "do", "else", "fallthrough",
    "for", "guard", "if", "in", "repeat", "return", "switch", "where",
    "while",
]

public let swiftKeywordsUsedInExpressionsAndTypes: Set<String> = [
    "as",
    "Any", "catch", "false", "is", "nil", "rethrows", "super", "self",
    "Self", "throw", "throws", "true", "try",
]

public let swiftKeywordsWithNumberSign: Set<String> = [
    "#available",
    "#colorLiteral", "#column", "#else", "#elseif", "#endif", "#file",
    "#fileLiteral", "#function", "#if", "#imageLiteral", "#line",
    "#selector", "#sourceLocation",
]

public let swiftKeywordsReservedInParticularContexts: Set<String> = [
    "associativity", "convenience", "dynamic", "didSet", "final",
    "get", "infix", "indirect", "lazy", "left", "mutating", "none",
    "nonmutating", "optional", "override", "postfix", "precedence",
    "prefix", "Protocol", "required", "right", "set", "Type",
    "unowned", "weak", "willSet",
]

public let swiftCommonTypes: Set<String> = [
    "Bool", "Data", "Double", "Float", "Int",
    "Int32", "Int64", "String", "UInt", "UInt32", "UInt64",
]

public let swiftSpecialVariables: Set<String> = [
    "__COLUMN__",
    "__FILE__", "__FUNCTION__", "__LINE__",
]
