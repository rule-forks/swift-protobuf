// Sources/SwiftProtobuf/Message+BinaryAdditions_Data.swift - Per-type binary coding
//
// Copyright (c) 2022 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.
///
/// Extensions to ``Message`` to provide binary coding and decoding using ``Foundation/Data``.
///
// -----------------------------------------------------------------------------

#if canImport(FoundationEssentials)
    public import FoundationEssentials
#else
    public import Foundation
#endif

extension Message {
    #if !REMOVE_DEPRECATED_APIS
        @inlinable
        @available(*, deprecated, renamed: "init(serializedBytes:extensions:partial:options:)")
        public init(
            serializedData data: Data,
            extensions: (any ExtensionMap)? = nil,
            partial: Bool = false,
            options: BinaryDecodingOptions = BinaryDecodingOptions()
        ) throws {
            self.init()
            try merge(serializedBytes: data, extensions: extensions, partial: partial, options: options)
        }

        @inlinable
        @_disfavoredOverload
        @available(*, deprecated, renamed: "init(serializedBytes:extensions:partial:options:)")
        public init<Bytes: ContiguousBytes>(
            contiguousBytes bytes: Bytes,
            extensions: (any ExtensionMap)? = nil,
            partial: Bool = false,
            options: BinaryDecodingOptions = BinaryDecodingOptions()
        ) throws {
            self.init()
            try merge(serializedBytes: bytes, extensions: extensions, partial: partial, options: options)
        }

        @inlinable
        @_disfavoredOverload
        @available(
            *,
            deprecated,
            message: "Please conform your Bytes type to `SwiftProtobufContiguousBytes` instead of `Foundation.ContiguousBytes`."
        )
        public init<Bytes: ContiguousBytes>(
            serializedBytes bytes: Bytes,
            extensions: (any ExtensionMap)? = nil,
            partial: Bool = false,
            options: BinaryDecodingOptions = BinaryDecodingOptions()
        ) throws {
            self.init()
            try merge(serializedBytes: bytes, extensions: extensions, partial: partial, options: options)
        }

        @inlinable
        @_disfavoredOverload
        @available(*, deprecated, renamed: "merge(serializedBytes:extensions:partial:options:)")
        public mutating func merge<Bytes: ContiguousBytes>(
            contiguousBytes bytes: Bytes,
            extensions: (any ExtensionMap)? = nil,
            partial: Bool = false,
            options: BinaryDecodingOptions = BinaryDecodingOptions()
        ) throws {
            try unsafe bytes.withUnsafeBytes { (body: UnsafeRawBufferPointer) in
                try unsafe _merge(rawBuffer: body, extensions: extensions, partial: partial, options: options)
            }
        }

        @inlinable
        @_disfavoredOverload
        @available(
            *,
            deprecated,
            message: "Please conform your Bytes type to `SwiftProtobufContiguousBytes` instead of `Foundation.ContiguousBytes`."
        )
        public mutating func merge<Bytes: ContiguousBytes>(
            serializedBytes bytes: Bytes,
            extensions: (any ExtensionMap)? = nil,
            partial: Bool = false,
            options: BinaryDecodingOptions = BinaryDecodingOptions()
        ) throws {
            try unsafe bytes.withUnsafeBytes { (body: UnsafeRawBufferPointer) in
                try unsafe _merge(rawBuffer: body, extensions: extensions, partial: partial, options: options)
            }
        }
    #endif

    @inlinable
    public mutating func merge(
        serializedData data: Data,
        extensions: (any ExtensionMap)? = nil,
        partial: Bool = false,
        options: BinaryDecodingOptions = BinaryDecodingOptions()
    ) throws {
        try merge(serializedBytes: data, extensions: extensions, partial: partial, options: options)
    }

    public func serializedData(partial: Bool = false) throws -> Data {
        try serializedBytes(partial: partial, options: BinaryEncodingOptions())
    }

    public func serializedData(
        partial: Bool = false,
        options: BinaryEncodingOptions = BinaryEncodingOptions()
    ) throws -> Data {
        try serializedBytes(partial: partial, options: options)
    }
}
