// Sources/protoc-gen-swift/Range+Extensions.swift - Descriptor extensions
//
// Copyright (c) 2014 - 2016 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------
///
/// Extensions to `Range` that provide Swift-generation-specific
/// functionality.
///
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

import Foundation
import SwiftProtobuf
import SwiftProtobufPluginLibrary

extension Range where Bound == Int32 {

    var swiftCaseExpression: String {
        if lowerBound == upperBound - 1 {
            return "\(lowerBound)"
        }
        return "\(lowerBound)..<\(upperBound)"
    }

    func swiftBooleanExpression(variable: String) -> String {
        if lowerBound == upperBound - 1 {
            return "\(lowerBound) == \(variable)"
        }
        return "\(lowerBound) <= \(variable) && \(variable) < \(upperBound)"
    }

}

extension Array where Element == Range<Int32> {

    var swiftCaseExpression: String {
        map { $0.swiftCaseExpression }.joined(separator: ", ")
    }

    func swiftBooleanExpression(variable: String) -> String {
        map {
            "(\($0.swiftBooleanExpression(variable: variable)))"
        }.joined(separator: " || ")
    }

    func sortAndMergeContinuous() -> [Range<Int32>] {
        var ordered = self.sorted(by: { $0.lowerBound < $1.lowerBound })
        if ordered.count > 1 {
            for i in (0..<(ordered.count - 1)).reversed() {
                if ordered[i].upperBound == ordered[i + 1].lowerBound {
                    ordered[i] = ordered[i].lowerBound..<ordered[i + 1].upperBound
                    ordered.remove(at: i + 1)
                }
            }
        }
        return ordered
    }
}
