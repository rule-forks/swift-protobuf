// Sources/SwiftProtobuf/Google_Protobuf_Any+Extensions.swift - Well-known Any type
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
/// Extends the ``Google_Protobuf_Any`` type with various custom behaviors.
///
// -----------------------------------------------------------------------------

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

public let defaultAnyTypeURLPrefix: String = "type.googleapis.com"

extension Google_Protobuf_Any {
    public init(
        message: any Message,
        partial: Bool = false,
        typePrefix: String = defaultAnyTypeURLPrefix
    ) throws {
        if !partial && !message.isInitialized {
            throw BinaryEncodingError.missingRequiredFields
        }
        self.init()
        typeURL = buildTypeURL(forMessage: message, typePrefix: typePrefix)
        _storage.state = .message(message)
    }

    @_disfavoredOverload
    public init(
        textFormatString: String,
        extensions: (any ExtensionMap)? = nil
    ) throws {
        try self.init(
            textFormatString: textFormatString,
            options: TextFormatDecodingOptions(),
            extensions: extensions
        )
    }

    public init(
        textFormatString: String,
        options: TextFormatDecodingOptions = TextFormatDecodingOptions(),
        extensions: (any ExtensionMap)? = nil
    ) throws {
        self.init()
        if !textFormatString.isEmpty {
            if let data = textFormatString.data(using: String.Encoding.utf8) {
                try unsafe data.withUnsafeBytes { (body: UnsafeRawBufferPointer) in
                    if let baseAddress = body.baseAddress, body.count > 0 {
                        var textDecoder = try unsafe TextFormatDecoder(
                            messageType: Google_Protobuf_Any.self,
                            utf8Pointer: baseAddress,
                            count: body.count,
                            options: options,
                            extensions: extensions
                        )
                        try decodeTextFormat(decoder: &textDecoder)
                        if !textDecoder.complete {
                            throw TextFormatDecodingError.trailingGarbage
                        }
                    }
                }
            }
        }
    }

    public func isA<M: Message>(_ type: M.Type) -> Bool {
        _storage.isA(type)
    }

    public func hash(into hasher: inout Hasher) {
        _storage.hash(into: &hasher)
    }
}

extension Google_Protobuf_Any {
    internal func textTraverse(visitor: inout TextFormatEncodingVisitor) {
        _storage.textTraverse(visitor: &visitor)
        try! unknownFields.traverse(visitor: &visitor)
    }

    internal mutating func recordDecodedBinaryDepthBudget(_ budget: Int) {
        guard unsafe _storage !== AnyMessageStorage.defaultInstance else { return }
        _uniqueStorage().recordDecodedBinaryDepthBudget(budget)
    }
}

extension Google_Protobuf_Any {
    internal mutating func decodeTextFormat(
        decoder: inout TextFormatDecoder
    ) throws {
        let remainingBudget = decoder.scanner.recursionBudget
        var sawStandardField = false
        var sawExpandedField = false
        var typeURL = ""
        var value = Data()
        while let field = try decoder.nextAnyField() {
            switch field {
            case .anyURL(let url):
                guard !sawStandardField && !sawExpandedField else {
                    throw SwiftProtobufError.TextFormatDecoding.duplicateSingularField()
                }
                sawExpandedField = true
                try _uniqueStorage().decodeTextFormat(typeURL: url, decoder: &decoder)

            case .fieldNumber(1):
                guard !sawExpandedField else {
                    throw SwiftProtobufError.TextFormatDecoding.duplicateSingularField()
                }
                sawStandardField = true
                try decoder.decodeSingularStringField(value: &typeURL)

            case .fieldNumber(2):
                guard !sawExpandedField else {
                    throw SwiftProtobufError.TextFormatDecoding.duplicateSingularField()
                }
                sawStandardField = true
                try decoder.decodeSingularBytesField(value: &value)

            case .fieldNumber:
                preconditionFailure("Unexpected field number on google.protobuf.Any")
            }
        }
        if !sawExpandedField {
            self.typeURL = typeURL
            self.value = value
            recordDecodedBinaryDepthBudget(remainingBudget)
        }
    }
}

extension Google_Protobuf_Any: _CustomJSONCodable {
    internal func encodedJSONString(options: JSONEncodingOptions) throws -> String {
        try _storage.encodedJSONString(options: options)
    }

    internal mutating func decodeJSON(from decoder: inout JSONDecoder) throws {
        try _uniqueStorage().decodeJSON(from: &decoder)
    }
}
