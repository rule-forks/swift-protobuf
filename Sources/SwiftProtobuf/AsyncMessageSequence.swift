//
// Sources/SwiftProtobuf/AsyncMessageSequence.swift - Async sequence over binary delimited protobuf
//
// Copyright (c) 2023 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.
///
/// An async sequence of messages decoded from a binary delimited protobuf stream.
///
// -----------------------------------------------------------------------------

@available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *)
extension AsyncSequence where Element == UInt8 {
    @inlinable
    public func binaryProtobufDelimitedMessages<M: Message>(
        of messageType: M.Type = M.self,
        extensions: (any ExtensionMap)? = nil,
        partial: Bool = false,
        options: BinaryDecodingOptions = BinaryDecodingOptions()
    ) -> AsyncMessageSequence<Self, M> {
        AsyncMessageSequence<Self, M>(
            base: self,
            extensions: extensions,
            partial: partial,
            options: options
        )
    }
}

@available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *)
public struct AsyncMessageSequence<
    Base: AsyncSequence,
    M: Message
>: AsyncSequence where Base.Element == UInt8 {

    public typealias Element = M

    private let base: Base
    private let extensions: (any ExtensionMap)?
    private let partial: Bool
    private let options: BinaryDecodingOptions

    public init(
        base: Base,
        extensions: (any ExtensionMap)? = nil,
        partial: Bool = false,
        options: BinaryDecodingOptions = BinaryDecodingOptions()
    ) {
        self.base = base
        self.extensions = extensions
        self.partial = partial
        self.options = options
    }

    public struct AsyncIterator: AsyncIteratorProtocol {
        @usableFromInline
        var iterator: Base.AsyncIterator?
        @usableFromInline
        let extensions: (any ExtensionMap)?
        @usableFromInline
        let partial: Bool
        @usableFromInline
        let options: BinaryDecodingOptions

        init(
            iterator: Base.AsyncIterator,
            extensions: (any ExtensionMap)?,
            partial: Bool,
            options: BinaryDecodingOptions
        ) {
            self.iterator = iterator
            self.extensions = extensions
            self.partial = partial
            self.options = options
        }

        @inlinable
        @concurrent
        mutating func nextVarInt() async throws -> UInt64? {
            var messageSize: UInt64 = 0
            var shift: UInt64 = 0

            while let byte = try await iterator?.next() {
                messageSize |= UInt64(byte & 0x7f) << shift
                shift += UInt64(7)
                if shift > 35 {
                    iterator = nil
                    throw SwiftProtobufError.BinaryStreamDecoding.malformedLength()
                }
                if byte & 0x80 == 0 {
                    return messageSize
                }
            }
            if shift > 0 {
                iterator = nil
                throw BinaryDelimited.Error.truncated
            }
            return nil
        }

        @usableFromInline
        @concurrent
        mutating func readBytes(_ size: Int) async throws -> [UInt8] {
            var bytesNeeded = size
            var buffer = [UInt8]()
            let kChunkSize = 16 * 1024 * 1024
            var chunk = [UInt8](repeating: 0, count: Swift.min(bytesNeeded, kChunkSize))
            while bytesNeeded > 0 {
                var consumedBytes = 0
                let maxLength = Swift.min(bytesNeeded, chunk.count)
                while consumedBytes < maxLength {
                    guard let byte = try await iterator?.next() else {
                        throw BinaryDelimited.Error.truncated
                    }
                    chunk[consumedBytes] = byte
                    consumedBytes += 1
                }
                if consumedBytes < chunk.count {
                    buffer += chunk[0..<consumedBytes]
                } else {
                    buffer += chunk
                }
                bytesNeeded -= maxLength
            }
            return buffer
        }

        @inlinable
        @concurrent
        public mutating func next() async throws -> M? {
            do {
                guard let messageSize = try await nextVarInt() else {
                    iterator = nil
                    return nil
                }
                guard messageSize <= UInt64(0x7fff_ffff) else {
                    throw SwiftProtobufError.BinaryDecoding.tooLarge()
                }
                if messageSize == 0 {
                    return try M(
                        serializedBytes: [],
                        extensions: extensions,
                        partial: partial,
                        options: options
                    )
                }
                let buffer = try await readBytes(Int(messageSize))
                return try M(
                    serializedBytes: buffer,
                    extensions: extensions,
                    partial: partial,
                    options: options
                )
            } catch {
                iterator = nil
                throw error
            }
        }
    }

    public func makeAsyncIterator() -> AsyncMessageSequence.AsyncIterator {
        AsyncIterator(
            iterator: base.makeAsyncIterator(),
            extensions: extensions,
            partial: partial,
            options: options
        )
    }
}

@available(macOS 10.15, iOS 13.0, watchOS 6.0, tvOS 13.0, *)
extension AsyncMessageSequence: Sendable where Base: Sendable {}

@available(*, unavailable)
extension AsyncMessageSequence.AsyncIterator: Sendable {}
