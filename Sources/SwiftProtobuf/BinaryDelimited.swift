// Sources/SwiftProtobuf/BinaryDelimited.swift - Delimited support
//
// Copyright (c) 2014 - 2017 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.
///
/// Helpers to read/write message with a length prefix.
///
// -----------------------------------------------------------------------------

#if !os(WASI) && BinaryDelimitedStreams
    public import Foundation
#endif

public enum BinaryDelimited {
    public enum Error: Swift.Error {
        case unknownStreamError

        case truncated
    }

    #if !os(WASI) && BinaryDelimitedStreams
        public static func serialize(
            message: any Message,
            to stream: OutputStream,
            partial: Bool = false
        ) throws {
            let serialized: [UInt8] = try message.serializedBytes(partial: partial)
            let totalSize = Varint.encodedSize(of: UInt64(serialized.count)) + serialized.count
            var bytes: [UInt8] = Array(repeating: 0, count: totalSize)
            bytes.withUnsafeMutableBytes { (body: UnsafeMutableRawBufferPointer) in
                var encoder = unsafe BinaryEncoder(forWritingInto: body)
                encoder.putBytesValue(value: serialized)
            }

            var totalWritten: Int = 0
            var writeError = false
            bytes.withUnsafeBytes { (body: UnsafeRawBufferPointer) in
                if let baseAddress = body.baseAddress, body.count > 0 {
                    let pointer = unsafe baseAddress.assumingMemoryBound(to: UInt8.self)
                    while totalWritten < totalSize {
                        let written = unsafe stream.write(
                            pointer.advanced(by: totalWritten),
                            maxLength: totalSize - totalWritten
                        )
                        if written <= 0 {
                            writeError = (written == -1)
                            break
                        }
                        totalWritten += written
                    }
                }
            }

            if totalWritten != totalSize {
                if writeError {
                    if let streamError = stream.streamError {
                        throw streamError
                    }
                    throw BinaryDelimited.Error.unknownStreamError
                }
                throw BinaryDelimited.Error.truncated
            }
        }

        public static func parse<M: Message>(
            messageType: M.Type,
            from stream: InputStream,
            extensions: (any ExtensionMap)? = nil,
            partial: Bool = false,
            options: BinaryDecodingOptions = BinaryDecodingOptions()
        ) throws -> M {
            var message = M()
            try merge(
                into: &message,
                from: stream,
                extensions: extensions,
                partial: partial,
                options: options
            )
            return message
        }

        public static func merge<M: Message>(
            into message: inout M,
            from stream: InputStream,
            extensions: (any ExtensionMap)? = nil,
            partial: Bool = false,
            options: BinaryDecodingOptions = BinaryDecodingOptions()
        ) throws {
            let unsignedLength = try decodeVarint(stream)
            if unsignedLength == 0 {
                if !partial && !message.isInitialized {
                    throw BinaryDecodingError.missingRequiredFields
                }
                return
            }
            guard unsignedLength <= 0x7fff_ffff else {
                throw BinaryDecodingError.malformedProtobuf
            }
            let length = Int(unsignedLength)

            var data = [UInt8]()
            let kChunkSize = 16 * 1024 * 1024
            var chunk = [UInt8](repeating: 0, count: min(length, kChunkSize))
            var bytesNeeded = length
            while bytesNeeded > 0 {
                let maxLength = min(bytesNeeded, chunk.count)
                var bytesRead: Int = 0
                chunk.withUnsafeMutableBytes { (body: UnsafeMutableRawBufferPointer) in
                    if let baseAddress = body.baseAddress, body.count > 0 {
                        let pointer = unsafe baseAddress.assumingMemoryBound(to: UInt8.self)
                        bytesRead = unsafe stream.read(pointer, maxLength: maxLength)
                    }
                }
                if bytesRead == -1 {
                    if let streamError = stream.streamError {
                        throw streamError
                    }
                    throw BinaryDelimited.Error.unknownStreamError
                }
                if bytesRead == 0 {
                    throw BinaryDelimited.Error.truncated
                }
                if bytesRead < chunk.count {
                    data += chunk[0..<bytesRead]
                } else {
                    data += chunk
                }
                bytesNeeded -= bytesRead
            }

            try message.merge(
                serializedBytes: data,
                extensions: extensions,
                partial: partial,
                options: options
            )
        }
    #endif
}

#if !os(WASI) && BinaryDelimitedStreams
    internal func decodeVarint(_ stream: InputStream) throws -> UInt64 {

        let readBuffer = UnsafeMutablePointer<UInt8>.allocate(capacity: 1)
        defer { unsafe readBuffer.deallocate() }

        func nextByte() throws -> UInt8? {
            let bytesRead = unsafe stream.read(readBuffer, maxLength: 1)
            switch bytesRead {
            case 1:
                return unsafe readBuffer[0]

            case 0:
                return nil

            default:
                precondition(bytesRead == -1)
                if let streamError = stream.streamError {
                    throw streamError
                }
                throw BinaryDelimited.Error.unknownStreamError
            }
        }

        var value: UInt64 = 0
        var shift: UInt64 = 0
        while true {
            guard let c = try nextByte() else {
                if shift == 0 {
                    throw SwiftProtobufError.BinaryStreamDecoding.noBytesAvailable()
                }
                throw BinaryDelimited.Error.truncated
            }
            value |= UInt64(c & 0x7f) << shift
            if c & 0x80 == 0 {
                return value
            }
            shift += 7
            if shift > 63 {
                throw BinaryDecodingError.malformedProtobuf
            }
        }
    }
#endif
