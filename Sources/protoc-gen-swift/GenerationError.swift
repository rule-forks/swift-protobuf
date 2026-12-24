// Sources/protoc-gen-swift/GenerationError.swift - Generation errors
//
// Copyright (c) 2014 - 2017 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

enum GenerationError: Swift.Error, CustomStringConvertible {
    case unknownParameter(name: String)
    case invalidParameterValue(name: String, value: String)
    case wrappedError(message: String, error: any Swift.Error)
    case message(message: String)
}

extension GenerationError {

    var description: String {
        switch self {
        case .unknownParameter(let name):
            return "Unknown generation parameter '\(name)'"

        case .invalidParameterValue(let name, let value):
            return "Unknown value for generation parameter '\(name)': '\(value)'"

        case .wrappedError(let message, let error):
            return "\(message): \(error)"

        case .message(let message):
            return message
        }
    }
}
