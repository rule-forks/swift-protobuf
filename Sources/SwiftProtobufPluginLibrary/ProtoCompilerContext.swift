// Sources/SwiftProtobufPluginLibrary/ProtoCompilerContext.swift
//
// Copyright (c) 2014 - 2023 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------
///
/// This provides some basic interface about the protocol buffer compiler
/// being used to generate.
///
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

import Foundation

public protocol ProtoCompilerContext {
    var version: Google_Protobuf_Compiler_Version? { get }
}
