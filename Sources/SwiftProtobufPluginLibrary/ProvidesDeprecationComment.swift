// Sources/SwiftProtobufPluginLibrary/ProvidesDeprecationComment.swift
//
// Copyright (c) 2014 - 2017 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

import Foundation
internal import SwiftProtobuf

public protocol ProvidesDeprecationComment {
    func deprecationComment(commentPrefix: String) -> String
}

public protocol SimpleProvidesDeprecationComment: ProvidesDeprecationComment {
    var typeName: String { get }
    var isDeprecated: Bool { get }
}

extension SimpleProvidesDeprecationComment {
    public func deprecationComment(commentPrefix: String) -> String {
        guard isDeprecated else { return String() }
        return "\(commentPrefix) NOTE: This \(typeName) was marked as deprecated in the .proto file\n"
    }
}

public protocol TypeOrFileProvidesDeprecationComment: ProvidesDeprecationComment {
    var typeName: String { get }
    var isDeprecated: Bool { get }
    var file: FileDescriptor! { get }
}

extension TypeOrFileProvidesDeprecationComment {
    public func deprecationComment(commentPrefix: String) -> String {
        if isDeprecated {
            return "\(commentPrefix) NOTE: This \(typeName) was marked as deprecated in the .proto file.\n"
        }
        guard file.options.deprecated else { return String() }
        return "\(commentPrefix) NOTE: The whole .proto file that defined this \(typeName) was marked as deprecated.\n"
    }
}

extension ProvidesDeprecationComment where Self: ProvidesSourceCodeLocation {
    public func protoSourceCommentsWithDeprecation(
        commentPrefix: String = "///",
        leadingDetachedPrefix: String? = nil
    ) -> String {
        let protoSourceComments = protoSourceComments(
            commentPrefix: commentPrefix,
            leadingDetachedPrefix: leadingDetachedPrefix
        )
        let deprecationComments = deprecationComment(commentPrefix: commentPrefix)

        if deprecationComments.isEmpty {
            return protoSourceComments
        }
        if protoSourceComments.isEmpty {
            return deprecationComments
        }
        return "\(protoSourceComments)\(commentPrefix)\n\(deprecationComments)"
    }
}
