// Sources/SwiftProtobuf/PathDecoder.swift - Path decoder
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
/// Decoder which sets value of a field by its path.
///
// -----------------------------------------------------------------------------

#if FieldMaskUtilities

    #if canImport(FoundationEssentials)
        import FoundationEssentials
    #else
        import Foundation
    #endif

    public enum PathDecodingError: Swift.Error {

        case typeMismatch

        case pathNotFound
    }

    extension Message {
        static func number(for field: Substring) -> Int? {
            guard let type = Self.self as? any _ProtoNameProviding.Type else {
                return nil
            }
            let nameMap = type._protobuf_nameMap
            let number: Int?
            if let lookedUp = unsafe field.utf8.withContiguousStorageIfAvailable({ bytes in
                unsafe nameMap.number(forProtoName: UnsafeRawBufferPointer(bytes))
            }) {
                number = lookedUp
            } else {
                number = Array(field.utf8).withUnsafeBytes { bytes in
                    unsafe nameMap.number(forProtoName: bytes)
                }
            }
            guard let number,
                let names = nameMap.names(for: number),
                unsafe field.utf8.elementsEqual(names.proto.utf8Buffer)
            else {
                return nil
            }
            return number
        }
    }

    internal struct PathStepKey: Hashable {
        internal let typeID: ObjectIdentifier
        internal let fieldName: FieldNameKey
    }

    internal enum PathStepKind {
        case notFound
        case leaf
        case singularMessage(any Message.Type)
    }

    internal func isFieldMaskPathValid(
        _ path: Substring,
        on rootType: any Message.Type,
        cache: inout [PathStepKey: PathStepKind]
    ) -> Bool {
        var currentType: any Message.Type = rootType
        var segmentStart = path.startIndex
        while true {
            let dot = path[segmentStart...].firstIndex(of: ".")
            let segment = dot.map { path[segmentStart..<$0] } ?? path[segmentStart...]
            guard !segment.isEmpty else {
                return false
            }
            guard let dot else {
                return currentType.hasField(named: segment)
            }
            let kind = cachedProbeFieldStep(on: currentType, segment: segment, cache: &cache)
            guard case .singularMessage(let nextType) = kind else {
                return false
            }
            currentType = nextType
            segmentStart = path.index(after: dot)
        }
    }

    private func cachedProbeFieldStep(
        on messageType: any Message.Type,
        segment: Substring,
        cache: inout [PathStepKey: PathStepKind]
    ) -> PathStepKind {
        let key = PathStepKey(typeID: ObjectIdentifier(messageType), fieldName: FieldNameKey(segment))
        if let cached = cache[key] {
            return cached
        }
        let kind = messageType.probeFieldStep(segment: segment)
        if case .notFound = kind {
            return .notFound
        }
        cache[key] = kind
        return kind
    }

    private func hasAnyValidPath(
        at rootNodeIndex: Int,
        on rootType: any Message.Type,
        tree: FieldMaskPathTree,
        cache: inout [PathStepKey: PathStepKind]
    ) -> Bool {
        var stack: [(nodeIndex: Int, messageType: any Message.Type)] = [(rootNodeIndex, rootType)]
        while let (nodeIndex, messageType) = stack.popLast() {
            switch tree.nodes[nodeIndex].children {
            case .none:
                break

            case .single(let key, let childIndex):
                let segment = key.name
                if tree.nodes[childIndex].isLeaf {
                    if messageType.hasField(named: segment) {
                        return true
                    }
                } else if case .singularMessage(let childType) = cachedProbeFieldStep(
                    on: messageType,
                    segment: segment,
                    cache: &cache
                ) {
                    stack.append((childIndex, childType))
                }

            case .multiple(let dict):
                for (key, childIndex) in dict {
                    let segment = key.name
                    if tree.nodes[childIndex].isLeaf {
                        if messageType.hasField(named: segment) {
                            return true
                        }
                    } else if case .singularMessage(let childType) = cachedProbeFieldStep(
                        on: messageType,
                        segment: segment,
                        cache: &cache
                    ) {
                        stack.append((childIndex, childType))
                    }
                }
            }
        }
        return false
    }

    private struct PathFieldDecoder: Decoder {
        internal enum Operation {
            case probeKind
            case extractSubmessage(createIfMissing: Bool)
            case writebackSubmessage(any Message)
            case setLeaf(value: Any?, mergeOption: Google_Protobuf_FieldMask.MergeOptions)
        }

        internal enum StepOutcome {
            case notFoundOrNotMessage
            case leaf
            case singularMessage(any Message.Type)
            case absentInBoth(any Message.Type)
            case extractedSubmessage(any Message, createdInDst: Bool)
        }

        private let fieldNumber: Int
        private var number: Int?
        private let operation: Operation

        internal private(set) var stepOutcome: StepOutcome = .notFoundOrNotMessage
        internal private(set) var didDecodeField = false

        internal private(set) var pendingOneofClearFieldNumber: Int?

        internal init(
            fieldNumber: Int,
            operation: Operation
        ) {
            self.fieldNumber = fieldNumber
            self.number = fieldNumber
            self.operation = operation
        }

        private mutating func setValue<V>(_ value: inout V, defaultValue: @autoclosure () -> V) throws {
            switch operation {
            case .probeKind:
                stepOutcome = .leaf

            case .extractSubmessage:
                stepOutcome = .notFoundOrNotMessage

            case .writebackSubmessage:
                throw PathDecodingError.typeMismatch

            case .setLeaf(let leafValue, _):
                didDecodeField = true
                if leafValue == nil {
                    value = defaultValue()
                    return
                }
                guard let castedValue = leafValue as? V else {
                    throw PathDecodingError.typeMismatch
                }
                value = castedValue
            }
        }

        private mutating func setOptionalValue<V>(_ value: inout V?) throws {
            switch operation {
            case .probeKind:
                stepOutcome = .leaf

            case .extractSubmessage:
                stepOutcome = .notFoundOrNotMessage

            case .writebackSubmessage:
                throw PathDecodingError.typeMismatch

            case .setLeaf(let leafValue, _):
                didDecodeField = true
                guard let leafValue else {
                    if value != nil {
                        value = nil
                    } else {
                        pendingOneofClearFieldNumber = fieldNumber
                    }
                    return
                }
                guard let castedValue = leafValue as? V else {
                    throw PathDecodingError.typeMismatch
                }
                value = castedValue
            }
        }

        private mutating func setRepeatedValue<V>(_ value: inout [V]) throws {
            switch operation {
            case .probeKind:
                stepOutcome = .leaf

            case .extractSubmessage:
                stepOutcome = .notFoundOrNotMessage

            case .writebackSubmessage:
                throw PathDecodingError.typeMismatch

            case .setLeaf(let leafValue, let mergeOption):
                didDecodeField = true
                var castedValue: [V] = []
                if let leafValue {
                    guard let v = leafValue as? [V] else {
                        throw PathDecodingError.typeMismatch
                    }
                    castedValue = v
                }
                if mergeOption.replaceRepeatedFields {
                    value = castedValue
                } else {
                    value.append(contentsOf: castedValue)
                }
            }
        }

        private mutating func setMapValue<K, V>(
            _ value: inout [K: V]
        ) throws {
            switch operation {
            case .probeKind:
                stepOutcome = .leaf

            case .extractSubmessage:
                stepOutcome = .notFoundOrNotMessage

            case .writebackSubmessage:
                throw PathDecodingError.typeMismatch

            case .setLeaf(let leafValue, let mergeOption):
                didDecodeField = true
                var castedValue: [K: V] = [:]
                if let leafValue {
                    guard let v = leafValue as? [K: V] else {
                        throw PathDecodingError.typeMismatch
                    }
                    castedValue = v
                }
                if mergeOption.replaceRepeatedFields {
                    value = castedValue
                } else {
                    value.merge(castedValue) { _, new in
                        new
                    }
                }
            }
        }

        private mutating func setMessageValue<M: Message>(
            _ value: inout M?
        ) throws {
            switch operation {
            case .probeKind:
                stepOutcome = .singularMessage(M.self)

            case .extractSubmessage(let createIfMissing):
                if let existing = value {
                    value = nil
                    stepOutcome = .extractedSubmessage(existing, createdInDst: false)
                } else if createIfMissing {
                    stepOutcome = .extractedSubmessage(M(), createdInDst: true)
                } else {
                    stepOutcome = .absentInBoth(M.self)
                }

            case .writebackSubmessage(let child):
                guard let typed = child as? M else {
                    throw PathDecodingError.typeMismatch
                }
                value = typed

            case .setLeaf(let leafValue, let mergeOption):
                didDecodeField = true
                guard let sourceValue = leafValue else {
                    if mergeOption.replaceMessageFields, value != nil {
                        value = nil
                        pendingOneofClearFieldNumber = fieldNumber
                    }
                    return
                }
                guard let src = sourceValue as? M else {
                    throw PathDecodingError.typeMismatch
                }
                if mergeOption.replaceMessageFields {
                    value = src
                    return
                }
                guard var dst = value else {
                    value = src
                    return
                }
                value = nil
                try mergeMessage(src, into: &dst)
                value = dst
            }
        }

        mutating func handleConflictingOneOf() throws {}

        mutating func nextFieldNumber() throws -> Int? {
            defer { number = nil }
            return number
        }

        mutating func decodeSingularFloatField(value: inout Float) throws {
            try setValue(&value, defaultValue: .init())
        }

        mutating func decodeSingularFloatField(value: inout Float?) throws {
            try setOptionalValue(&value)
        }

        mutating func decodeRepeatedFloatField(value: inout [Float]) throws {
            try setRepeatedValue(&value)
        }

        mutating func decodeSingularDoubleField(value: inout Double) throws {
            try setValue(&value, defaultValue: .init())
        }

        mutating func decodeSingularDoubleField(value: inout Double?) throws {
            try setOptionalValue(&value)
        }

        mutating func decodeRepeatedDoubleField(value: inout [Double]) throws {
            try setRepeatedValue(&value)
        }

        mutating func decodeSingularInt32Field(value: inout Int32) throws {
            try setValue(&value, defaultValue: .init())
        }

        mutating func decodeSingularInt32Field(value: inout Int32?) throws {
            try setOptionalValue(&value)
        }

        mutating func decodeRepeatedInt32Field(value: inout [Int32]) throws {
            try setRepeatedValue(&value)
        }

        mutating func decodeSingularInt64Field(value: inout Int64) throws {
            try setValue(&value, defaultValue: .init())
        }

        mutating func decodeSingularInt64Field(value: inout Int64?) throws {
            try setOptionalValue(&value)
        }

        mutating func decodeRepeatedInt64Field(value: inout [Int64]) throws {
            try setRepeatedValue(&value)
        }

        mutating func decodeSingularUInt32Field(value: inout UInt32) throws {
            try setValue(&value, defaultValue: .init())
        }

        mutating func decodeSingularUInt32Field(value: inout UInt32?) throws {
            try setOptionalValue(&value)
        }

        mutating func decodeRepeatedUInt32Field(value: inout [UInt32]) throws {
            try setRepeatedValue(&value)
        }

        mutating func decodeSingularUInt64Field(value: inout UInt64) throws {
            try setValue(&value, defaultValue: .init())
        }

        mutating func decodeSingularUInt64Field(value: inout UInt64?) throws {
            try setOptionalValue(&value)
        }

        mutating func decodeRepeatedUInt64Field(value: inout [UInt64]) throws {
            try setRepeatedValue(&value)
        }

        mutating func decodeSingularSInt32Field(value: inout Int32) throws {
            try setValue(&value, defaultValue: .init())
        }

        mutating func decodeSingularSInt32Field(value: inout Int32?) throws {
            try setOptionalValue(&value)
        }

        mutating func decodeRepeatedSInt32Field(value: inout [Int32]) throws {
            try setRepeatedValue(&value)
        }

        mutating func decodeSingularSInt64Field(value: inout Int64) throws {
            try setValue(&value, defaultValue: .init())
        }

        mutating func decodeSingularSInt64Field(value: inout Int64?) throws {
            try setOptionalValue(&value)
        }

        mutating func decodeRepeatedSInt64Field(value: inout [Int64]) throws {
            try setRepeatedValue(&value)
        }

        mutating func decodeSingularFixed32Field(value: inout UInt32) throws {
            try setValue(&value, defaultValue: .init())
        }

        mutating func decodeSingularFixed32Field(value: inout UInt32?) throws {
            try setOptionalValue(&value)
        }

        mutating func decodeRepeatedFixed32Field(value: inout [UInt32]) throws {
            try setRepeatedValue(&value)
        }

        mutating func decodeSingularFixed64Field(value: inout UInt64) throws {
            try setValue(&value, defaultValue: .init())
        }

        mutating func decodeSingularFixed64Field(value: inout UInt64?) throws {
            try setOptionalValue(&value)
        }

        mutating func decodeRepeatedFixed64Field(value: inout [UInt64]) throws {
            try setRepeatedValue(&value)
        }

        mutating func decodeSingularSFixed32Field(value: inout Int32) throws {
            try setValue(&value, defaultValue: .init())
        }

        mutating func decodeSingularSFixed32Field(value: inout Int32?) throws {
            try setOptionalValue(&value)
        }

        mutating func decodeRepeatedSFixed32Field(value: inout [Int32]) throws {
            try setRepeatedValue(&value)
        }

        mutating func decodeSingularSFixed64Field(value: inout Int64) throws {
            try setValue(&value, defaultValue: .init())
        }

        mutating func decodeSingularSFixed64Field(value: inout Int64?) throws {
            try setOptionalValue(&value)
        }

        mutating func decodeRepeatedSFixed64Field(value: inout [Int64]) throws {
            try setRepeatedValue(&value)
        }

        mutating func decodeSingularBoolField(value: inout Bool) throws {
            try setValue(&value, defaultValue: .init())
        }

        mutating func decodeSingularBoolField(value: inout Bool?) throws {
            try setOptionalValue(&value)
        }

        mutating func decodeRepeatedBoolField(value: inout [Bool]) throws {
            try setRepeatedValue(&value)
        }

        mutating func decodeSingularStringField(value: inout String) throws {
            try setValue(&value, defaultValue: .init())
        }

        mutating func decodeSingularStringField(value: inout String?) throws {
            try setOptionalValue(&value)
        }

        mutating func decodeRepeatedStringField(value: inout [String]) throws {
            try setRepeatedValue(&value)
        }

        mutating func decodeSingularBytesField(value: inout Data) throws {
            try setValue(&value, defaultValue: .init())
        }

        mutating func decodeSingularBytesField(value: inout Data?) throws {
            try setOptionalValue(&value)
        }

        mutating func decodeRepeatedBytesField(value: inout [Data]) throws {
            try setRepeatedValue(&value)
        }

        mutating func decodeSingularEnumField<E>(
            value: inout E
        ) throws where E: Enum, E.RawValue == Int {
            try setValue(&value, defaultValue: .init())
        }

        mutating func decodeSingularEnumField<E>(
            value: inout E?
        ) throws where E: Enum, E.RawValue == Int {
            try setOptionalValue(&value)
        }

        mutating func decodeRepeatedEnumField<E>(
            value: inout [E]
        ) throws where E: Enum, E.RawValue == Int {
            try setRepeatedValue(&value)
        }

        mutating func decodeSingularMessageField<M>(
            value: inout M?
        ) throws where M: Message {
            try setMessageValue(&value)
        }

        mutating func decodeRepeatedMessageField<M>(
            value: inout [M]
        ) throws where M: Message {
            try setRepeatedValue(&value)
        }

        mutating func decodeSingularGroupField<G>(
            value: inout G?
        ) throws where G: Message {
            try setMessageValue(&value)
        }

        mutating func decodeRepeatedGroupField<G>(
            value: inout [G]
        ) throws where G: Message {
            try setRepeatedValue(&value)
        }

        mutating func decodeMapField<KeyType, ValueType>(
            fieldType: _ProtobufMap<KeyType, ValueType>.Type,
            value: inout _ProtobufMap<KeyType, ValueType>.BaseType
        ) throws where KeyType: MapKeyType, ValueType: MapValueType {
            try setMapValue(&value)
        }

        mutating func decodeMapField<KeyType, ValueType>(
            fieldType: _ProtobufEnumMap<KeyType, ValueType>.Type,
            value: inout _ProtobufEnumMap<KeyType, ValueType>.BaseType
        ) throws where KeyType: MapKeyType, ValueType: Enum, ValueType.RawValue == Int {
            try setMapValue(&value)
        }

        mutating func decodeMapField<KeyType, ValueType>(
            fieldType: _ProtobufMessageMap<KeyType, ValueType>.Type,
            value: inout _ProtobufMessageMap<KeyType, ValueType>.BaseType
        ) throws where KeyType: MapKeyType, ValueType: Hashable, ValueType: Message {
            try setMapValue(&value)
        }

        mutating func decodeExtensionField(
            values: inout ExtensionFieldValueSet,
            messageType: any Message.Type,
            fieldNumber: Int
        ) throws {
            switch operation {
            case .probeKind, .extractSubmessage:
                stepOutcome = .notFoundOrNotMessage

            case .writebackSubmessage, .setLeaf:
                preconditionFailure(
                    "Internal Error: PathFieldDecoder should never decode an extension field"
                )
            }
        }
    }

    private enum ExtractSubmessageResult {
        case notFoundOrNotMessage
        case absentInBoth(any Message.Type)
        case extracted(fieldNumber: Int, child: any Message, createdInDst: Bool)
    }

    private struct ApplyTreeFrame {
        var message: any Message
        let nodeIndex: Int
        let remainingChildren: [(segment: Substring, childIndex: Int)]
        var nextChildIndex: Int
        let activeFieldNumber: Int
        let activeChildCreatedInDst: Bool
        var appliedAnyValidPath: Bool
    }

    internal func applyFieldMaskTree<M: Message>(
        _ tree: FieldMaskPathTree,
        extracted: ExtractedPathValues,
        mergeOption: Google_Protobuf_FieldMask.MergeOptions,
        into root: inout M
    ) throws {
        var validationCache: [PathStepKey: PathStepKind] = [:]
        var stack: [ApplyTreeFrame] = []
        var createdAncestorCount = 0

        var currentMessage: any Message = root
        root = M()
        var currentNodeIndex = 0
        var currentSingleChild: (segment: Substring, childIndex: Int)?
        var currentMultipleChildren: [(segment: Substring, childIndex: Int)] = []
        var currentPos = 0
        var currentApplied = false
        var loadedChildren = false

        while true {
            if !loadedChildren {
                loadedChildren = true
                if var dstAny = currentMessage as? Google_Protobuf_Any {
                    currentMessage = Google_Protobuf_Empty()
                    let node = tree.nodes[currentNodeIndex]
                    if let valueChild = node.children[FieldNameKey("value")],
                        tree.nodes[valueChild].isLeaf
                    {
                        try setAnySubPath(
                            path: "value",
                            value: extracted.leafValues[valueChild],
                            into: &dstAny
                        )
                        currentApplied = true
                    }
                    if let typeURLChild = node.children[FieldNameKey("type_url")],
                        tree.nodes[typeURLChild].isLeaf
                    {
                        try setAnySubPath(
                            path: "type_url",
                            value: extracted.leafValues[typeURLChild],
                            into: &dstAny
                        )
                        currentApplied = true
                    }
                    currentMessage = dstAny
                    currentSingleChild = nil
                    currentMultipleChildren = []
                    currentPos = 0
                } else {
                    switch tree.nodes[currentNodeIndex].children {
                    case .none:
                        currentSingleChild = nil
                        currentMultipleChildren = []
                        currentPos = 0

                    case .single(let key, let childIndex):
                        currentSingleChild = (key.name, childIndex)
                        currentMultipleChildren = []
                        currentPos = 0

                    case .multiple(let dict):
                        currentSingleChild = nil
                        currentMultipleChildren = tree.orderedChildren(of: dict)
                        currentPos = 0
                    }
                }
            }

            var descended = false
            while true {
                let segment: Substring
                let childIndex: Int
                if let single = currentSingleChild {
                    segment = single.segment
                    childIndex = single.childIndex
                    currentSingleChild = nil
                } else if currentPos < currentMultipleChildren.count {
                    let entry = currentMultipleChildren[currentPos]
                    segment = entry.segment
                    childIndex = entry.childIndex
                    currentPos += 1
                } else {
                    break
                }

                if tree.nodes[childIndex].isLeaf {
                    if try currentMessage.applyLeafField(
                        segment: segment,
                        value: extracted.leafValues[childIndex],
                        mergeOption: mergeOption
                    ) {
                        currentApplied = true
                    }
                } else {
                    let createIfMissing = extracted.presentSourceNodes.contains(childIndex)
                    let extractResult = try currentMessage.extractSubmessageField(
                        segment: segment,
                        createIfMissing: createIfMissing
                    )
                    switch extractResult {
                    case .notFoundOrNotMessage:
                        continue

                    case .absentInBoth(let childType):
                        if createdAncestorCount > 0,
                            !currentApplied,
                            hasAnyValidPath(
                                at: childIndex,
                                on: childType,
                                tree: tree,
                                cache: &validationCache
                            )
                        {
                            currentApplied = true
                        }
                        continue

                    case .extracted(let fieldNumber, let childMessage, let createdInDst):
                        let hasMoreSiblings = currentPos < currentMultipleChildren.count
                        stack.append(
                            ApplyTreeFrame(
                                message: currentMessage,
                                nodeIndex: currentNodeIndex,
                                remainingChildren: hasMoreSiblings ? currentMultipleChildren : [],
                                nextChildIndex: hasMoreSiblings ? currentPos : 0,
                                activeFieldNumber: fieldNumber,
                                activeChildCreatedInDst: createdInDst,
                                appliedAnyValidPath: currentApplied
                            )
                        )
                        if createdInDst {
                            createdAncestorCount += 1
                        }
                        currentMessage = childMessage
                        currentNodeIndex = childIndex
                        currentSingleChild = nil
                        currentMultipleChildren = []
                        currentPos = 0
                        currentApplied = false
                        loadedChildren = false
                        descended = true
                    }
                    if descended {
                        break
                    }
                }
            }

            if descended {
                continue
            }

            guard var parent = stack.popLast() else {
                root = cast(currentMessage)
                return
            }
            if parent.activeChildCreatedInDst {
                createdAncestorCount -= 1
                if currentApplied {
                    try parent.message.writebackSubmessageField(
                        fieldNumber: parent.activeFieldNumber,
                        child: currentMessage
                    )
                    parent.appliedAnyValidPath = true
                }
            } else {
                try parent.message.writebackSubmessageField(
                    fieldNumber: parent.activeFieldNumber,
                    child: currentMessage
                )
                if currentApplied {
                    parent.appliedAnyValidPath = true
                }
            }
            currentMessage = parent.message
            currentNodeIndex = parent.nodeIndex
            currentSingleChild = nil
            currentMultipleChildren = parent.remainingChildren
            currentPos = parent.nextChildIndex
            currentApplied = parent.appliedAnyValidPath
            loadedChildren = true
        }
    }

    extension Message {
        fileprivate static func hasField(named segment: Substring) -> Bool {
            if Self.self == Google_Protobuf_Any.self {
                return segment == "type_url" || segment == "value"
            }
            return Self.number(for: segment) != nil
        }

        fileprivate static func probeFieldStep(segment: Substring) -> PathStepKind {
            if Self.self == Google_Protobuf_Any.self {
                return (segment == "type_url" || segment == "value") ? .leaf : .notFound
            }
            guard let fieldNumber = Self.number(for: segment) else {
                return .notFound
            }
            var probeMessage = Self()
            var decoder = PathFieldDecoder(fieldNumber: fieldNumber, operation: .probeKind)
            do {
                try probeMessage.decodeMessage(decoder: &decoder)
            } catch {
                return .notFound
            }
            switch decoder.stepOutcome {
            case .leaf:
                return .leaf

            case .singularMessage(let childType):
                return .singularMessage(childType)

            case .notFoundOrNotMessage, .absentInBoth, .extractedSubmessage:
                return .notFound
            }
        }

        fileprivate mutating func applyLeafField(
            segment: Substring,
            value: Any?,
            mergeOption: Google_Protobuf_FieldMask.MergeOptions
        ) throws -> Bool {
            guard let fieldNumber = Self.number(for: segment) else {
                return false
            }
            var decoder = PathFieldDecoder(
                fieldNumber: fieldNumber,
                operation: .setLeaf(value: value, mergeOption: mergeOption)
            )
            try decodeMessage(decoder: &decoder)
            if let fieldToClear = decoder.pendingOneofClearFieldNumber {
                try clearFieldIfPresent(fieldNumber: fieldToClear)
            }
            return decoder.didDecodeField
        }

        fileprivate mutating func extractSubmessageField(
            segment: Substring,
            createIfMissing: Bool
        ) throws -> ExtractSubmessageResult {
            guard let fieldNumber = Self.number(for: segment) else {
                return .notFoundOrNotMessage
            }
            var decoder = PathFieldDecoder(
                fieldNumber: fieldNumber,
                operation: .extractSubmessage(createIfMissing: createIfMissing)
            )
            try decodeMessage(decoder: &decoder)
            switch decoder.stepOutcome {
            case .absentInBoth(let childType):
                return .absentInBoth(childType)

            case .extractedSubmessage(let child, let createdInDst):
                return .extracted(fieldNumber: fieldNumber, child: child, createdInDst: createdInDst)

            case .notFoundOrNotMessage, .leaf, .singularMessage:
                return .notFoundOrNotMessage
            }
        }

        fileprivate mutating func writebackSubmessageField(
            fieldNumber: Int,
            child: any Message
        ) throws {
            var decoder = PathFieldDecoder(
                fieldNumber: fieldNumber,
                operation: .writebackSubmessage(child)
            )
            try decodeMessage(decoder: &decoder)
        }

        fileprivate mutating func writebackExtensionField(
            fieldNumber: Int,
            child: any Message
        ) throws {
            if let extType = Self.self as? any ExtensibleMessage.Type {
                try extType.writebackExtensionField(
                    fieldNumber: fieldNumber,
                    child: child,
                    into: &self
                )
            }
        }

        fileprivate mutating func mergeSingleLevel(
            from src: any Message,
            pendingChildren: inout [PendingChildMerge]
        ) throws {
            guard let typedSrc = src as? Self else {
                throw PathDecodingError.typeMismatch
            }
            try mergeSingleLevel(fromTyped: typedSrc, pendingChildren: &pendingChildren)
        }

        fileprivate mutating func mergeSingleLevel(
            fromTyped typedSrc: Self,
            pendingChildren: inout [PendingChildMerge]
        ) throws {
            var visitor = MessageMergeVisitor()
            try typedSrc.traverse(visitor: &visitor)
            if !visitor.fields.isEmpty {
                var pending: [PendingChildMerge] = []
                swap(&pending, &pendingChildren)
                var decoder = MessageMergeDecoder(fields: visitor.fields, pendingMerges: pending)
                pending = []
                defer {
                    pendingChildren = decoder.pendingMerges
                }
                try decodeMessage(decoder: &decoder)
            }
            if let extType = Self.self as? any ExtensibleMessage.Type {
                try extType.mergeExtensionsSingleLevel(
                    from: typedSrc,
                    into: &self,
                    pendingChildren: &pendingChildren
                )
            }
            if !typedSrc.unknownFields.data.isEmpty {
                self.unknownFields.append(protobufData: typedSrc.unknownFields.data)
            }
        }

        fileprivate mutating func clearFieldIfPresent(fieldNumber: Int) throws {
            var checker = MessageFieldPresenceVisitor(targetFieldNumber: fieldNumber)
            do {
                try traverse(visitor: &checker)
            } catch is MessageFieldFound {
                var visitor = MessageMergeVisitor(excludingFieldNumber: fieldNumber)
                try traverse(visitor: &visitor)
                var rebuilt = Self()
                if !visitor.fields.isEmpty {
                    var decoder = MessageMergeDecoder(fields: visitor.fields)
                    try rebuilt.decodeMessage(decoder: &decoder)
                }
                if let srcExt = self as? any ExtensibleMessage,
                    !srcExt._protobuf_extensionFieldValues.isEmpty,
                    var dstExt = rebuilt as? any ExtensibleMessage
                {
                    dstExt._protobuf_extensionFieldValues = srcExt._protobuf_extensionFieldValues
                    if let updated = dstExt as? Self {
                        rebuilt = updated
                    }
                }
                rebuilt.unknownFields = self.unknownFields
                self = rebuilt
            }
        }
    }

    extension ExtensibleMessage {
        fileprivate static func mergeExtensionsSingleLevel<M: Message>(
            from src: M,
            into dst: inout M,
            pendingChildren: inout [PendingChildMerge]
        ) throws {
            let typedSrc: Self = cast(src)
            guard !typedSrc._protobuf_extensionFieldValues.isEmpty else {
                return
            }
            var typedDst: Self = cast(dst)
            dst = M()
            try typedDst._protobuf_extensionFieldValues.mergeSingleLevel(
                from: typedSrc._protobuf_extensionFieldValues,
                pendingMerges: &pendingChildren
            )
            dst = cast(typedDst)
        }

        fileprivate static func writebackExtensionField<M: Message>(
            fieldNumber: Int,
            child: any Message,
            into dst: inout M
        ) throws {
            var typedDst: Self = cast(dst)
            dst = M()
            var writer = PathFieldDecoder(
                fieldNumber: fieldNumber,
                operation: .writebackSubmessage(child)
            )
            try typedDst._protobuf_extensionFieldValues.modify(index: fieldNumber) { slot in
                try slot?.decodeExtensionField(decoder: &writer)
            }
            dst = cast(typedDst)
        }
    }

    private func cast<M: Message>(_ message: any Message) -> M {
        guard let typed = message as? M else {
            preconditionFailure("a message of type \(type(of: message)) stands where \(M.self) belongs")
        }
        return typed
    }

    private struct MessageFieldFound: Swift.Error {}

    private struct NonEmptyFieldFound: Swift.Error {}

    internal struct PendingChildMerge {
        internal let fieldNumber: Int
        internal let isExtension: Bool
        internal let src: any Message
        internal let dst: any Message
    }

    private struct MergeMessageFrame {
        var dst: any Message
        var remainingChildren: [PendingChildMerge]
        var activeFieldNumber: Int
        var activeIsExtension: Bool
    }

    private func mergeMessage<M: Message>(_ src: M, into dst: inout M) throws {
        if M.self == Google_Protobuf_Any.self {
            var dstAny: Google_Protobuf_Any = cast(dst)
            dst = M()
            try mergeAny(cast(src), into: &dstAny)
            dst = cast(dstAny)
            return
        }
        var pendingChildren: [PendingChildMerge] = []
        try dst.mergeSingleLevel(fromTyped: src, pendingChildren: &pendingChildren)
        if pendingChildren.isEmpty {
            return
        }

        var stack: [MergeMessageFrame] = []
        var currentSrc: any Message
        var currentDst: any Message
        do {
            let firstChild = pendingChildren.removeLast()
            let rootDst: any Message = dst
            dst = M()
            stack.append(
                MergeMessageFrame(
                    dst: rootDst,
                    remainingChildren: pendingChildren,
                    activeFieldNumber: firstChild.fieldNumber,
                    activeIsExtension: firstChild.isExtension
                )
            )
            pendingChildren = []
            currentSrc = firstChild.src
            currentDst = firstChild.dst
        }

        while true {
            if let srcAny = currentSrc as? Google_Protobuf_Any {
                var dstAny: Google_Protobuf_Any = cast(currentDst)
                currentDst = Google_Protobuf_Empty()
                try mergeAny(srcAny, into: &dstAny)
                currentDst = dstAny
            } else {
                try currentDst.mergeSingleLevel(
                    from: currentSrc,
                    pendingChildren: &pendingChildren
                )
            }

            if let nextChild = pendingChildren.popLast() {
                stack.append(
                    MergeMessageFrame(
                        dst: currentDst,
                        remainingChildren: pendingChildren,
                        activeFieldNumber: nextChild.fieldNumber,
                        activeIsExtension: nextChild.isExtension
                    )
                )
                pendingChildren = []
                currentSrc = nextChild.src
                currentDst = nextChild.dst
                continue
            }

            while !stack.isEmpty {
                let topIndex = stack.count - 1
                let fieldNumber = stack[topIndex].activeFieldNumber
                let isExtension = stack[topIndex].activeIsExtension
                if isExtension {
                    try stack[topIndex].dst.writebackExtensionField(
                        fieldNumber: fieldNumber,
                        child: currentDst
                    )
                } else {
                    try stack[topIndex].dst.writebackSubmessageField(
                        fieldNumber: fieldNumber,
                        child: currentDst
                    )
                }
                if let nextChild = stack[topIndex].remainingChildren.popLast() {
                    stack[topIndex].activeFieldNumber = nextChild.fieldNumber
                    stack[topIndex].activeIsExtension = nextChild.isExtension
                    currentSrc = nextChild.src
                    currentDst = nextChild.dst
                    break
                }
                currentDst = stack.removeLast().dst
            }
            if stack.isEmpty {
                dst = cast(currentDst)
                return
            }
        }
    }

    private func mergeAny(_ src: Google_Protobuf_Any, into dst: inout Google_Protobuf_Any) throws {
        if dst._storage !== src._storage {
            let srcTypeURL = src._storage._typeURL
            switch src._storage.state {
            case .binary(let srcData):
                if !srcData.isEmpty {
                    let storage = dst._uniqueStorage()
                    if !srcTypeURL.isEmpty {
                        storage._typeURL = srcTypeURL
                    }
                    storage.state = .binary(srcData)
                    storage._binaryRemainingDepth = src._storage._binaryRemainingDepth
                } else if !srcTypeURL.isEmpty {
                    try materializeTypeURLChangeOnly(newTypeURL: srcTypeURL, into: &dst)
                }

            case .message(let srcMsg):
                if try hasSerializedContent(srcMsg) {
                    if !srcTypeURL.isEmpty {
                        let storage = dst._uniqueStorage()
                        storage._typeURL = srcTypeURL
                        storage.state = .message(srcMsg)
                    } else if dst._storage._typeURL.isEmpty {
                        dst._uniqueStorage().state = .message(srcMsg)
                    } else {
                        let srcBytes: Data = try srcMsg.serializedBytes(partial: true)
                        dst._uniqueStorage().state = .binary(srcBytes)
                    }
                } else if !srcTypeURL.isEmpty {
                    try materializeTypeURLChangeOnly(newTypeURL: srcTypeURL, into: &dst)
                }

            case .contentJSON(let srcJSON, let srcOpts):
                let dstHasEmptyValue: Bool
                switch dst._storage.state {
                case .binary(let dstData):
                    dstHasEmptyValue = dstData.isEmpty

                case .message(let dstMsg):
                    dstHasEmptyValue = !(try hasSerializedContent(dstMsg))

                case .contentJSON:
                    dstHasEmptyValue = false
                }
                if dstHasEmptyValue && !srcTypeURL.isEmpty {
                    let storage = dst._uniqueStorage()
                    storage._typeURL = srcTypeURL
                    storage.state = .contentJSON(srcJSON, srcOpts)
                } else {
                    let srcBytes = try src._storage.serializedContentJSONBytes(
                        contentJSON: srcJSON,
                        options: srcOpts
                    )
                    if !srcBytes.isEmpty {
                        let storage = dst._uniqueStorage()
                        if !srcTypeURL.isEmpty {
                            storage._typeURL = srcTypeURL
                            storage.state = .contentJSON(srcJSON, srcOpts)
                        } else {
                            storage.state = .binary(srcBytes)
                        }
                    } else if !srcTypeURL.isEmpty {
                        try materializeTypeURLChangeOnly(newTypeURL: srcTypeURL, into: &dst)
                    }
                }
            }
        }
        if !src.unknownFields.data.isEmpty {
            dst.unknownFields.append(protobufData: src.unknownFields.data)
        }
    }

    private func setAnySubPath(
        path: Substring,
        value: Any?,
        into dst: inout Google_Protobuf_Any
    ) throws {
        switch path {
        case "type_url":
            let newTypeURL: String
            if let value {
                guard let stringValue = value as? String else {
                    throw PathDecodingError.typeMismatch
                }
                newTypeURL = stringValue
            } else {
                newTypeURL = ""
            }
            try materializeTypeURLChangeOnly(newTypeURL: newTypeURL, into: &dst)

        case "value":
            let newData: Data
            let newRemainingDepth: Int?
            if let value {
                if let wrapped = value as? AnyBinaryFieldValue {
                    newData = wrapped.data
                    newRemainingDepth = wrapped.binaryRemainingDepth
                } else if let rawData = value as? Data {
                    newData = rawData
                    newRemainingDepth = nil
                } else {
                    throw PathDecodingError.typeMismatch
                }
            } else {
                newData = Data()
                newRemainingDepth = nil
            }
            if case .binary(let existing) = dst._storage.state,
                existing == newData,
                dst._storage._binaryRemainingDepth == newRemainingDepth
            {
                return
            }
            let storage = dst._uniqueStorage()
            storage.state = .binary(newData)
            storage._binaryRemainingDepth = newRemainingDepth

        default:
            throw PathDecodingError.pathNotFound
        }
    }

    private func materializeTypeURLChangeOnly(
        newTypeURL: String,
        into dst: inout Google_Protobuf_Any
    ) throws {
        guard dst._storage._typeURL != newTypeURL else {
            return
        }
        switch dst._storage.state {
        case .binary:
            dst._uniqueStorage()._typeURL = newTypeURL

        case .message(let dstMsg):
            let dstBytes: Data = try dstMsg.serializedBytes(partial: true)
            let storage = dst._uniqueStorage()
            storage._typeURL = newTypeURL
            storage.state = .binary(dstBytes)

        case .contentJSON(let dstJSON, let dstOpts):
            let dstBytes = try dst._storage.serializedContentJSONBytes(
                contentJSON: dstJSON,
                options: dstOpts
            )
            let storage = dst._uniqueStorage()
            storage._typeURL = newTypeURL
            storage.state = .binary(dstBytes)
        }
    }

    private func hasSerializedContent(_ message: any Message) throws -> Bool {
        var current: any Message = message
        while let any = current as? Google_Protobuf_Any {
            if !any._storage._typeURL.isEmpty || !any.unknownFields.data.isEmpty {
                return true
            }
            switch any._storage.state {
            case .binary(let data):
                return !data.isEmpty

            case .message(let inner):
                current = inner

            case .contentJSON(let contentJSON, let options):
                return try
                    !(any._storage.serializedContentJSONBytes(
                        contentJSON: contentJSON,
                        options: options
                    ).isEmpty)
            }
        }
        var visitor = NonEmptyCheckVisitor()
        do {
            try current.traverse(visitor: &visitor)
            return false
        } catch is NonEmptyFieldFound {
            return true
        }
    }

    private struct NonEmptyCheckVisitor: Visitor {
        internal mutating func visitSingularDoubleField(value: Double, fieldNumber: Int) throws {
            throw NonEmptyFieldFound()
        }
        internal mutating func visitSingularInt64Field(value: Int64, fieldNumber: Int) throws {
            throw NonEmptyFieldFound()
        }
        internal mutating func visitSingularUInt64Field(value: UInt64, fieldNumber: Int) throws {
            throw NonEmptyFieldFound()
        }
        internal mutating func visitSingularBoolField(value: Bool, fieldNumber: Int) throws {
            throw NonEmptyFieldFound()
        }
        internal mutating func visitSingularStringField(value: String, fieldNumber: Int) throws {
            throw NonEmptyFieldFound()
        }
        internal mutating func visitSingularBytesField(value: Data, fieldNumber: Int) throws {
            throw NonEmptyFieldFound()
        }
        internal mutating func visitSingularEnumField<E: Enum>(value: E, fieldNumber: Int) throws {
            throw NonEmptyFieldFound()
        }
        internal mutating func visitSingularMessageField<M: Message>(value: M, fieldNumber: Int) throws {
            throw NonEmptyFieldFound()
        }
        internal mutating func visitMapField<KeyType, ValueType: MapValueType>(
            fieldType: _ProtobufMap<KeyType, ValueType>.Type,
            value: _ProtobufMap<KeyType, ValueType>.BaseType,
            fieldNumber: Int
        ) throws {
            if !value.isEmpty {
                throw NonEmptyFieldFound()
            }
        }
        internal mutating func visitMapField<KeyType, ValueType>(
            fieldType: _ProtobufEnumMap<KeyType, ValueType>.Type,
            value: _ProtobufEnumMap<KeyType, ValueType>.BaseType,
            fieldNumber: Int
        ) throws where ValueType.RawValue == Int {
            if !value.isEmpty {
                throw NonEmptyFieldFound()
            }
        }
        internal mutating func visitMapField<KeyType, ValueType>(
            fieldType: _ProtobufMessageMap<KeyType, ValueType>.Type,
            value: _ProtobufMessageMap<KeyType, ValueType>.BaseType,
            fieldNumber: Int
        ) throws {
            if !value.isEmpty {
                throw NonEmptyFieldFound()
            }
        }
        internal mutating func visitUnknown(bytes: Data) throws {
            if !bytes.isEmpty {
                throw NonEmptyFieldFound()
            }
        }
    }

    private struct MessageFieldPresenceVisitor: Visitor {
        private let targetFieldNumber: Int

        internal init(targetFieldNumber: Int) {
            self.targetFieldNumber = targetFieldNumber
        }

        private func check(_ fieldNumber: Int) throws {
            if fieldNumber == targetFieldNumber {
                throw MessageFieldFound()
            }
        }

        internal mutating func visitSingularDoubleField(value: Double, fieldNumber: Int) throws {
            try check(fieldNumber)
        }
        internal mutating func visitSingularInt64Field(value: Int64, fieldNumber: Int) throws {
            try check(fieldNumber)
        }
        internal mutating func visitSingularUInt64Field(value: UInt64, fieldNumber: Int) throws {
            try check(fieldNumber)
        }
        internal mutating func visitSingularBoolField(value: Bool, fieldNumber: Int) throws {
            try check(fieldNumber)
        }
        internal mutating func visitSingularStringField(value: String, fieldNumber: Int) throws {
            try check(fieldNumber)
        }
        internal mutating func visitSingularBytesField(value: Data, fieldNumber: Int) throws {
            try check(fieldNumber)
        }
        internal mutating func visitSingularEnumField<E: Enum>(value: E, fieldNumber: Int) throws {
            try check(fieldNumber)
        }
        internal mutating func visitSingularMessageField<M: Message>(value: M, fieldNumber: Int) throws {
            try check(fieldNumber)
        }

        internal mutating func visitRepeatedFloatField(value: [Float], fieldNumber: Int) throws {}
        internal mutating func visitRepeatedDoubleField(value: [Double], fieldNumber: Int) throws {}
        internal mutating func visitRepeatedInt32Field(value: [Int32], fieldNumber: Int) throws {}
        internal mutating func visitRepeatedInt64Field(value: [Int64], fieldNumber: Int) throws {}
        internal mutating func visitRepeatedUInt32Field(value: [UInt32], fieldNumber: Int) throws {}
        internal mutating func visitRepeatedUInt64Field(value: [UInt64], fieldNumber: Int) throws {}
        internal mutating func visitRepeatedSInt32Field(value: [Int32], fieldNumber: Int) throws {}
        internal mutating func visitRepeatedSInt64Field(value: [Int64], fieldNumber: Int) throws {}
        internal mutating func visitRepeatedFixed32Field(value: [UInt32], fieldNumber: Int) throws {}
        internal mutating func visitRepeatedFixed64Field(value: [UInt64], fieldNumber: Int) throws {}
        internal mutating func visitRepeatedSFixed32Field(value: [Int32], fieldNumber: Int) throws {}
        internal mutating func visitRepeatedSFixed64Field(value: [Int64], fieldNumber: Int) throws {}
        internal mutating func visitRepeatedBoolField(value: [Bool], fieldNumber: Int) throws {}
        internal mutating func visitRepeatedStringField(value: [String], fieldNumber: Int) throws {}
        internal mutating func visitRepeatedBytesField(value: [Data], fieldNumber: Int) throws {}
        internal mutating func visitRepeatedEnumField<E: Enum>(value: [E], fieldNumber: Int) throws {}
        internal mutating func visitRepeatedMessageField<M: Message>(value: [M], fieldNumber: Int) throws {}
        internal mutating func visitRepeatedGroupField<G: Message>(value: [G], fieldNumber: Int) throws {}

        internal mutating func visitMapField<KeyType, ValueType: MapValueType>(
            fieldType: _ProtobufMap<KeyType, ValueType>.Type,
            value: _ProtobufMap<KeyType, ValueType>.BaseType,
            fieldNumber: Int
        ) throws {}
        internal mutating func visitMapField<KeyType, ValueType>(
            fieldType: _ProtobufEnumMap<KeyType, ValueType>.Type,
            value: _ProtobufEnumMap<KeyType, ValueType>.BaseType,
            fieldNumber: Int
        ) throws where ValueType.RawValue == Int {}
        internal mutating func visitMapField<KeyType, ValueType>(
            fieldType: _ProtobufMessageMap<KeyType, ValueType>.Type,
            value: _ProtobufMessageMap<KeyType, ValueType>.BaseType,
            fieldNumber: Int
        ) throws {}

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
        internal mutating func visitUnknown(bytes: Data) throws {}
    }

    internal struct MessageMergeVisitor: Visitor {
        internal private(set) var fields: [(fieldNumber: Int, value: Any)] = []
        private let excludingFieldNumber: Int?

        internal init(excludingFieldNumber: Int? = nil) {
            self.excludingFieldNumber = excludingFieldNumber
        }

        private mutating func record(_ value: Any, fieldNumber: Int) {
            if fieldNumber != excludingFieldNumber {
                fields.append((fieldNumber, value))
            }
        }

        internal mutating func visitSingularFloatField(value: Float, fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitSingularDoubleField(value: Double, fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitSingularInt32Field(value: Int32, fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitSingularInt64Field(value: Int64, fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitSingularUInt32Field(value: UInt32, fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitSingularUInt64Field(value: UInt64, fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitSingularSInt32Field(value: Int32, fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitSingularSInt64Field(value: Int64, fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitSingularFixed32Field(value: UInt32, fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitSingularFixed64Field(value: UInt64, fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitSingularSFixed32Field(value: Int32, fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitSingularSFixed64Field(value: Int64, fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitSingularBoolField(value: Bool, fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitSingularStringField(value: String, fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitSingularBytesField(value: Data, fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitSingularEnumField<E: Enum>(value: E, fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitSingularMessageField<M: Message>(value: M, fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitSingularGroupField<G: Message>(value: G, fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }

        internal mutating func visitRepeatedFloatField(value: [Float], fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitRepeatedDoubleField(value: [Double], fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitRepeatedInt32Field(value: [Int32], fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitRepeatedInt64Field(value: [Int64], fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitRepeatedUInt32Field(value: [UInt32], fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitRepeatedUInt64Field(value: [UInt64], fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitRepeatedSInt32Field(value: [Int32], fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitRepeatedSInt64Field(value: [Int64], fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitRepeatedFixed32Field(value: [UInt32], fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitRepeatedFixed64Field(value: [UInt64], fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitRepeatedSFixed32Field(value: [Int32], fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitRepeatedSFixed64Field(value: [Int64], fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitRepeatedBoolField(value: [Bool], fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitRepeatedStringField(value: [String], fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitRepeatedBytesField(value: [Data], fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitRepeatedEnumField<E: Enum>(value: [E], fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitRepeatedMessageField<M: Message>(value: [M], fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitRepeatedGroupField<G: Message>(value: [G], fieldNumber: Int) throws {
            record(value, fieldNumber: fieldNumber)
        }

        internal mutating func visitMapField<KeyType, ValueType: MapValueType>(
            fieldType: _ProtobufMap<KeyType, ValueType>.Type,
            value: _ProtobufMap<KeyType, ValueType>.BaseType,
            fieldNumber: Int
        ) throws {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitMapField<KeyType, ValueType>(
            fieldType: _ProtobufEnumMap<KeyType, ValueType>.Type,
            value: _ProtobufEnumMap<KeyType, ValueType>.BaseType,
            fieldNumber: Int
        ) throws where ValueType.RawValue == Int {
            record(value, fieldNumber: fieldNumber)
        }
        internal mutating func visitMapField<KeyType, ValueType>(
            fieldType: _ProtobufMessageMap<KeyType, ValueType>.Type,
            value: _ProtobufMessageMap<KeyType, ValueType>.BaseType,
            fieldNumber: Int
        ) throws {
            record(value, fieldNumber: fieldNumber)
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
        internal mutating func visitUnknown(bytes: Data) throws {}
    }

    internal struct MessageMergeDecoder: Decoder {
        private let fields: [(fieldNumber: Int, value: Any)]
        private let isExtension: Bool
        private var index = 0
        private var currentFieldNumber = 0
        private var currentValue: Any?
        internal private(set) var pendingMerges: [PendingChildMerge]

        internal init(
            fields: [(fieldNumber: Int, value: Any)],
            isExtension: Bool = false,
            pendingMerges: [PendingChildMerge] = []
        ) {
            self.fields = fields
            self.isExtension = isExtension
            self.pendingMerges = pendingMerges
        }

        private func setSingular<V>(_ value: inout V) throws {
            guard let casted = currentValue as? V else {
                throw PathDecodingError.typeMismatch
            }
            value = casted
        }

        private func setSingularOptional<V>(_ value: inout V?) throws {
            guard let casted = currentValue as? V else {
                throw PathDecodingError.typeMismatch
            }
            value = casted
        }

        private func appendRepeated<V>(_ value: inout [V]) throws {
            guard let casted = currentValue as? [V] else {
                throw PathDecodingError.typeMismatch
            }
            value.append(contentsOf: casted)
        }

        private func mergeMap<K, V>(_ value: inout [K: V]) throws {
            guard let casted = currentValue as? [K: V] else {
                throw PathDecodingError.typeMismatch
            }
            value.merge(casted) { _, new in
                new
            }
        }

        private mutating func mergeSingularMessage<M: Message>(_ value: inout M?) throws {
            guard let src = currentValue as? M else {
                throw PathDecodingError.typeMismatch
            }
            if let dst = value {
                value = nil
                pendingMerges.append(
                    PendingChildMerge(
                        fieldNumber: currentFieldNumber,
                        isExtension: isExtension,
                        src: src,
                        dst: dst
                    )
                )
            } else {
                value = src
            }
        }

        internal mutating func handleConflictingOneOf() throws {}

        internal mutating func nextFieldNumber() throws -> Int? {
            guard index < fields.count else {
                currentValue = nil
                return nil
            }
            let field = fields[index]
            index += 1
            currentFieldNumber = field.fieldNumber
            currentValue = field.value
            return field.fieldNumber
        }

        internal mutating func decodeSingularFloatField(value: inout Float) throws {
            try setSingular(&value)
        }
        internal mutating func decodeSingularFloatField(value: inout Float?) throws {
            try setSingularOptional(&value)
        }
        internal mutating func decodeRepeatedFloatField(value: inout [Float]) throws {
            try appendRepeated(&value)
        }

        internal mutating func decodeSingularDoubleField(value: inout Double) throws {
            try setSingular(&value)
        }
        internal mutating func decodeSingularDoubleField(value: inout Double?) throws {
            try setSingularOptional(&value)
        }
        internal mutating func decodeRepeatedDoubleField(value: inout [Double]) throws {
            try appendRepeated(&value)
        }

        internal mutating func decodeSingularInt32Field(value: inout Int32) throws {
            try setSingular(&value)
        }
        internal mutating func decodeSingularInt32Field(value: inout Int32?) throws {
            try setSingularOptional(&value)
        }
        internal mutating func decodeRepeatedInt32Field(value: inout [Int32]) throws {
            try appendRepeated(&value)
        }

        internal mutating func decodeSingularInt64Field(value: inout Int64) throws {
            try setSingular(&value)
        }
        internal mutating func decodeSingularInt64Field(value: inout Int64?) throws {
            try setSingularOptional(&value)
        }
        internal mutating func decodeRepeatedInt64Field(value: inout [Int64]) throws {
            try appendRepeated(&value)
        }

        internal mutating func decodeSingularUInt32Field(value: inout UInt32) throws {
            try setSingular(&value)
        }
        internal mutating func decodeSingularUInt32Field(value: inout UInt32?) throws {
            try setSingularOptional(&value)
        }
        internal mutating func decodeRepeatedUInt32Field(value: inout [UInt32]) throws {
            try appendRepeated(&value)
        }

        internal mutating func decodeSingularUInt64Field(value: inout UInt64) throws {
            try setSingular(&value)
        }
        internal mutating func decodeSingularUInt64Field(value: inout UInt64?) throws {
            try setSingularOptional(&value)
        }
        internal mutating func decodeRepeatedUInt64Field(value: inout [UInt64]) throws {
            try appendRepeated(&value)
        }

        internal mutating func decodeSingularSInt32Field(value: inout Int32) throws {
            try setSingular(&value)
        }
        internal mutating func decodeSingularSInt32Field(value: inout Int32?) throws {
            try setSingularOptional(&value)
        }
        internal mutating func decodeRepeatedSInt32Field(value: inout [Int32]) throws {
            try appendRepeated(&value)
        }

        internal mutating func decodeSingularSInt64Field(value: inout Int64) throws {
            try setSingular(&value)
        }
        internal mutating func decodeSingularSInt64Field(value: inout Int64?) throws {
            try setSingularOptional(&value)
        }
        internal mutating func decodeRepeatedSInt64Field(value: inout [Int64]) throws {
            try appendRepeated(&value)
        }

        internal mutating func decodeSingularFixed32Field(value: inout UInt32) throws {
            try setSingular(&value)
        }
        internal mutating func decodeSingularFixed32Field(value: inout UInt32?) throws {
            try setSingularOptional(&value)
        }
        internal mutating func decodeRepeatedFixed32Field(value: inout [UInt32]) throws {
            try appendRepeated(&value)
        }

        internal mutating func decodeSingularFixed64Field(value: inout UInt64) throws {
            try setSingular(&value)
        }
        internal mutating func decodeSingularFixed64Field(value: inout UInt64?) throws {
            try setSingularOptional(&value)
        }
        internal mutating func decodeRepeatedFixed64Field(value: inout [UInt64]) throws {
            try appendRepeated(&value)
        }

        internal mutating func decodeSingularSFixed32Field(value: inout Int32) throws {
            try setSingular(&value)
        }
        internal mutating func decodeSingularSFixed32Field(value: inout Int32?) throws {
            try setSingularOptional(&value)
        }
        internal mutating func decodeRepeatedSFixed32Field(value: inout [Int32]) throws {
            try appendRepeated(&value)
        }

        internal mutating func decodeSingularSFixed64Field(value: inout Int64) throws {
            try setSingular(&value)
        }
        internal mutating func decodeSingularSFixed64Field(value: inout Int64?) throws {
            try setSingularOptional(&value)
        }
        internal mutating func decodeRepeatedSFixed64Field(value: inout [Int64]) throws {
            try appendRepeated(&value)
        }

        internal mutating func decodeSingularBoolField(value: inout Bool) throws {
            try setSingular(&value)
        }
        internal mutating func decodeSingularBoolField(value: inout Bool?) throws {
            try setSingularOptional(&value)
        }
        internal mutating func decodeRepeatedBoolField(value: inout [Bool]) throws {
            try appendRepeated(&value)
        }

        internal mutating func decodeSingularStringField(value: inout String) throws {
            try setSingular(&value)
        }
        internal mutating func decodeSingularStringField(value: inout String?) throws {
            try setSingularOptional(&value)
        }
        internal mutating func decodeRepeatedStringField(value: inout [String]) throws {
            try appendRepeated(&value)
        }

        internal mutating func decodeSingularBytesField(value: inout Data) throws {
            try setSingular(&value)
        }
        internal mutating func decodeSingularBytesField(value: inout Data?) throws {
            try setSingularOptional(&value)
        }
        internal mutating func decodeRepeatedBytesField(value: inout [Data]) throws {
            try appendRepeated(&value)
        }

        internal mutating func decodeSingularEnumField<E>(
            value: inout E
        ) throws where E: Enum, E.RawValue == Int {
            try setSingular(&value)
        }
        internal mutating func decodeSingularEnumField<E>(
            value: inout E?
        ) throws where E: Enum, E.RawValue == Int {
            try setSingularOptional(&value)
        }
        internal mutating func decodeRepeatedEnumField<E>(
            value: inout [E]
        ) throws where E: Enum, E.RawValue == Int {
            try appendRepeated(&value)
        }

        internal mutating func decodeSingularMessageField<M>(
            value: inout M?
        ) throws where M: Message {
            try mergeSingularMessage(&value)
        }
        internal mutating func decodeRepeatedMessageField<M>(
            value: inout [M]
        ) throws where M: Message {
            try appendRepeated(&value)
        }

        internal mutating func decodeSingularGroupField<G>(
            value: inout G?
        ) throws where G: Message {
            try mergeSingularMessage(&value)
        }
        internal mutating func decodeRepeatedGroupField<G>(
            value: inout [G]
        ) throws where G: Message {
            try appendRepeated(&value)
        }

        internal mutating func decodeMapField<KeyType, ValueType>(
            fieldType: _ProtobufMap<KeyType, ValueType>.Type,
            value: inout _ProtobufMap<KeyType, ValueType>.BaseType
        ) throws where KeyType: MapKeyType, ValueType: MapValueType {
            try mergeMap(&value)
        }
        internal mutating func decodeMapField<KeyType, ValueType>(
            fieldType: _ProtobufEnumMap<KeyType, ValueType>.Type,
            value: inout _ProtobufEnumMap<KeyType, ValueType>.BaseType
        ) throws where KeyType: MapKeyType, ValueType: Enum, ValueType.RawValue == Int {
            try mergeMap(&value)
        }
        internal mutating func decodeMapField<KeyType, ValueType>(
            fieldType: _ProtobufMessageMap<KeyType, ValueType>.Type,
            value: inout _ProtobufMessageMap<KeyType, ValueType>.BaseType
        ) throws where KeyType: MapKeyType, ValueType: Hashable, ValueType: Message {
            try mergeMap(&value)
        }

        internal mutating func decodeExtensionField(
            values: inout ExtensionFieldValueSet,
            messageType: any Message.Type,
            fieldNumber: Int
        ) throws {
            preconditionFailure(
                "Internal Error: MessageMergeDecoder should never decode an extension field directly"
            )
        }
    }

#endif
