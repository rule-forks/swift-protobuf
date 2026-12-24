// Sources/protoc-gen-swift/CommandLine+Extensions - Additions to CommandLine
//
// Copyright (c) 2014 - 2017 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

import Foundation
import SwiftProtobufPluginLibrary

extension CommandLine {

    static var programName: String {
        let safeArgs: [String] =
            unsafe UnsafeBufferPointer(start: unsafeArgv, count: Int(argc)).compactMap {
                unsafe $0.flatMap { unsafe String(validatingCString: $0) }
            }

        guard let base = safeArgs.first else {
            return "protoc-gen-swift"
        }
        let parts = NamingUtils.splitPath(pathname: base)
        return parts.base + parts.suffix
    }
}
