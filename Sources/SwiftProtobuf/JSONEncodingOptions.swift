// Sources/SwiftProtobuf/JSONEncodingOptions.swift - JSON encoding options
//
// Copyright (c) 2014 - 2018 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------
///
/// JSON encoding options
///
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

public struct JSONEncodingOptions: Sendable {

    public var alwaysPrintInt64sAsNumbers: Bool = false

    public var alwaysPrintEnumsAsInts: Bool = false

    public var preserveProtoFieldNames: Bool = false

    public var useDeterministicOrdering: Bool = false

    internal var recursionBudget: Int = 100

    public init() {}
}
