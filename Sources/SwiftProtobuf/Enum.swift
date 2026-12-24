// Sources/SwiftProtobuf/Enum.swift - Enum support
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
/// Generated enums conform to SwiftProtobuf.Enum
///
/// See ProtobufTypes and JSONTypes for extension
/// methods to support binary and JSON coding.
///
// -----------------------------------------------------------------------------

@preconcurrency
public protocol Enum: RawRepresentable, Hashable, Sendable {
    init()

    init?(rawValue: Int)

    var rawValue: Int { get }
}

extension Enum {
    public func hash(into hasher: inout Hasher) {
        hasher.combine(rawValue)
    }

    package var name: _NameMap.Name? {
        guard let nameProviding = Self.self as? any _ProtoNameProviding.Type else {
            return nil
        }
        return nameProviding._protobuf_nameMap.names(for: rawValue)?.proto
    }

    package var jsonName: _NameMap.Name? {
        guard let nameProviding = Self.self as? any _ProtoNameProviding.Type else {
            return nil
        }
        return nameProviding._protobuf_nameMap.names(for: rawValue)?.json
    }

    internal init?(forJSONName name: String) {
        guard let nameProviding = Self.self as? any _ProtoNameProviding.Type,
            let number = nameProviding._protobuf_nameMap.number(forJSONName: name)
        else {
            return nil
        }
        self.init(rawValue: number)
    }

    internal init?(forJSONName rawUTF8: UnsafeRawBufferPointer) {
        guard let nameProviding = Self.self as? any _ProtoNameProviding.Type,
            let number = unsafe nameProviding._protobuf_nameMap.number(forJSONName: rawUTF8)
        else {
            return nil
        }
        self.init(rawValue: number)
    }

    internal init?(forProtoName rawUTF8: UnsafeRawBufferPointer) {
        guard let nameProviding = Self.self as? any _ProtoNameProviding.Type,
            let number = unsafe nameProviding._protobuf_nameMap.number(forProtoName: rawUTF8)
        else {
            return nil
        }
        self.init(rawValue: number)
    }
}
