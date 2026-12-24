// Sources/SwiftProtobufPluginLibrary/Google_Protobuf_SourceCodeInfo+Extensions.swift - SourceCodeInfo Additions
//
// Copyright (c) 2014 - 2017 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

internal import Foundation
public import SwiftProtobuf

extension Google_Protobuf_SourceCodeInfo.Location {

    public func asSourceComment(
        commentPrefix: String,
        leadingDetachedPrefix: String? = nil
    ) -> String {
        func escapeMarkup(_ text: String) -> String {
            text
        }

        func prefixLines(text: String, prefix: String) -> String {
            var result = String()
            var lines =
                text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: .newlines)
            while !lines.isEmpty && lines.last!.trimmingCharacters(in: .whitespaces).isEmpty {
                lines.removeLast()
            }
            for line in lines {
                result.append(prefix + line + "\n")
            }
            return result
        }

        var result = String()

        if let leadingDetachedPrefix {
            for detached in leadingDetachedComments {
                let comment = prefixLines(text: detached, prefix: leadingDetachedPrefix)
                if !comment.isEmpty {
                    result += comment
                    result += "\n"
                }
            }
        }

        let comments = hasLeadingComments ? leadingComments : trailingComments
        result += prefixLines(text: escapeMarkup(comments), prefix: commentPrefix)
        return result
    }
}
