// Sources/SwiftProtobuf/JSONDecodingError.swift - JSON decoding errors
//
// Copyright (c) 2014 - 2017 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------
///
/// JSON decoding errors
///
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

public enum JSONDecodingError: Swift.Error {
    case failure
    case malformedNumber
    case numberRange
    case malformedMap
    case malformedBool
    case malformedString
    case invalidUTF8
    case missingFieldNames
    case schemaMismatch
    case unrecognizedEnumValue
    case illegalNull
    case unquotedMapKey
    case leadingZero
    case truncated
    case malformedDuration
    case malformedTimestamp
    case malformedFieldMask
    case trailingGarbage
    case conflictingOneOf
    case messageDepthLimit
    case unknownField(String)
}
