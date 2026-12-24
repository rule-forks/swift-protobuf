// Sources/SwiftProtobuf/UnknownStorage.swift - Handling unknown fields
//
// Copyright (c) 2014 - 2016 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.
///
/// Proto2 binary coding requires storing and recoding of unknown fields.
/// This simple support class handles that requirement.  A property of this type
/// is compiled into every proto2 message.
///
// -----------------------------------------------------------------------------

#if canImport(FoundationEssentials)
    public import FoundationEssentials
#else
    public import Foundation
#endif

public struct UnknownStorage: Equatable, Sendable {

    public private(set) var data = Data()

    public init() {}
}

extension UnknownStorage {

    package mutating func append(protobufData: Data) {
        data.append(protobufData)
    }

    public func traverse<V: Visitor>(visitor: inout V) throws {
        if !data.isEmpty {
            try visitor.visitUnknown(bytes: data)
        }
    }
}
