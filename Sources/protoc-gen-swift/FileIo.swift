//
// Copyright (c) 2014 - 2026 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//

// Changed by rule-forks from the original. The changes are in the history of this repository.

import Foundation

class Stderr {
}

func readFileData(filename: String) throws -> Data {
    let url = URL(fileURLWithPath: filename)
    return try Data(contentsOf: url)
}

extension Stderr {
    static func print(_ s: String) {
        let out = "\(CommandLine.programName): \(s)\n"
        if let data = out.data(using: .utf8) {
            FileHandle.standardError.write(data)
        }
    }
}
