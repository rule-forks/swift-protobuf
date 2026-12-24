// Sources/protoc-gen-swift/MessageStorageClassGenerator.swift - Message storage class logic
//
// Copyright (c) 2014 - 2016 Apple Inc. and the project authors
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

class MessageStorageClassGenerator {
    private let fields: [any FieldGenerator]

    init(fields: [any FieldGenerator]) {
        self.fields = fields
    }

    var storageVisibility: String {
        "fileprivate"
    }

    var storageProvidesEqualTo: Bool { false }

    func generateTypeDeclaration(printer p: inout CodePrinter) {
        p.print("fileprivate class _StorageClass {")
        p.withIndentation { p in
            generateStoredProperties(printer: &p)
            p.print(
                """

                  // This property is used as the initial default value for new instances of the type.
                  // The type itself is protecting the reference to its storage via CoW semantics.
                  // This will force a copy to be made of this reference when the first mutation occurs;
                  // hence, it is safe to mark this as `nonisolated(unsafe)`.
                  static nonisolated(unsafe) let defaultInstance = _StorageClass()

                private init() {}

                """
            )
            generateClone(printer: &p)
        }
        p.print("}")
    }

    func generateUniqueStorage(printer p: inout CodePrinter) {
        p.print("\(storageVisibility) mutating func _uniqueStorage() -> _StorageClass {")
        p.withIndentation { p in
            p.print("if !isKnownUniquelyReferenced(&_storage) {")
            p.printIndented("_storage = _StorageClass(copying: _storage)")
            p.print(
                "}",
                "return _storage"
            )
        }
        p.print("}")
    }

    func generatePreTraverse(printer p: inout CodePrinter) {
    }

    private func generateStoredProperties(printer p: inout CodePrinter) {
        for f in fields {
            f.generateStorage(printer: &p)
        }
    }

    private func generateClone(printer p: inout CodePrinter) {
        p.print("init(copying source: _StorageClass) {")
        p.withIndentation { p in
            for f in fields {
                f.generateStorageClassClone(printer: &p)
            }
        }
        p.print("}")
    }
}

class AnyMessageStorageClassGenerator: MessageStorageClassGenerator {
    override var storageVisibility: String { "internal" }
    override var storageProvidesEqualTo: Bool { true }

    override func generateTypeDeclaration(printer p: inout CodePrinter) {
        p.print("typealias _StorageClass = AnyMessageStorage")
    }

    override func generatePreTraverse(printer p: inout CodePrinter) {
        p.print("try _storage.preTraverse()")
    }
}
