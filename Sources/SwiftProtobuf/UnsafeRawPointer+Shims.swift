// Sources/SwiftProtobuf/UnsafeRawPointer+Shims.swift - Shims for UnsafeRawPointer and friends
//
// Copyright (c) 2019 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.
///
/// Shims for UnsafeRawPointer and friends.
///
// -----------------------------------------------------------------------------

extension UnsafeRawPointer {
    internal subscript(_ offset: Int) -> UInt8 {
        get {
            unsafe self.load(fromByteOffset: offset, as: UInt8.self)
        }
    }
}

extension UnsafeMutableRawPointer {
    internal subscript(_ offset: Int) -> UInt8 {
        get {
            unsafe self.load(fromByteOffset: offset, as: UInt8.self)
        }
        set {
            unsafe self.storeBytes(of: newValue, toByteOffset: offset, as: UInt8.self)
        }
    }
}
