// Sources/SwiftProtobufPluginLibrary/CodePrinter.swift - Code output
//
// Copyright (c) 2014 - 2016 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------
///
/// This provides some basic indentation management for emitting structured
/// source code text.
///
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

public struct CodePrinter {

    private var contentScalars = String.UnicodeScalarView()

    private let singleIndent: String.UnicodeScalarView

    private var indentation = String.UnicodeScalarView()

    private var atLineStart = true

    private let newlines: Bool

    public init(indent: String.UnicodeScalarView = "  ".unicodeScalars) {
        contentScalars.reserveCapacity(CodePrinter.initialBufferSize)
        singleIndent = indent
        newlines = false
    }

    public init(
        indent: String.UnicodeScalarView = "  ".unicodeScalars,
        addNewlines newlines: Bool
    ) {
        contentScalars.reserveCapacity(CodePrinter.initialBufferSize)
        singleIndent = indent
        self.newlines = newlines
    }

    public init(_ parent: CodePrinter) {
        self.init(parent, addNewlines: parent.newlines)
    }

    public init(_ parent: CodePrinter, addNewlines newlines: Bool) {
        self.init(indent: parent.singleIndent, addNewlines: newlines)
        indentation = parent.indentation
    }
}

extension CodePrinter {

    private static let initialBufferSize = 65536

    private static let kNewline: String.UnicodeScalarView.Element = "\n"

    public var content: String {
        String(contentScalars)
    }

    public var isEmpty: Bool { contentScalars.isEmpty }

    public mutating func print(_ text: String...) {
        if text.isEmpty {
            contentScalars.append(CodePrinter.kNewline)
            atLineStart = true
        } else {
            for t in text {
                printInternal(t.unicodeScalars, addNewline: newlines)
            }
        }
    }

    public mutating func print(_ text: String..., newlines: Bool) {
        if text.isEmpty {
            assert(
                newlines,
                "Disabling newlines with no strings doesn't make sense."
            )
            contentScalars.append(CodePrinter.kNewline)
            atLineStart = true
        } else {
            for t in text {
                printInternal(t.unicodeScalars, addNewline: newlines)
            }
        }
    }

    public mutating func printIndented(_ text: String...) {
        indent()
        for t in text {
            printInternal(t.unicodeScalars, addNewline: newlines)
        }
        outdent()
    }

    private mutating func printInternal(
        _ scalars: String.UnicodeScalarView,
        addNewline: Bool
    ) {
        for scalar in scalars {
            if atLineStart && scalar != CodePrinter.kNewline {
                contentScalars.append(contentsOf: indentation)
            }
            contentScalars.append(scalar)
            atLineStart = (scalar == CodePrinter.kNewline)
        }
        if addNewline {
            contentScalars.append(CodePrinter.kNewline)
            atLineStart = true
        }
    }

    public mutating func append(_ printer: CodePrinter, indenting: Bool = false) {
        if indenting {
            printInternal(printer.contentScalars, addNewline: false)
        } else {
            contentScalars.append(contentsOf: printer.contentScalars)
            atLineStart = printer.atLineStart
        }
    }

    public mutating func indent() {
        indentation.append(contentsOf: singleIndent)
    }

    public mutating func outdent() {
        let indentCount = singleIndent.count
        precondition(indentation.count >= indentCount, "Cannot outdent past the left margin")
        indentation.removeLast(indentCount)
    }

    public mutating func withIndentation(body: (_ p: inout CodePrinter) -> Void) {
        indent()
        body(&self)
        outdent()
    }
}
