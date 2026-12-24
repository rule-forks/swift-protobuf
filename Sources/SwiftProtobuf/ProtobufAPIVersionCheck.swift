// Sources/SwiftProtobuf/ProtobufAPIVersionCheck.swift - Version checking
//
// Copyright (c) 2014 - 2016 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

public protocol ProtobufAPIVersionCheck {
    associatedtype Version: ProtobufAPIVersion_2
}
