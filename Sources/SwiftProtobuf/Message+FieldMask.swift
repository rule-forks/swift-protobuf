// Sources/SwiftProtobuf/Message+FieldMask.swift - Message field mask extensions
//
// Copyright (c) 2014 - 2023 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------
///
/// Extend the Message types with FieldMask utilities.
///
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

extension Google_Protobuf_FieldMask {

    public struct MergeOptions {

        public init() {}

        public var replaceRepeatedFields = false

        public var replaceMessageFields = false
    }
}

#if FieldMaskUtilities

    #if canImport(FoundationEssentials)
        import FoundationEssentials
    #else
        import Foundation
    #endif

    extension Message {

        public static func isPathValid(
            _ path: String
        ) -> Bool {
            var cache: [PathStepKey: PathStepKind] = [:]
            return isFieldMaskPathValid(path[...], on: Self.self, cache: &cache)
        }
    }

    extension Message {

        public mutating func merge(
            from source: Self,
            fieldMask: Google_Protobuf_FieldMask,
            mergeOption: Google_Protobuf_FieldMask.MergeOptions = .init()
        ) throws {
            if fieldMask.paths.isEmpty {
                return
            }
            let tree = FieldMaskPathTree(paths: fieldMask.paths) { segment in
                Self.number(for: segment) != nil
            }
            if tree.isEmpty {
                return
            }
            let extracted = try extractPathValues(from: source, tree: tree)
            var workingCopy = self
            try applyFieldMaskTree(
                tree,
                extracted: extracted,
                mergeOption: mergeOption,
                into: &workingCopy
            )
            self = workingCopy
        }
    }

    extension Message where Self: Equatable, Self: _ProtoNameProviding {

        @discardableResult
        public mutating func trim(
            keeping fieldMask: Google_Protobuf_FieldMask
        ) -> Bool {
            if !fieldMask.isValid(for: Self.self) {
                return false
            }
            if fieldMask.paths.isEmpty {
                return false
            }
            var tmp = Self(removingAllFieldsOf: self)
            do {
                try tmp.merge(from: self, fieldMask: fieldMask)
                let changed = tmp != self
                self = tmp
                return changed
            } catch {
                return false
            }
        }
    }

    extension Message {
        fileprivate init(removingAllFieldsOf message: Self) {
            let newMessage: Self = .init()
            if var newExtensible = newMessage as? any ExtensibleMessage,
                let extensible = message as? any ExtensibleMessage
            {
                newExtensible._protobuf_extensionFieldValues = extensible._protobuf_extensionFieldValues
                self = newExtensible as? Self ?? newMessage
            } else {
                self = newMessage
            }
            self.unknownFields = message.unknownFields
        }
    }

#endif
