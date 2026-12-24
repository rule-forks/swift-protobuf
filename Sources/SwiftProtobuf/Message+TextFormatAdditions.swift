// Sources/SwiftProtobuf/Message+TextFormatAdditions.swift - Text format primitive types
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
/// Extensions to ``Message`` to support text format encoding/decoding.
///
// -----------------------------------------------------------------------------

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

extension Message {
    public func textFormatString() -> String {
        textFormatString(options: TextFormatEncodingOptions())
    }

    public func textFormatString(
        options: TextFormatEncodingOptions
    ) -> String {
        var visitor = TextFormatEncodingVisitor(message: self, options: options)
        if let any = self as? Google_Protobuf_Any {
            any._storage.textTraverse(visitor: &visitor)
        } else {
            try! traverse(visitor: &visitor)
        }
        return visitor.result
    }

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
                        var decoder = try unsafe TextFormatDecoder(
                            messageType: Self.self,
                            utf8Pointer: baseAddress,
                            count: body.count,
                            options: options,
                            extensions: extensions
                        )
                        try decodeMessage(decoder: &decoder)
                        if !decoder.complete {
                            throw TextFormatDecodingError.trailingGarbage
                        }
                    }
                }
            }
        }
    }
}
