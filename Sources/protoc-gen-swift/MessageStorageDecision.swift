// Sources/protoc-gen-swift/MessageStorageDecision.swift
//
// Copyright (c) 2014 - 2016 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

internal import SwiftProtobuf
import SwiftProtobufPluginLibrary

private enum FieldCost {
}

private let totalFieldCostRequiringStorage = 17

private struct AnalyzeResult {
    let usesStorage: Bool
    let costAsField: Int

    init(usesStorage: Bool, costAsField: Int) {
        precondition(costAsField < totalFieldCostRequiringStorage || usesStorage)
        self.usesStorage = usesStorage
        self.costAsField = costAsField
    }

    @inlinable
    init(_ costAsField: Int) {
        self.init(usesStorage: false, costAsField: costAsField)
    }
}

private final class UnsafeMutableTransferBox<Wrapped> {
    var wrappedValue: Wrapped
    init(_ wrappedValue: Wrapped) {
        self.wrappedValue = wrappedValue
    }
}

extension UnsafeMutableTransferBox: @unchecked Sendable {}

private let analysisCache: UnsafeMutableTransferBox<[String: AnalyzeResult]> = .init([
    "google.protobuf.Any": .useStorage
])

private let recursiveMessageCache: UnsafeMutableTransferBox<[String: Bool]> = .init([:])

private func analyze(descriptor: Descriptor) -> AnalyzeResult {
    if let analysis = analysisCache.wrappedValue[descriptor.fullName] {
        return analysis
    }

    func containsRecursiveSingularField(_ descriptor: Descriptor) -> Bool {
        if let cached = recursiveMessageCache.wrappedValue[descriptor.fullName] {
            return cached
        }

        let initialFile = descriptor.file

        func recursionHelper(_ descriptor: Descriptor, messageStack: [Descriptor]) -> Bool {
            var messageStack = messageStack
            messageStack.append(descriptor)
            let result = descriptor.fields.contains {
                guard !$0.isRepeated else { return false }
                guard $0.type == .message || $0.type == .group else { return false }
                guard let messageType = $0.messageType else { return false }

                guard messageType.file === initialFile else { return false }

                if recursiveMessageCache.wrappedValue[messageType.fullName] == false {
                    return false
                }

                if let first = messageStack.firstIndex(where: { $0 === messageType }) {
                    for msg in messageStack[first..<messageStack.endIndex] {
                        recursiveMessageCache.wrappedValue[msg.fullName] = true
                        analysisCache.wrappedValue[msg.fullName] = .useStorage
                    }

                    if first == messageStack.startIndex {
                        return true
                    }

                    return false
                }

                return recursionHelper(messageType, messageStack: messageStack)
            }
            recursiveMessageCache.wrappedValue[descriptor.fullName] = result
            return result
        }

        return recursionHelper(descriptor, messageStack: [])
    }

    func helper(_ descriptor: Descriptor) -> AnalyzeResult {
        if containsRecursiveSingularField(descriptor) {
            return .useStorage
        }

        var fieldsCost: Int = 0

        for f in descriptor.fields {
            guard f.oneofIndex == nil else { continue }
            fieldsCost += FieldCost.estimate(f)
            if fieldsCost >= totalFieldCostRequiringStorage {
                return .useStorage
            }
        }

        for o in descriptor.oneofs {
            var oneofCost: Int = 0
            for f in o.fields {
                oneofCost = max(oneofCost, FieldCost.estimate(f))
                if (fieldsCost + oneofCost) >= totalFieldCostRequiringStorage {
                    return .useStorage
                }
            }
            fieldsCost += oneofCost
        }
        assert(fieldsCost <= totalFieldCostRequiringStorage)

        return AnalyzeResult(fieldsCost)
    }

    let result = helper(descriptor)
    analysisCache.wrappedValue[descriptor.fullName] = result
    return result
}

enum MessageStorageDecision {
}

extension FieldCost {
    static let repeated = 1
    static let map = 1

    static let singlePOD32 = 1
    static let singlePOD64 = 1
    static let singleBool = 1
    static let singleString = 1
    static let singleBytes = 1

    static let singleMessageFieldUsingStorage = 1

    static func estimate(_ field: FieldDescriptor) -> Int {
        guard !field.isRepeated else {
            return field.isMap ? FieldCost.map : FieldCost.repeated
        }

        switch field.type {
        case .bool:
            return 1

        case .int32, .sint32, .uint32, .fixed32, .sfixed32, .float, .enum:
            return FieldCost.singlePOD32

        case .int64, .sint64, .uint64, .fixed64, .sfixed64, .double:
            return FieldCost.singlePOD64

        case .string:
            return FieldCost.singleString

        case .bytes:
            return FieldCost.singleBytes

        case .group, .message:
            guard let messageType = field.messageType else { preconditionFailure("a message field has a message type") }
            return analyze(descriptor: messageType).costAsField
        }
    }
}

extension AnalyzeResult {

    static let useStorage =
        AnalyzeResult(usesStorage: true, costAsField: FieldCost.singleMessageFieldUsingStorage)
}

extension MessageStorageDecision {
    static func shouldUseHeapStorage(descriptor: Descriptor) -> Bool {
        analyze(descriptor: descriptor).usesStorage
    }
}
