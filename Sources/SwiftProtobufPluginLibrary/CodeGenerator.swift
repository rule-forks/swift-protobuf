// Sources/SwiftProtobufPluginLibrary/CodeGenerator.swift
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
/// This provides the basic interface for writing a CodeGenerator.
///
// -----------------------------------------------------------------------------

internal import Foundation
public import SwiftProtobuf

#if canImport(Glibc)
    import Glibc
#elseif canImport(Musl)
    import Musl
#elseif canImport(Android)
    import Android
#elseif canImport(WASILibc)
    import WASILibc
#elseif canImport(Darwin)
    import Darwin
#elseif os(Windows)
    import CRT
#endif

public protocol CodeGenerator {
    init()

    func generate(
        files: [FileDescriptor],
        parameter: any CodeGeneratorParameter,
        protoCompilerContext: any ProtoCompilerContext,
        generatorOutputs: any GeneratorOutputs
    ) throws

    var supportedFeatures: [Google_Protobuf_Compiler_CodeGeneratorResponse.Feature] { get }

    var supportedEditionRange: ClosedRange<Google_Protobuf_Edition> { get }

    var customOptionExtensions: [any AnyMessageExtension] { get }

    var featureExtensions: [any AnyMessageExtension] { get }

    var version: String? { get }

    var projectURL: String? { get }

    var copyrightLine: String? { get }

    func printHelp()
}

extension CommandLine {
    fileprivate static let safeArguments: [String] =
        unsafe UnsafeBufferPointer(start: unsafeArgv, count: Int(argc)).compactMap {
            unsafe $0.flatMap { unsafe String(validatingCString: $0) }
        }
}

extension CodeGenerator {
    var programName: String {
        guard let name = CommandLine.safeArguments.first?.split(separator: "/").last else {
            return "<plugin>"
        }
        return String(name)
    }

    public func main(_ args: [String]?) {
        let args = args ?? Array(CommandLine.safeArguments.dropFirst())

        for arg in args {
            if arg == "--version", let version {
                print("\(programName) \(version)")
                return
            }
            if arg == "-h" || arg == "--help" {
                printHelp()
                return
            }
            var stderr = StandardErrorOutputStream()
            print("Unknown argument: \(arg)", to: &stderr)
            exit(1)
        }

        var extensionMap = SimpleExtensionMap()
        if !customOptionExtensions.isEmpty {
            for e in customOptionExtensions {
                precondition(
                    e.messageType == Google_Protobuf_EnumOptions.self
                        || e.messageType == Google_Protobuf_EnumValueOptions.self
                        || e.messageType == Google_Protobuf_ExtensionRangeOptions.self
                        || e.messageType == Google_Protobuf_FieldOptions.self
                        || e.messageType == Google_Protobuf_FileOptions.self
                        || e.messageType == Google_Protobuf_MessageOptions.self
                        || e.messageType == Google_Protobuf_MethodOptions.self
                        || e.messageType == Google_Protobuf_OneofOptions.self
                        || e.messageType == Google_Protobuf_ServiceOptions.self,
                    "CodeGenerator `customOptionExtensions` must only extend the descriptor.proto 'Options' messages \(e.messageType)."
                )
            }
            extensionMap.insert(contentsOf: customOptionExtensions)
        }
        if !featureExtensions.isEmpty {
            for e in featureExtensions {
                precondition(
                    e.messageType == Google_Protobuf_FeatureSet.self,
                    "CodeGenerator `featureExtensions` must only extend the descriptor.proto `FeatureSet` message \(e.messageType)."
                )
            }
            extensionMap.insert(contentsOf: featureExtensions)
        }

        let response: Google_Protobuf_Compiler_CodeGeneratorResponse
        do {
            let request = try Google_Protobuf_Compiler_CodeGeneratorRequest(
                serializedBytes: FileHandle.standardInput.readDataToEndOfFile(),
                extensions: extensionMap
            )
            response = generateCode(
                consumingRequest: consume request,
                generator: self
            )
        } catch let e {
            var stderr = StandardErrorOutputStream()
            print("\(programName): Received an unparsable request from the compiler: \(e)", to: &stderr)
            exit(1)
        }
        let serializedResponse: Data
        do {
            serializedResponse = try response.serializedBytes()
        } catch let e {
            var stderr = StandardErrorOutputStream()
            print("\(programName): Failure while serializing response: \(e)", to: &stderr)
            exit(1)
        }
        FileHandle.standardOutput.write(serializedResponse)
    }

    public static func main() {
        let generator = Self()
        generator.main(nil)
    }
}

extension CodeGenerator {
    public var supportedEditionRange: ClosedRange<Google_Protobuf_Edition> {
        Google_Protobuf_Edition.unknown...Google_Protobuf_Edition.unknown
    }
    public var customOptionExtensions: [any AnyMessageExtension] { [] }
    public var featureExtensions: [any AnyMessageExtension] { [] }
    public var version: String? { nil }
    public var projectURL: String? { nil }
    public var copyrightLine: String? { nil }

    public func printHelp() {
        print("\(programName): A plugin for protoc and should not normally be run directly.")
        if let copyright = copyrightLine {
            print("\(copyright)")
        }
        if let projectURL {
            print(
                """

                For more information on the usage of this plugin, please see:
                  \(projectURL)

                """
            )
        }
    }
}

public func generateCode(
    request: Google_Protobuf_Compiler_CodeGeneratorRequest,
    generator: any CodeGenerator
) -> Google_Protobuf_Compiler_CodeGeneratorResponse {
    generateCode(consumingRequest: request, generator: generator)
}

func generateCode(
    consumingRequest request: consuming Google_Protobuf_Compiler_CodeGeneratorRequest,
    generator: any CodeGenerator
) -> Google_Protobuf_Compiler_CodeGeneratorResponse {

    var response = Google_Protobuf_Compiler_CodeGeneratorResponse()

    let supportedFeatures = generator.supportedFeatures
    response.supportedFeatures = supportedFeatures.reduce(0) { $0 | UInt64($1.rawValue) }

    if supportedFeatures.contains(.supportsEditions) {
        let supportedEditions = generator.supportedEditionRange
        precondition(
            supportedEditions.upperBound != .unknown,
            "For a CodeGenerator to support Editions, it must override `supportedEditionRange`"
        )
        precondition(
            DescriptorSet.bundledEditionsSupport.contains(supportedEditions.lowerBound),
            "A CodeGenerator can't claim to support an Edition before what the library supports: \(supportedEditions.lowerBound) vs \(DescriptorSet.bundledEditionsSupport)"
        )
        precondition(
            DescriptorSet.bundledEditionsSupport.contains(supportedEditions.upperBound),
            "A CodeGenerator can't claim to support an Edition after what the library supports: \(supportedEditions.upperBound) vs \(DescriptorSet.bundledEditionsSupport)"
        )
        response.minimumEdition = Int32(supportedEditions.lowerBound.rawValue)
        response.maximumEdition = Int32(supportedEditions.upperBound.rawValue)
    }

    let featureExtensions = generator.featureExtensions
    if !featureExtensions.isEmpty {
        for e in featureExtensions {
            precondition(
                e.messageType == Google_Protobuf_FeatureSet.self,
                "CodeGenerator `featureExtensions` must only extend the descriptor.proto `FeatureSet` message \(e.messageType)."
            )
        }
    }

    let descriptorSet = DescriptorSet(
        protos: request.protoFile,
        featureExtensions: featureExtensions
    )

    var files = [FileDescriptor]()
    for name in request.fileToGenerate {
        guard let fileDescriptor = descriptorSet.fileDescriptor(named: name) else {
            response.error =
                "protoc asked plugin to generate a file but did not provide a descriptor for the file: \(name)"
            return response
        }
        files.append(fileDescriptor)
    }

    let context = InternalProtoCompilerContext(request: request)
    let outputs = InternalGeneratorOutputs()
    let parameter = InternalCodeGeneratorParameter(request.parameter)

    _ = consume request

    do {
        try generator.generate(
            files: files,
            parameter: parameter,
            protoCompilerContext: context,
            generatorOutputs: outputs
        )
        response.file = outputs.files
    } catch let e {
        response.error = String(describing: e)
    }

    return response
}

struct InternalCodeGeneratorParameter: CodeGeneratorParameter {
    let parameter: String

    init(_ parameter: String) {
        self.parameter = parameter
    }

    var parsedPairs: [(key: String, value: String)] {
        guard !parameter.isEmpty else {
            return []
        }
        let parts = parameter.components(separatedBy: ",")
        return parts.map { s -> (key: String, value: String) in
            guard let index = s.range(of: "=")?.lowerBound else {
                return (trimWhitespace(s), "")
            }
            return (
                key: trimWhitespace(s[..<index]),
                value: trimWhitespace(s[s.index(after: index)...])
            )
        }
    }
}

private struct InternalProtoCompilerContext: ProtoCompilerContext {
    let version: Google_Protobuf_Compiler_Version?

    init(request: borrowing Google_Protobuf_Compiler_CodeGeneratorRequest) {
        self.version = request.hasCompilerVersion ? request.compilerVersion : nil
    }
}

private final class InternalGeneratorOutputs: GeneratorOutputs {

    enum OutputError: Swift.Error, CustomStringConvertible {
        case duplicateName(String)

        var description: String {
            switch self {
            case .duplicateName(let name):
                return "Generator tried to generate two files named \(name)."
            }
        }
    }

    var files: [Google_Protobuf_Compiler_CodeGeneratorResponse.File] = []
    private var fileNames: Set<String> = []

    func add(fileName: String, contents: String) throws {
        guard !fileNames.contains(fileName) else {
            throw OutputError.duplicateName(fileName)
        }
        fileNames.insert(fileName)
        files.append(
            Google_Protobuf_Compiler_CodeGeneratorResponse.File(
                name: fileName,
                content: contents
            )
        )
    }
}
