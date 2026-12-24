// Sources/SwiftProtobuf/TextFormatDecodingError.swift - Protobuf text format decoding errors
//
// Copyright (c) 2014 - 2017 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------
///
/// Protobuf text format decoding errors
///
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

public enum TextFormatDecodingError: Swift.Error {
    case malformedText
    case malformedNumber
    case trailingGarbage
    case truncated
    case invalidUTF8
    case schemaMismatch
    case missingFieldNames
    case unknownField
    case unrecognizedEnumValue
    case conflictingOneOf
    case internalExtensionError
    case messageDepthLimit
}
