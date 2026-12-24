// Sources/protoc-gen-swift/Version.swift - Protoc plugin version info
//
// Copyright (c) 2014 - 2016 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------
///
/// A simple static object that provides information about the plugin.
///
// ----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

import SwiftProtobuf

struct Version {
}

extension Version {
    static let compatibilityVersion = 2

    static let copyright = "Copyright (C) 2014-2017 Apple Inc. and the project authors"
}
