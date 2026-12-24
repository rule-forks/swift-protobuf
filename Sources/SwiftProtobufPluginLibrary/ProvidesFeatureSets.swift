//
// Copyright (c) 2014 - 2026 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//

// Changed by rule-forks from the original. The changes are in the history of this repository.

import SwiftProtobuf

protocol ProvidesFeatureSets {
    var features: Google_Protobuf_FeatureSet { get }
    var hasFeatures: Bool { get }
}
