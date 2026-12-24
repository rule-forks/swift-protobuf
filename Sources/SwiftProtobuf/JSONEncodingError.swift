// Sources/SwiftProtobuf/JSONEncodingError.swift - Error constants
//
// Copyright (c) 2014 - 2016 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------
///
/// Enum constants that identify the particular error.
///
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

public enum JSONEncodingError: Swift.Error, Hashable {
    case anyTranscodeFailure
    case timestampRange
    case durationRange
    case fieldMaskConversion
    case missingFieldNames
    case missingValue
    case valueNumberNotFinite
}
