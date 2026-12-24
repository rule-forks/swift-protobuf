// Sources/SwiftProtobufPluginLibrary/ProvidesSourceCodeLocation.swift - SourceCodeInfo.Location provider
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

public protocol ProvidesSourceCodeLocation {
    var sourceCodeInfoLocation: Google_Protobuf_SourceCodeInfo.Location? { get }
}

extension ProvidesSourceCodeLocation where Self: ProvidesLocationPath {
    public var sourceCodeInfoLocation: Google_Protobuf_SourceCodeInfo.Location? {
        var path = IndexPath()
        getLocationPath(path: &path)
        return file.sourceCodeInfoLocation(path: path)
    }
}

extension ProvidesSourceCodeLocation {
    public func protoSourceComments(
        commentPrefix: String = "///",
        leadingDetachedPrefix: String? = nil
    ) -> String {
        guard let loc = sourceCodeInfoLocation else { return String() }
        return loc.asSourceComment(
            commentPrefix: commentPrefix,
            leadingDetachedPrefix: leadingDetachedPrefix
        )
    }
}
