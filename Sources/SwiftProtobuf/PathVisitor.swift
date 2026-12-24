// Sources/SwiftProtobuf/PathVisitor.swift - Path visitor
//
// Copyright (c) 2014 - 2023 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.
///
/// Visitor which captures a pair of paths and their values.
///
// -----------------------------------------------------------------------------

#if FieldMaskUtilities

    #if canImport(FoundationEssentials)
        import FoundationEssentials
    #else
        import Foundation
    #endif

    internal struct FieldNameKey: Hashable {
        internal let name: Substring

        internal init(_ name: Substring) {
            self.name = name
        }

        internal static func == (lhs: FieldNameKey, rhs: FieldNameKey) -> Bool {
            lhs.name.utf8.elementsEqual(rhs.name.utf8)
        }

        internal func hash(into hasher: inout Hasher) {
            if unsafe name.utf8.withContiguousStorageIfAvailable({ bytes in
                unsafe hasher.combine(bytes: UnsafeRawBufferPointer(bytes))
            }) == nil {
                Array(name.utf8).withUnsafeBytes { bytes in
                    unsafe hasher.combine(bytes: bytes)
                }
            }
            hasher.combine(UInt8(0xFF))
        }
    }

    internal struct FieldMaskPathTree {
        internal enum Children<Key: Hashable> {
            case none
            case single(Key, Int)
            case multiple([Key: Int])

            internal var isEmpty: Bool {
                if case .none = self {
                    return true
                }
                return false
            }

            internal subscript(key: Key) -> Int? {
                get {
                    switch self {
                    case .none:
                        return nil

                    case .single(let existingKey, let index):
                        return existingKey == key ? index : nil

                    case .multiple(let dict):
                        return dict[key]
                    }
                }
                set {
                    guard let newIndex = newValue else {
                        return
                    }
                    switch self {
                    case .none:
                        self = .single(key, newIndex)

                    case .single(let existingKey, let existingIndex):
                        if existingKey == key {
                            self = .single(key, newIndex)
                        } else {
                            self = .multiple([existingKey: existingIndex, key: newIndex])
                        }

                    case .multiple(var dict):
                        self = .none
                        dict[key] = newIndex
                        self = .multiple(dict)
                    }
                }
            }
        }

        internal struct Node {
            internal var children: Children<FieldNameKey> = .none
            internal var isLeaf = false
            internal var insertionOrder = 0
        }

        internal private(set) var nodes: [Node] = [Node()]
        private var nextOrder = 0

        internal var isEmpty: Bool {
            nodes[0].children.isEmpty
        }

        internal init(
            paths: [String],
            rootHasField: (Substring) -> Bool
        ) {
            for path in paths {
                insert(path, rootHasField: rootHasField)
            }
        }

        private mutating func insert(
            _ path: String,
            rootHasField: (Substring) -> Bool
        ) {
            let firstDot = path.firstIndex(of: ".")
            let firstSegment = firstDot.map { path[..<$0] } ?? path[...]
            guard !firstSegment.isEmpty else {
                return
            }
            if let existingRootChild = nodes[0].children[FieldNameKey(firstSegment)],
                nodes[existingRootChild].isLeaf
            {
                return
            }
            guard rootHasField(firstSegment) else {
                return
            }
            if let firstDot {
                let remaining = path[path.index(after: firstDot)...]
                guard !hasEmptySegment(remaining) else {
                    return
                }
            }

            var nodeIndex = 0
            var segmentStart = path.startIndex
            while true {
                if nodes[nodeIndex].isLeaf {
                    return
                }
                let dotIndex = path[segmentStart...].firstIndex(of: ".")
                let segment = dotIndex.map { path[segmentStart..<$0] } ?? path[segmentStart...]
                let key = FieldNameKey(segment)
                if let existing = nodes[nodeIndex].children[key] {
                    nodeIndex = existing
                } else {
                    let newIndex = nodes.count
                    var newNode = Node()
                    newNode.insertionOrder = nextOrder
                    nextOrder += 1
                    nodes.append(newNode)
                    nodes[nodeIndex].children[key] = newIndex
                    nodeIndex = newIndex
                }
                guard let dotIndex else {
                    break
                }
                segmentStart = path.index(after: dotIndex)
            }
            if !nodes[nodeIndex].isLeaf {
                nodes[nodeIndex].isLeaf = true
                nodes[nodeIndex].insertionOrder = nextOrder
                nextOrder += 1
                nodes[nodeIndex].children = .none
            }
        }

        internal func child(of nodeIndex: Int, named name: String) -> Int? {
            nodes[nodeIndex].children[FieldNameKey(name[...])]
        }

        internal func child(of nodeIndex: Int, matching protoName: _NameMap.Name) -> Int? {
            switch nodes[nodeIndex].children {
            case .none:
                return nil

            case .single(let existingKey, let index):
                return unsafe existingKey.name.utf8.elementsEqual(protoName.utf8Buffer) ? index : nil

            case .multiple(let dict):
                return dict[FieldNameKey(protoName.description[...])]
            }
        }

        internal func orderedChildren(of dict: [FieldNameKey: Int]) -> [(segment: Substring, childIndex: Int)] {
            var entries: [(segment: Substring, childIndex: Int)] = []
            entries.reserveCapacity(dict.count)
            for (key, childIndex) in dict {
                entries.append((key.name, childIndex))
            }
            entries.sort { nodes[$0.childIndex].insertionOrder < nodes[$1.childIndex].insertionOrder }
            return entries
        }
    }

    private func hasEmptySegment(_ remainingPath: Substring) -> Bool {
        let utf8 = remainingPath.utf8
        guard !utf8.isEmpty else {
            return true
        }
        var prevWasDot = true
        for byte in utf8 {
            if byte == UInt8(ascii: ".") {
                if prevWasDot {
                    return true
                }
                prevWasDot = true
            } else {
                prevWasDot = false
            }
        }
        return prevWasDot
    }

    internal struct AnyBinaryFieldValue {
        internal let data: Data
        internal let binaryRemainingDepth: Int?
    }

    internal struct ExtractedPathValues {
        internal var leafValues: [Int: Any] = [:]
        internal var presentSourceNodes: Set<Int> = []
    }

    internal func extractPathValues<M: Message>(
        from source: M,
        tree: FieldMaskPathTree
    ) throws -> ExtractedPathValues {
        var extracted = ExtractedPathValues()
        if let anySource = source as? Google_Protobuf_Any {
            try extractAnyPathValues(
                from: anySource,
                nodeIndex: 0,
                tree: tree,
                into: &extracted.leafValues
            )
            return extracted
        }
        var worklist: [(message: any Message, nodeIndex: Int)] = []
        try extractSingleLevel(
            from: source,
            nodeIndex: 0,
            tree: tree,
            extracted: &extracted,
            worklist: &worklist
        )
        while let (message, nodeIndex) = worklist.popLast() {
            if let anyValue = message as? Google_Protobuf_Any {
                try extractAnyPathValues(
                    from: anyValue,
                    nodeIndex: nodeIndex,
                    tree: tree,
                    into: &extracted.leafValues
                )
            } else {
                try extractSingleLevel(
                    from: message,
                    nodeIndex: nodeIndex,
                    tree: tree,
                    extracted: &extracted,
                    worklist: &worklist
                )
            }
        }
        return extracted
    }

    private func extractSingleLevel<M: Message>(
        from message: M,
        nodeIndex: Int,
        tree: FieldMaskPathTree,
        extracted: inout ExtractedPathValues,
        worklist: inout [(message: any Message, nodeIndex: Int)]
    ) throws {
        guard let nameProviding = M.self as? any _ProtoNameProviding.Type else {
            return
        }
        var leafValues: [Int: Any] = [:]
        var presentNodes: Set<Int> = []
        var pending: [(message: any Message, nodeIndex: Int)] = []
        swap(&leafValues, &extracted.leafValues)
        swap(&presentNodes, &extracted.presentSourceNodes)
        swap(&pending, &worklist)
        var visitor = PathVisitor(
            nameMap: nameProviding._protobuf_nameMap,
            tree: tree,
            nodeIndex: nodeIndex,
            values: leafValues,
            presentSourceNodes: presentNodes,
            worklist: pending
        )
        leafValues = [:]
        presentNodes = []
        pending = []
        defer {
            extracted.leafValues = visitor.values
            extracted.presentSourceNodes = visitor.presentSourceNodes
            worklist = visitor.worklist
        }
        try message.traverse(visitor: &visitor)
    }

    struct PathVisitor: Visitor {

        private let nameMap: _NameMap

        private let tree: FieldMaskPathTree

        private let nodeIndex: Int

        private(set) var values: [Int: Any]

        private(set) var presentSourceNodes: Set<Int>

        private(set) var worklist: [(message: any Message, nodeIndex: Int)]

        internal init(
            nameMap: _NameMap,
            tree: FieldMaskPathTree,
            nodeIndex: Int = 0,
            values: [Int: Any] = [:],
            presentSourceNodes: Set<Int> = [],
            worklist: [(message: any Message, nodeIndex: Int)] = []
        ) {
            self.nameMap = nameMap
            self.tree = tree
            self.nodeIndex = nodeIndex
            self.values = values
            self.presentSourceNodes = presentSourceNodes
            self.worklist = worklist
        }

        private func childIndex(forFieldNumber fieldNumber: Int) -> Int? {
            guard let protoName = nameMap.names(for: fieldNumber)?.proto else {
                return nil
            }
            return tree.child(of: nodeIndex, matching: protoName)
        }

        private mutating func visit(_ value: Any, fieldNumber: Int) {
            guard let childIndex = childIndex(forFieldNumber: fieldNumber),
                tree.nodes[childIndex].isLeaf
            else {
                return
            }
            values[childIndex] = value
        }

        private mutating func visitMessageField<M: Message>(
            _ value: M,
            fieldNumber: Int
        ) {
            guard let childIndex = childIndex(forFieldNumber: fieldNumber) else {
                return
            }
            let childNode = tree.nodes[childIndex]
            if childNode.isLeaf {
                values[childIndex] = value
                return
            }
            guard !childNode.children.isEmpty else {
                return
            }
            presentSourceNodes.insert(childIndex)
            worklist.append((value, childIndex))
        }

        internal mutating func visitExtensionFields(
            fields: ExtensionFieldValueSet,
            start: Int,
            end: Int
        ) throws {}

        internal mutating func visitExtensionFieldsAsMessageSet(
            fields: ExtensionFieldValueSet,
            start: Int,
            end: Int
        ) throws {}

        mutating func visitUnknown(bytes: Data) throws {}

        mutating func visitSingularFloatField(value: Float, fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitSingularDoubleField(value: Double, fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitSingularInt32Field(value: Int32, fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitSingularInt64Field(value: Int64, fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitSingularUInt32Field(value: UInt32, fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitSingularUInt64Field(value: UInt64, fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitSingularSInt32Field(value: Int32, fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitSingularSInt64Field(value: Int64, fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitSingularFixed32Field(value: UInt32, fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitSingularFixed64Field(value: UInt64, fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitSingularSFixed32Field(value: Int32, fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitSingularSFixed64Field(value: Int64, fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitSingularBoolField(value: Bool, fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitSingularStringField(value: String, fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitSingularBytesField(value: Data, fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitSingularEnumField<E: Enum>(value: E, fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitSingularMessageField<M: Message>(value: M, fieldNumber: Int) throws {
            visitMessageField(value, fieldNumber: fieldNumber)
        }

        mutating func visitSingularGroupField<G: Message>(value: G, fieldNumber: Int) throws {
            visitMessageField(value, fieldNumber: fieldNumber)
        }

        mutating func visitRepeatedFloatField(value: [Float], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitRepeatedDoubleField(value: [Double], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitRepeatedInt32Field(value: [Int32], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitRepeatedInt64Field(value: [Int64], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitRepeatedUInt32Field(value: [UInt32], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitRepeatedUInt64Field(value: [UInt64], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitRepeatedSInt32Field(value: [Int32], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitRepeatedSInt64Field(value: [Int64], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitRepeatedFixed32Field(value: [UInt32], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitRepeatedFixed64Field(value: [UInt64], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitRepeatedSFixed32Field(value: [Int32], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitRepeatedSFixed64Field(value: [Int64], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitRepeatedBoolField(value: [Bool], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitRepeatedStringField(value: [String], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitRepeatedBytesField(value: [Data], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitRepeatedEnumField<E: Enum>(value: [E], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitRepeatedMessageField<M>(value: [M], fieldNumber: Int) throws where M: Message {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitRepeatedGroupField<G: Message>(value: [G], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitPackedFloatField(value: [Float], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitPackedDoubleField(value: [Double], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitPackedInt32Field(value: [Int32], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitPackedInt64Field(value: [Int64], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitPackedUInt32Field(value: [UInt32], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitPackedUInt64Field(value: [UInt64], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitPackedSInt32Field(value: [Int32], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitPackedSInt64Field(value: [Int64], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitPackedFixed32Field(value: [UInt32], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitPackedFixed64Field(value: [UInt64], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitPackedSFixed32Field(value: [Int32], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitPackedSFixed64Field(value: [Int64], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitPackedBoolField(value: [Bool], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitPackedEnumField<E: Enum>(value: [E], fieldNumber: Int) throws {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitMapField<KeyType, ValueType>(
            fieldType: _ProtobufMap<KeyType, ValueType>.Type,
            value: _ProtobufMap<KeyType, ValueType>.BaseType,
            fieldNumber: Int
        ) throws where KeyType: MapKeyType, ValueType: MapValueType {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitMapField<KeyType, ValueType>(
            fieldType: _ProtobufEnumMap<KeyType, ValueType>.Type,
            value: _ProtobufEnumMap<KeyType, ValueType>.BaseType,
            fieldNumber: Int
        ) throws where KeyType: MapKeyType, ValueType: Enum, ValueType.RawValue == Int {
            visit(value, fieldNumber: fieldNumber)
        }

        mutating func visitMapField<KeyType, ValueType>(
            fieldType: _ProtobufMessageMap<KeyType, ValueType>.Type,
            value: _ProtobufMessageMap<KeyType, ValueType>.BaseType,
            fieldNumber: Int
        ) throws where KeyType: MapKeyType, ValueType: Hashable, ValueType: Message {
            visit(value, fieldNumber: fieldNumber)
        }
    }

    private func extractAnyPathValues(
        from any: Google_Protobuf_Any,
        nodeIndex: Int,
        tree: FieldMaskPathTree,
        into result: inout [Int: Any]
    ) throws {
        if let typeURLChild = tree.child(of: nodeIndex, named: "type_url"),
            tree.nodes[typeURLChild].isLeaf,
            !any._storage._typeURL.isEmpty
        {
            result[typeURLChild] = any._storage._typeURL
        }
        if let valueChild = tree.child(of: nodeIndex, named: "value"),
            tree.nodes[valueChild].isLeaf
        {
            let data: Data
            let remainingDepth: Int?
            switch any._storage.state {
            case .binary(let binaryData):
                data = binaryData
                remainingDepth = any._storage._binaryRemainingDepth

            case .message(let msg):
                data = try msg.serializedBytes(partial: true)
                remainingDepth = nil

            case .contentJSON(let contentJSON, let options):
                data = try any._storage.serializedContentJSONBytes(
                    contentJSON: contentJSON,
                    options: options
                )
                remainingDepth = nil
            }
            if !data.isEmpty {
                result[valueChild] = AnyBinaryFieldValue(
                    data: data,
                    binaryRemainingDepth: remainingDepth
                )
            }
        }
    }

#endif
