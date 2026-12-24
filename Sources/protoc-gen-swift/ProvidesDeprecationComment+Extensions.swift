// Sources/protoc-gen-swift/ProvidesSourceCodeLocation+Extensions.swift
//
// Copyright (c) 2014 - 2024 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

import Foundation
import SwiftProtobufPluginLibrary

extension ProvidesSourceCodeLocation {
    func protoSourceComments(
        generatorOptions: GeneratorOptions,
        commentPrefix: String = "///",
        leadingDetachedPrefix: String? = nil
    ) -> String {
        if generatorOptions.experimentalStripNonfunctionalCodegen {
            return String()
        }
        return protoSourceComments(
            commentPrefix: commentPrefix,
            leadingDetachedPrefix: leadingDetachedPrefix
        )
    }
}
