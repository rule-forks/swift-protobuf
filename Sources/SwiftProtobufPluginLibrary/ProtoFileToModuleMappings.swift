// Sources/SwiftProtobufPluginLibrary/ProtoPathModuleMappings.swift - Helpers for module mappings option
//
// Copyright (c) 2014 - 2017 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.
///
/// Helper handling proto file to module mappings.
///
// -----------------------------------------------------------------------------

import Foundation
internal import SwiftProtobuf

private let defaultSwiftProtobufModuleName = "SwiftProtobuf"

public struct ProtoFileToModuleMappings {

    public enum LoadError: Swift.Error, Equatable {
        case failToOpen(path: String)
        case entryMissingModuleName(mappingIndex: Int)
        case entryHasNoProtoPaths(mappingIndex: Int)
        case duplicateProtoPathMapping(path: String, firstModule: String, secondModule: String)
    }

    package let mappings: [String: String]

    public let hasMappings: Bool

    public let swiftProtobufModuleName: String

    public init(path: String) throws {
        try self.init(path: path, swiftProtobufModuleName: nil)
    }

    public init(path: String, swiftProtobufModuleName: String?) throws {
        let content: String
        do {
            content = try String(contentsOfFile: path, encoding: String.Encoding.utf8)
        } catch {
            throw LoadError.failToOpen(path: path)
        }

        let mappingsProto = try SwiftProtobuf_GenSwift_ModuleMappings(textFormatString: content)
        try self.init(moduleMappingsProto: mappingsProto, swiftProtobufModuleName: swiftProtobufModuleName)
    }

    public init(moduleMappingsProto mappings: SwiftProtobuf_GenSwift_ModuleMappings) throws {
        try self.init(moduleMappingsProto: mappings, swiftProtobufModuleName: nil)
    }

    public init(
        moduleMappingsProto mappings: SwiftProtobuf_GenSwift_ModuleMappings,
        swiftProtobufModuleName: String?
    ) throws {
        self.swiftProtobufModuleName = swiftProtobufModuleName ?? defaultSwiftProtobufModuleName
        var builder = wktMappings(swiftProtobufModuleName: self.swiftProtobufModuleName)
        let initialCount = builder.count
        for (idx, mapping) in mappings.mapping.lazy.enumerated() {
            if mapping.moduleName.isEmpty {
                throw LoadError.entryMissingModuleName(mappingIndex: idx)
            }
            if mapping.protoFilePath.isEmpty {
                throw LoadError.entryHasNoProtoPaths(mappingIndex: idx)
            }
            for path in mapping.protoFilePath {
                if let existing = builder[path] {
                    if existing != mapping.moduleName {
                        throw LoadError.duplicateProtoPathMapping(
                            path: path,
                            firstModule: existing,
                            secondModule: mapping.moduleName
                        )
                    }
                } else {
                    builder[path] = mapping.moduleName
                }
            }
        }
        self.mappings = builder
        self.hasMappings = initialCount != builder.count
    }

    public init() {
        try! self.init(moduleMappingsProto: SwiftProtobuf_GenSwift_ModuleMappings(), swiftProtobufModuleName: nil)
    }

    public init(swiftProtobufModuleName: String?) {
        try! self.init(
            moduleMappingsProto: SwiftProtobuf_GenSwift_ModuleMappings(),
            swiftProtobufModuleName: swiftProtobufModuleName
        )
    }

    public func moduleName(forFile file: FileDescriptor) -> String? {
        mappings[file.name]
    }

    public func neededModules(forFile file: FileDescriptor) -> [String]? {
        guard hasMappings else { return nil }
        if file.dependencies.isEmpty {
            return nil
        }

        var collector = Set<String>()

        for dependency in file.dependencies {
            for exposedFile in dependency.publicImportClosure() {
                if let module = mappings[exposedFile.name] {
                    collector.insert(module)
                }
            }
        }

        if let moduleForThisFile = mappings[file.name] {
            collector.remove(moduleForThisFile)
        }

        collector.remove(self.swiftProtobufModuleName)

        if collector.isEmpty {
            return nil
        }

        return collector.sorted()
    }
}

private func wktMappings(swiftProtobufModuleName: String) -> [String: String] {
    SwiftProtobufInfo.bundledProtoFiles.reduce(into: [:]) { $0[$1] = swiftProtobufModuleName }
}
