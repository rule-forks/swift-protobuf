// Sources/SwiftProtobuf/CustomJSONCodable.swift - Custom JSON support for WKTs
//
// Copyright (c) 2014 - 2017 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------
///
/// Custom protocol for the WKTs to support their custom JSON encodings.
///
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

internal protocol _CustomJSONCodable {
    func encodedJSONString(options: JSONEncodingOptions) throws -> String
    mutating func decodeJSON(from: inout JSONDecoder) throws

    static func decodedFromJSONNull() throws -> Self?
}

extension _CustomJSONCodable {
    internal static func decodedFromJSONNull() -> Self? {
        nil
    }
}
