//
// Copyright (c) 2014 - 2026 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//

// Changed by rule-forks from the original. The changes are in the history of this repository.

@preconcurrency
public protocol ExtensionField: AnyExtensionField, Hashable {
    associatedtype ValueType
    var value: ValueType { get set }
    init(protobufExtension: any AnyMessageExtension, value: ValueType)
    init?<D: Decoder>(protobufExtension: any AnyMessageExtension, decoder: inout D) throws
}
