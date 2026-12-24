// Sources/SwiftProtobuf/Google_Protobuf_FieldMask+Extensions.swift - Fieldmask extensions
//
// Copyright (c) 2014 - 2016 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------
///
/// Extend the generated FieldMask message with customized JSON coding and
/// convenience methods.
///
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

private func isPrintableASCII(_ s: String) -> Bool {
    for u in s.utf8 {
        if u <= 0x20 || u >= 0x7f {
            return false
        }
    }
    return true
}

private func ProtoToJSON(name: String) -> String? {
    guard !name.isEmpty, isPrintableASCII(name) else { return nil }
    var jsonPath = String()
    var chars = name.makeIterator()
    while let c = chars.next() {
        switch c {
        case "_":
            guard let toupper = chars.next() else {
                return nil
            }
            switch toupper {
            case "a"..."z":
                jsonPath.append(String(toupper).uppercased())

            default:
                return nil
            }

        case "A"..."Z":
            return nil

        case "a"..."z", "0"..."9", ".":
            jsonPath.append(c)

        default:
            return nil
        }
    }
    return jsonPath
}

private func JSONToProto(name: String) -> String? {
    guard !name.isEmpty, isPrintableASCII(name) else { return nil }
    var path = String()
    for c in name {
        switch c {
        case "_":
            return nil

        case "A"..."Z":
            path.append(Character("_"))
            path.append(String(c).lowercased())

        case "a"..."z", "0"..."9", ".":
            path.append(c)

        default:
            return nil
        }
    }
    return path
}

private func parseJSONFieldNames(names: String) -> [String]? {
    guard !names.isEmpty else { return [] }
    var fieldNameCount = 0
    var fieldName = String()
    var split = [String]()
    for c in names {
        switch c {
        case ",":
            if fieldNameCount == 0 {
                return nil
            }
            guard let pbName = JSONToProto(name: fieldName) else {
                return nil
            }
            split.append(pbName)
            fieldName = String()
            fieldNameCount = 0

        default:
            fieldName.append(c)
            fieldNameCount += 1
        }
    }
    if fieldNameCount == 0 {
        return nil
    }
    guard let pbName = JSONToProto(name: fieldName) else {
        return nil
    }
    split.append(pbName)
    return split
}

extension Google_Protobuf_FieldMask: _CustomJSONCodable {
    mutating func decodeJSON(from decoder: inout JSONDecoder) throws {
        let s = try decoder.scanner.nextQuotedString()
        guard let names = parseJSONFieldNames(names: s) else {
            throw JSONDecodingError.malformedFieldMask
        }
        paths = names
    }

    func encodedJSONString(options: JSONEncodingOptions) throws -> String {
        var jsonPaths = [String]()
        for p in paths {
            guard let jsonPath = ProtoToJSON(name: p) else {
                throw JSONEncodingError.fieldMaskConversion
            }
            jsonPaths.append(jsonPath)
        }
        return "\"" + jsonPaths.joined(separator: ",") + "\""
    }
}

#if FieldMaskUtilities
    extension Google_Protobuf_FieldMask {
        public init(protoPaths: [String]) {
            self.init()
            paths = protoPaths
        }

        public init(protoPaths: String...) {
            self.init(protoPaths: protoPaths)
        }

        public init?(jsonPaths: String...) {
            var protoPaths = [String]()
            protoPaths.reserveCapacity(jsonPaths.count)
            for jsonPath in jsonPaths {
                guard let protoPath = JSONToProto(name: jsonPath) else {
                    return nil
                }
                protoPaths.append(protoPath)
            }
            self.init(protoPaths: protoPaths)
        }

    }

    extension Google_Protobuf_FieldMask {

        public init<M: Message & _ProtoNameProviding>(
            allFieldsOf messageType: M.Type
        ) {
            self = .with { mask in
                mask.paths = M.allProtoNames
            }
        }

        public init<M: Message & _ProtoNameProviding>(
            fieldNumbers: [Int],
            of messageType: M.Type
        ) throws {
            var paths: [String] = []
            for number in fieldNumbers {
                guard let name = M.protoName(for: number) else {
                    throw FieldMaskError.invalidFieldNumber
                }
                paths.append(name)
            }
            self = .with { mask in
                mask.paths = paths
            }
        }
    }

    private struct PathPrefixSet {

        private var nodes: [Node] = [Node()]

        init(paths: [String]) {
            for path in paths {
                insert(path)
            }
        }
    }

    private func isPath(_ path: String, strictlyUnder prefix: String) -> Bool {
        let pathUTF8 = path.utf8
        let prefixUTF8 = prefix.utf8
        var pathIdx = pathUTF8.startIndex
        var prefixIdx = prefixUTF8.startIndex
        while prefixIdx < prefixUTF8.endIndex {
            guard pathIdx < pathUTF8.endIndex else {
                return false
            }
            let pByte = prefixUTF8[prefixIdx]
            let sByte = pathUTF8[pathIdx]
            if pByte >= 0x80 || sByte >= 0x80 {
                return path.hasPrefix("\(prefix).")
            }
            if pByte != sByte {
                return false
            }
            prefixUTF8.formIndex(after: &prefixIdx)
            pathUTF8.formIndex(after: &pathIdx)
        }
        guard pathIdx < pathUTF8.endIndex else {
            return false
        }
        let dotByte = pathUTF8[pathIdx]
        if dotByte >= 0x80 {
            return path.hasPrefix("\(prefix).")
        }
        guard dotByte == UInt8(ascii: ".") else {
            return false
        }
        let nextIdx = pathUTF8.index(after: pathIdx)
        if nextIdx == pathUTF8.endIndex || pathUTF8[nextIdx] < 0x80 {
            return true
        }
        return path.hasPrefix("\(prefix).")
    }

    extension Google_Protobuf_FieldMask {

        public mutating func addPath<M: Message>(
            _ path: String,
            of messageType: M.Type
        ) throws {
            guard M.isPathValid(path) else {
                throw FieldMaskError.invalidPath
            }
            paths.append(path)
        }

        public var canonical: Google_Protobuf_FieldMask {
            var mask = Google_Protobuf_FieldMask()
            let sortedPaths = self.paths.sorted()
            for path in sortedPaths {
                if let lastPath = mask.paths.last {
                    if path != lastPath, !isPath(path, strictlyUnder: lastPath) {
                        mask.paths.append(path)
                    }
                } else {
                    mask.paths.append(path)
                }
            }
            return mask
        }

        public func union(
            _ mask: Google_Protobuf_FieldMask
        ) -> Google_Protobuf_FieldMask {
            var buffer: Set<String> = .init()
            var paths: [String] = []
            let allPaths = self.paths + mask.paths
            for path in allPaths where !buffer.contains(path) {
                buffer.insert(path)
                paths.append(path)
            }
            return .with { mask in
                mask.paths = paths
            }
        }

        public func intersect(
            _ mask: Google_Protobuf_FieldMask
        ) -> Google_Protobuf_FieldMask {
            if self.paths.isEmpty || mask.paths.isEmpty {
                return Google_Protobuf_FieldMask()
            }
            var paths: [String] = []
            var buffer = Set<String>()
            do {
                let otherTree = PathPrefixSet(paths: mask.paths)
                for path in self.paths where otherTree.covers(path) && buffer.insert(path).inserted {
                    paths.append(path)
                }
            }
            do {
                let selfTree = PathPrefixSet(paths: self.paths)
                for path in mask.paths where selfTree.covers(path) && buffer.insert(path).inserted {
                    paths.append(path)
                }
            }
            return Google_Protobuf_FieldMask(protoPaths: paths).canonical
        }

        public func subtract(
            _ mask: Google_Protobuf_FieldMask
        ) -> Google_Protobuf_FieldMask {
            if self.paths.isEmpty {
                return Google_Protobuf_FieldMask()
            }
            var paths: [String] = []
            var buffer = Set<String>()
            if mask.paths.isEmpty {
                for path in self.paths where buffer.insert(path).inserted {
                    paths.append(path)
                }
            } else {
                let otherTree = PathPrefixSet(paths: mask.paths)
                for path in self.paths where !otherTree.covers(path) && buffer.insert(path).inserted {
                    paths.append(path)
                }
            }
            return .with { mask in
                mask.paths = paths
            }
        }

        public func contains(_ path: String) -> Bool {
            for fieldMaskPath in paths {
                if fieldMaskPath == path || isPath(path, strictlyUnder: fieldMaskPath) {
                    return true
                }
            }
            return false
        }
    }

    extension Google_Protobuf_FieldMask {

        public func isValid<M: Message & _ProtoNameProviding>(
            for messageType: M.Type
        ) -> Bool {
            var cache: [PathStepKey: PathStepKind] = [:]
            return paths.allSatisfy { path in
                isFieldMaskPathValid(path[...], on: M.self, cache: &cache)
            }
        }
    }

    public enum FieldMaskError: Swift.Error {

        case invalidPath

        case invalidFieldNumber
    }

    extension Message where Self: _ProtoNameProviding {
        fileprivate static func protoName(for number: Int) -> String? {
            Self._protobuf_nameMap.names(for: number)?.proto.description
        }

        fileprivate static var allProtoNames: [String] {
            Self._protobuf_nameMap.names.map(\.description)
        }
    }

    extension PathPrefixSet {
        private struct Node {
            var children: FieldMaskPathTree.Children<Substring> = .none
            var isTerminal = false
        }

        private mutating func insert(_ path: String) {
            var nodeIndex = 0
            var segmentStart = path.startIndex
            while true {
                if nodes[nodeIndex].isTerminal {
                    return
                }
                let dot = path[segmentStart...].firstIndex(of: ".")
                let segment = dot.map { path[segmentStart..<$0] } ?? path[segmentStart...]
                if let existing = nodes[nodeIndex].children[segment] {
                    nodeIndex = existing
                } else {
                    let newIndex = nodes.count
                    nodes.append(Node())
                    nodes[nodeIndex].children[segment] = newIndex
                    nodeIndex = newIndex
                }
                guard let dot else {
                    break
                }
                segmentStart = path.index(after: dot)
            }
            if !nodes[nodeIndex].isTerminal {
                nodes[nodeIndex].isTerminal = true
                nodes[nodeIndex].children = .none
            }
        }

        func covers(_ path: String) -> Bool {
            var nodeIndex = 0
            var segmentStart = path.startIndex
            while true {
                let dot = path[segmentStart...].firstIndex(of: ".")
                let segment = dot.map { path[segmentStart..<$0] } ?? path[segmentStart...]
                guard let next = nodes[nodeIndex].children[segment] else {
                    return false
                }
                if nodes[next].isTerminal {
                    return true
                }
                guard let dot else {
                    return false
                }
                nodeIndex = next
                segmentStart = path.index(after: dot)
            }
        }
    }

#endif
