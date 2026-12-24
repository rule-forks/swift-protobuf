// Sources/SwiftProtobuf/ProtobufMap.swift - Map<> support
//
// Copyright (c) 2014 - 2016 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------
///
/// Generic type representing proto map<> fields.
///
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

public struct _ProtobufMap<KeyType: MapKeyType, ValueType: FieldType> {
}

public struct _ProtobufMessageMap<KeyType: MapKeyType, ValueType: Message & Hashable> {
}

public struct _ProtobufEnumMap<KeyType: MapKeyType, ValueType: Enum> {
}

extension _ProtobufMap {
    public typealias Key = KeyType.BaseType
    public typealias Value = ValueType.BaseType
    public typealias BaseType = [Key: Value]
}

extension _ProtobufMessageMap {
    public typealias Key = KeyType.BaseType
    public typealias Value = ValueType
    public typealias BaseType = [Key: Value]
}

extension _ProtobufEnumMap {
    public typealias Key = KeyType.BaseType
    public typealias Value = ValueType
    public typealias BaseType = [Key: Value]
}
