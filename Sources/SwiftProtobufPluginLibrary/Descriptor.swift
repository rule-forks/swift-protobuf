// Sources/SwiftProtobufPluginLibrary/Descriptor.swift - Descriptor wrappers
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
/// This is like Descriptor.{h,cc} in the google/protobuf C++ code, it provides
/// wrappers around the protos to make a more usable object graph for generation
/// and also provides some SwiftProtobuf specific additions that would be useful
/// to anyone generating something that uses SwiftProtobufs (like support the
/// `service` messages). It is *not* the intent for these to eventually be used
/// as part of some reflection or generate message api.
///
/// Unlike the C++ Descriptors, the intent is for these to *only* be used within
/// the context of a protoc plugin, meaning, the
/// `Google_Protobuf_FileDescriptorSet` used to create these will be *always*
/// be well formed by protoc and the guarentees it provides.
///
// -----------------------------------------------------------------------------

public import Foundation
public import SwiftProtobuf

public final class DescriptorSet {
    public let files: [FileDescriptor]
    private let registry = Registry()

    public convenience init(proto: Google_Protobuf_FileDescriptorSet) {
        self.init(protos: proto.file, featureExtensions: [])
    }

    public convenience init(
        proto: Google_Protobuf_FileDescriptorSet,
        featureExtensions: [any AnyMessageExtension]
    ) {
        self.init(protos: proto.file, featureExtensions: featureExtensions)
    }

    private static let bundledFeatureSetDefaults =
        try! Google_Protobuf_FeatureSetDefaults(serializedBytes: bundledFeatureSetDefaultBytes)

    public static var bundledEditionsSupport: ClosedRange<Google_Protobuf_Edition> {
        bundledFeatureSetDefaults.minimumEdition...bundledFeatureSetDefaults.maximumEdition
    }

    public convenience init(protos: [Google_Protobuf_FileDescriptorProto]) {
        self.init(protos: protos, featureExtensions: [])
    }

    public convenience init(
        protos: [Google_Protobuf_FileDescriptorProto],
        featureExtensions: [any AnyMessageExtension]
    ) {
        self.init(
            protos: protos,
            featureSetDefaults: DescriptorSet.bundledFeatureSetDefaults,
            featureExtensions: featureExtensions
        )
    }

    public init(
        protos: [Google_Protobuf_FileDescriptorProto],
        featureSetDefaults: Google_Protobuf_FeatureSetDefaults,
        featureExtensions: [any AnyMessageExtension] = []
    ) {
        precondition(
            Self.bundledEditionsSupport.contains(featureSetDefaults.minimumEdition),
            "Attempt to use a FeatureSetDefault minimumEdition that isn't supported by the library."
        )
        precondition(
            Self.bundledEditionsSupport.contains(featureSetDefaults.maximumEdition),
            "Attempt to use a FeatureSetDefault maximumEdition that isn't supported by the library."
        )
        precondition(
            nil == featureSetDefaults.defaults.first(where: { !$0.hasOverridableFeatures && !$0.hasFixedFeatures }),
            "These FeatureSetDefault don't appear valid, make sure you are using a new enough protoc to generate them. "
        )
        let registry = self.registry
        self.files = protos.map {
            FileDescriptor(
                proto: $0,
                featureSetDefaults: featureSetDefaults,
                featureExtensions: featureExtensions,
                registry: registry
            )
        }
    }

    @available(*, deprecated, renamed: "fileDescriptor(named:)")
    public func lookupFileDescriptor(protoName name: String) -> FileDescriptor {
        registry.fileDescriptor(named: name)!
    }

    public func fileDescriptor(named name: String) -> FileDescriptor? {
        registry.fileDescriptor(named: name)
    }

    @available(*, deprecated, renamed: "descriptor(named:)")
    public func lookupDescriptor(protoName: String) -> Descriptor {
        self.descriptor(named: protoName)!
    }

    public func descriptor(named fullName: String) -> Descriptor? {
        registry.descriptor(named: ".\(fullName)")
    }

    @available(*, deprecated, renamed: "enumDescriptor(named:)")
    public func lookupEnumDescriptor(protoName: String) -> EnumDescriptor {
        enumDescriptor(named: protoName)!
    }

    public func enumDescriptor(named fullName: String) -> EnumDescriptor? {
        registry.enumDescriptor(named: ".\(fullName)")
    }

    @available(*, deprecated, renamed: "serviceDescriptor(named:)")
    public func lookupServiceDescriptor(protoName: String) -> ServiceDescriptor {
        serviceDescriptor(named: protoName)!
    }

    public func serviceDescriptor(named fullName: String) -> ServiceDescriptor? {
        registry.serviceDescriptor(named: ".\(fullName)")
    }
}

public struct ExtractProtoOptions {

    public var includeSourceCodeInfo: Bool = false

    public var headerOnly: Bool = false

    public init() {}
}

public final class FileDescriptor {
    @available(*, deprecated, message: "This enum has been deprecated. Use `Google_Protobuf_Edition` instead.")
    public enum Syntax: String {
        case proto2
        case proto3

        public init?(rawValue: String) {
            switch rawValue {
            case "proto2", "":
                self = .proto2

            case "proto3":
                self = .proto3

            default:
                return nil
            }
        }
    }

    public let name: String
    public let package: String

    @available(*, deprecated, message: "This property has been deprecated. Use `edition` instead.")
    public var syntax: Syntax {
        switch self.edition {
        case .proto2:
            return .proto2

        case .proto3:
            return .proto3

        default:
            fatalError("protoc provided an unexpected edition (\(self.edition)) for syntax: \(self.name)")
        }
    }

    public let edition: Google_Protobuf_Edition

    public let features: Google_Protobuf_FeatureSet

    public let dependencies: [FileDescriptor]
    public let publicDependencies: [FileDescriptor]
    public let weakDependencies: [FileDescriptor]
    public let optionDependencies: [String]

    public func publicImportClosure() -> [FileDescriptor] {
        if publicDependencies.isEmpty {
            return [self]
        }

        var closure = [FileDescriptor]()
        var visited: Set<ObjectIdentifier> = [ObjectIdentifier(self)]
        var stack: [(file: FileDescriptor, nextDependency: Int)] = [(self, 0)]
        while let top = stack.last {
            let publicDependencies = top.file.publicDependencies
            if top.nextDependency < publicDependencies.count {
                let dependency = publicDependencies[top.nextDependency]
                stack[stack.count - 1].nextDependency += 1
                if visited.insert(ObjectIdentifier(dependency)).inserted {
                    stack.append((dependency, 0))
                }
            } else {
                closure.append(top.file)
                stack.removeLast()
            }
        }
        return closure
    }

    public let enums: [EnumDescriptor]
    public let messages: [Descriptor]
    public let extensions: [FieldDescriptor]
    public let services: [ServiceDescriptor]

    public func message(named name: String) -> Descriptor? {
        messages.first { $0.name == name }
    }

    public func enumType(named name: String) -> EnumDescriptor? {
        enums.first { $0.name == name }
    }

    public func enumValue(named name: String) -> EnumValueDescriptor? {
        for e in enums {
            if let v = e.value(named: name) {
                return v
            }
        }
        return nil
    }

    public func service(named name: String) -> ServiceDescriptor? {
        services.first { $0.name == name }
    }

    public func extensionField(named name: String) -> FieldDescriptor? {
        extensions.first { $0.name == name }
    }

    @available(*, deprecated, renamed: "options")
    public var fileOptions: Google_Protobuf_FileOptions { self.options }

    public let options: Google_Protobuf_FileOptions

    private let sourceCodeInfo: Google_Protobuf_SourceCodeInfo

    public func extractProto(
        options: ExtractProtoOptions = ExtractProtoOptions()
    ) -> Google_Protobuf_FileDescriptorProto {
        var result = Google_Protobuf_FileDescriptorProto()
        if !self.name.isEmpty {
            result.name = self.name
        }
        if !self.package.isEmpty {
            result.package = self.package
        }

        switch self.edition {
        case .proto2:
            break

        case .proto3:
            result.syntax = "proto3"

        default:
            result.syntax = "editions"
            result.edition = self.edition
        }

        if self.options != Google_Protobuf_FileOptions() {
            result.options = self.options
        }

        if options.includeSourceCodeInfo && self.sourceCodeInfo != Google_Protobuf_SourceCodeInfo() {
            result.sourceCodeInfo = self.sourceCodeInfo
        }

        if !options.headerOnly {
            result.dependency = self.dependencies.map { $0.name }
            result.publicDependency = self.publicDependencies.map { pubDep in
                Int32(self.dependencies.firstIndex(where: { $0 === pubDep })!)
            }
            result.weakDependency = self.weakDependencies.map { weakDep in
                Int32(self.dependencies.firstIndex(where: { $0 === weakDep })!)
            }
            result.optionDependency = self.optionDependencies
            result.messageType = self.messages.map { $0.extractProto() }
            result.enumType = self.enums.map { $0.extractProto() }
            result.service = self.services.map { $0.extractProto() }
            result.extension = self.extensions.map { $0.extractProto() }
        }

        return result
    }

    @available(*, deprecated, renamed: "extractProto()")
    public var proto: Google_Protobuf_FileDescriptorProto { extractProto() }

    @available(*, deprecated, message: "Use `fileOptions/deprecated` instead.")
    public var isDeprecated: Bool { options.deprecated }

    fileprivate init(
        proto: Google_Protobuf_FileDescriptorProto,
        featureSetDefaults: Google_Protobuf_FeatureSetDefaults,
        featureExtensions: [any AnyMessageExtension],
        registry: Registry
    ) {
        self.name = proto.name
        self.package = proto.package

        if proto.hasEdition {
            self.edition = proto.edition
        } else {
            switch proto.syntax {
            case "", "proto2":
                self.edition = .proto2

            case "proto3":
                self.edition = .proto3

            default:
                self.edition = .unknown
                fatalError(
                    "protoc provided an expected value (\"\(proto.syntax)\") for syntax/edition: \(proto.name)"
                )
            }
        }
        let featureResolver: FeatureResolver
        do {
            featureResolver = try FeatureResolver(
                edition: self.edition,
                featureSetDefaults: featureSetDefaults,
                featureExtensions: featureExtensions
            )
        } catch let e {
            fatalError("Failed to make a FeatureResolver for \(self.name): \(e)")
        }
        let resolvedFeatures = featureResolver.resolve(proto.options)
        self.features = resolvedFeatures
        self.options = proto.options

        let protoPackage = proto.package
        self.enums = proto.enumType.enumerated().map {
            EnumDescriptor(
                proto: $0.element,
                index: $0.offset,
                parentFeatures: resolvedFeatures,
                featureResolver: featureResolver,
                registry: registry,
                scope: protoPackage
            )
        }
        self.messages = proto.messageType.enumerated().map {
            Descriptor(
                proto: $0.element,
                index: $0.offset,
                parentFeatures: resolvedFeatures,
                featureResolver: featureResolver,
                registry: registry,
                scope: protoPackage
            )
        }
        self.extensions = proto.extension.enumerated().map {
            FieldDescriptor(
                extension: $0.element,
                index: $0.offset,
                parentFeatures: resolvedFeatures,
                featureResolver: featureResolver,
                registry: registry
            )
        }
        self.services = proto.service.enumerated().map {
            ServiceDescriptor(
                proto: $0.element,
                index: $0.offset,
                fileFeatures: resolvedFeatures,
                featureResolver: featureResolver,
                registry: registry,
                scope: protoPackage
            )
        }

        let dependencies = proto.dependency.map { registry.fileDescriptor(named: $0)! }
        self.dependencies = dependencies
        self.publicDependencies = proto.publicDependency.map { dependencies[Int($0)] }
        self.weakDependencies = proto.weakDependency.map { dependencies[Int($0)] }
        self.optionDependencies = proto.optionDependency

        self.sourceCodeInfo = proto.sourceCodeInfo

        registry.register(file: self)

        for e in enums { e.bind(file: self, registry: registry, containingType: nil) }
        for m in messages { m.bind(file: self, registry: registry, containingType: nil) }
        for e in extensions { e.bind(file: self, registry: registry, containingType: nil) }
        for s in services { s.bind(file: self, registry: registry) }
    }

    public func sourceCodeInfoLocation(path: IndexPath) -> Google_Protobuf_SourceCodeInfo.Location? {
        guard let location = locationMap[path] else {
            return nil
        }
        return location
    }

    private lazy var locationMap: [IndexPath: Google_Protobuf_SourceCodeInfo.Location] = {
        var result: [IndexPath: Google_Protobuf_SourceCodeInfo.Location] = [:]
        for loc in sourceCodeInfo.location {
            let intList = loc.path.map { Int($0) }
            result[IndexPath(indexes: intList)] = loc
        }
        return result
    }()
}

public final class Descriptor {
    public func extractProto(
        options: ExtractProtoOptions = ExtractProtoOptions()
    ) -> Google_Protobuf_DescriptorProto {
        var result = Google_Protobuf_DescriptorProto()
        result.name = self.name

        if !options.headerOnly {
            result.field = self.fields.map { $0.extractProto() }
            result.extension = self.extensions.map { $0.extractProto() }
            result.nestedType = self.messages.map { $0.extractProto() }
            result.enumType = self.enums.map { $0.extractProto() }
            result.extensionRange = self.messageExtensionRanges.map { $0.extractProto() }
            result.oneofDecl = self.oneofs.map { $0.extractProto() }
        }

        if self.options != Google_Protobuf_MessageOptions() {
            result.options = self.options
        }

        result.reservedRange = self.reservedRanges.map {
            var range = Google_Protobuf_DescriptorProto.ReservedRange()
            range.start = $0.lowerBound
            range.end = $0.upperBound
            return range
        }
        result.reservedName = self.reservedNames

        if self.visibility != .visibilityUnset {
            result.visibility = self.visibility
        }

        return result
    }

    @available(*, deprecated, renamed: "extractProto()")
    public var proto: Google_Protobuf_DescriptorProto {
        extractProto()
    }

    public enum WellKnownType: String {
        case doubleValue = "google.protobuf.DoubleValue"
        case floatValue = "google.protobuf.FloatValue"
        case int64Value = "google.protobuf.Int64Value"
        case uint64Value = "google.protobuf.UInt64Value"
        case int32Value = "google.protobuf.Int32Value"
        case uint32Value = "google.protobuf.UInt32Value"
        case stringValue = "google.protobuf.StringValue"
        case bytesValue = "google.protobuf.BytesValue"
        case boolValue = "google.protobuf.BoolValue"

        case any = "google.protobuf.Any"
        case fieldMask = "google.protobuf.FieldMask"
        case duration = "google.protobuf.Duration"
        case timestamp = "google.protobuf.Timestamp"
        case value = "google.protobuf.Value"
        case listValue = "google.protobuf.ListValue"
        case `struct` = "google.protobuf.Struct"
    }

    public final class ExtensionRange {
        public let start: Int32

        public fileprivate(set) var end: Int32

        public let index: Int

        public let features: Google_Protobuf_FeatureSet

        public let options: Google_Protobuf_ExtensionRangeOptions

        public func extractProto() -> Google_Protobuf_DescriptorProto.ExtensionRange {
            var result = Google_Protobuf_DescriptorProto.ExtensionRange()
            result.start = self.start
            result.end = self.end
            if self.options != Google_Protobuf_ExtensionRangeOptions() {
                result.options = self.options
            }
            return result
        }

        public var name: String { containingType.name }
        public var fullName: String { containingType.fullName }

        public var file: FileDescriptor! { containingType.file }
        public var containingType: Descriptor { _containingType! }

        private unowned var _containingType: Descriptor?

        fileprivate init(
            proto: Google_Protobuf_DescriptorProto.ExtensionRange,
            index: Int,
            features: Google_Protobuf_FeatureSet
        ) {
            self.start = proto.start
            self.end = proto.end
            self.index = index
            self.features = features
            self.options = proto.options
        }

        fileprivate func bind(containingType: Descriptor, registry: Registry) {
            self._containingType = containingType
        }
    }

    public let name: String
    public let fullName: String
    public let index: Int

    public var file: FileDescriptor! { _file! }
    public private(set) unowned var containingType: Descriptor?

    public let features: Google_Protobuf_FeatureSet

    public let options: Google_Protobuf_MessageOptions

    public let visibility: Google_Protobuf_SymbolVisibility

    public var isEnumNamespaceMessage: Bool {
        guard containingType == nil else {
            return false
        }

        let defaultVisibility = file.features.defaultSymbolVisibility
        let defaultToLocal = defaultVisibility == .strict || defaultVisibility == .localAll
        let isContainerLocal =
            visibility == .visibilityLocal || (visibility == .visibilityUnset && defaultToLocal)
        guard isContainerLocal else {
            return false
        }

        guard reservedRanges.count == 1 else {
            return false
        }
        let range = reservedRanges[0]
        return range.lowerBound == 1 && range.upperBound == Int32(FieldDescriptor.kMaxNumber + 1)
    }

    public let wellKnownType: WellKnownType?

    public let enums: [EnumDescriptor]
    public let messages: [Descriptor]
    public let fields: [FieldDescriptor]
    public let oneofs: [OneofDescriptor]
    public private(set) lazy var realOneofs: [OneofDescriptor] = {
        oneofs.filter { !$0._isSynthetic }
    }()
    public let extensions: [FieldDescriptor]

    public func field(named name: String) -> FieldDescriptor? {
        fields.first { $0.name == name }
    }

    public func field(numbered number: Int32) -> FieldDescriptor? {
        fields.first { $0.number == number }
    }

    public func oneof(named name: String) -> OneofDescriptor? {
        oneofs.first { $0.name == name }
    }

    public func message(named name: String) -> Descriptor? {
        messages.first { $0.name == name }
    }

    public func enumType(named name: String) -> EnumDescriptor? {
        enums.first { $0.name == name }
    }

    public func enumValue(named name: String) -> EnumValueDescriptor? {
        for e in enums {
            if let v = e.value(named: name) {
                return v
            }
        }
        return nil
    }

    public func extensionField(named name: String) -> FieldDescriptor? {
        extensions.first { $0.name == name }
    }

    public let messageExtensionRanges: [ExtensionRange]

    @available(*, deprecated, message: "This property is now deprecated: please use proto.extensionRange instead.")
    public var extensionRanges: [Google_Protobuf_DescriptorProto.ExtensionRange] {
        messageExtensionRanges.map { $0.extractProto() }
    }

    @available(*, deprecated, message: "Please open a GitHub issue if you think functionality is missing.")
    public private(set) lazy var normalizedExtensionRanges: [Google_Protobuf_DescriptorProto.ExtensionRange] = {
        var ordered = extensionRanges.sorted(by: { $0.start < $1.start })
        if ordered.count > 1 {
            for i in (0..<(ordered.count - 1)).reversed() {
                if ordered[i].end == ordered[i + 1].start {
                    ordered[i].end = ordered[i + 1].end
                    ordered.remove(at: i + 1)
                }
            }
        }
        return ordered
    }()

    @available(*, deprecated, message: "Please open a GitHub issue if you think functionality is missing.")
    public private(set) lazy var ambitiousExtensionRanges: [Google_Protobuf_DescriptorProto.ExtensionRange] = {
        var merged = normalizedExtensionRanges
        var sortedFields = fields.sorted { $0.number < $1.number }
        if merged.count > 1 {
            var fieldNumbersReversedIterator =
                fields.map({ Int($0.number) }).sorted(by: { $0 > $1 }).makeIterator()
            var nextFieldNumber = fieldNumbersReversedIterator.next()
            while nextFieldNumber != nil && merged.last!.start < nextFieldNumber! {
                nextFieldNumber = fieldNumbersReversedIterator.next()
            }

            for i in (0..<(merged.count - 1)).reversed() {
                if nextFieldNumber == nil || merged[i].start > nextFieldNumber! {
                    merged[i].end = merged[i + 1].end
                    merged.remove(at: i + 1)
                } else {
                    while nextFieldNumber != nil && merged[i].start < nextFieldNumber! {
                        nextFieldNumber = fieldNumbersReversedIterator.next()
                    }
                }
            }
        }
        return merged
    }()

    public let reservedRanges: [Range<Int32>]
    public let reservedNames: [String]

    public func isExtensionNumber(_ number: Int32) -> Bool {
        extensionRange(containing: number) != nil
    }

    public func extensionRange(containing number: Int32) -> ExtensionRange? {
        messageExtensionRanges.first { $0.start <= number && number < $0.end }
    }

    public func isReservedNumber(_ number: Int32) -> Bool {
        reservedRange(containing: number) != nil
    }

    public func reservedRange(containing number: Int32) -> Range<Int32>? {
        reservedRanges.first { $0.contains(number) }
    }

    public func isReservedName(_ name: String) -> Bool {
        reservedNames.contains(name)
    }

    @available(*, deprecated, renamed: "options.mapEntry")
    public var isMapEntry: Bool { options.mapEntry }

    public var mapKeyAndValue: (key: FieldDescriptor, value: FieldDescriptor)? {
        guard options.mapEntry else { return nil }
        precondition(fields.count == 2)
        return (key: fields[0], value: fields[1])
    }

    private unowned var _file: FileDescriptor?

    @available(*, deprecated, renamed: "options.messageSetWireFormat")
    public var useMessageSetWireFormat: Bool { options.messageSetWireFormat }

    fileprivate init(
        proto: Google_Protobuf_DescriptorProto,
        index: Int,
        parentFeatures: Google_Protobuf_FeatureSet,
        featureResolver: FeatureResolver,
        registry: Registry,
        scope: String
    ) {
        self.name = proto.name
        let fullName = scope.isEmpty ? proto.name : "\(scope).\(proto.name)"
        self.fullName = fullName
        self.index = index
        let resolvedFeatures = featureResolver.resolve(proto.options, resolvedParent: parentFeatures)
        self.features = resolvedFeatures
        self.options = proto.options
        self.visibility = proto.visibility
        self.wellKnownType = WellKnownType(rawValue: fullName)
        self.reservedRanges = proto.reservedRange.map { $0.start..<$0.end }
        self.reservedNames = proto.reservedName

        let oneofFeatures = proto.oneofDecl.map {
            featureResolver.resolve($0.options, resolvedParent: resolvedFeatures)
        }

        self.messageExtensionRanges = proto.extensionRange.enumerated().map {
            ExtensionRange(
                proto: $0.element,
                index: $0.offset,
                features: featureResolver.resolve(
                    $0.element.options,
                    resolvedParent: resolvedFeatures
                )
            )
        }
        self.enums = proto.enumType.enumerated().map {
            EnumDescriptor(
                proto: $0.element,
                index: $0.offset,
                parentFeatures: resolvedFeatures,
                featureResolver: featureResolver,
                registry: registry,
                scope: fullName
            )
        }
        self.messages = proto.nestedType.enumerated().map {
            Descriptor(
                proto: $0.element,
                index: $0.offset,
                parentFeatures: resolvedFeatures,
                featureResolver: featureResolver,
                registry: registry,
                scope: fullName
            )
        }
        self.fields = proto.field.enumerated().map {
            let inRealOneof = $0.element.hasOneofIndex && !$0.element.proto3Optional
            return FieldDescriptor(
                messageField: $0.element,
                index: $0.offset,
                parentFeatures: inRealOneof ? oneofFeatures[Int($0.element.oneofIndex)] : resolvedFeatures,
                featureResolver: featureResolver,
                registry: registry
            )
        }
        self.oneofs = proto.oneofDecl.enumerated().map {
            OneofDescriptor(
                proto: $0.element,
                index: $0.offset,
                features: oneofFeatures[$0.offset],
                registry: registry
            )
        }
        self.extensions = proto.extension.enumerated().map {
            FieldDescriptor(
                extension: $0.element,
                index: $0.offset,
                parentFeatures: resolvedFeatures,
                featureResolver: featureResolver,
                registry: registry
            )
        }

        registry.register(message: self)
    }

    fileprivate func bind(file: FileDescriptor, registry: Registry, containingType: Descriptor?) {
        _file = file
        self.containingType = containingType
        for e in messageExtensionRanges { e.bind(containingType: self, registry: registry) }
        for e in enums { e.bind(file: file, registry: registry, containingType: self) }
        for m in messages { m.bind(file: file, registry: registry, containingType: self) }
        for f in fields { f.bind(file: file, registry: registry, containingType: self) }
        for o in oneofs { o.bind(registry: registry, containingType: self) }
        for e in extensions { e.bind(file: file, registry: registry, containingType: self) }

        var seenSynthetic = false
        for o in oneofs {
            if seenSynthetic {
                precondition(o._isSynthetic)
            } else {
                seenSynthetic = o._isSynthetic
            }
        }
    }
}

public final class EnumDescriptor {
    public func extractProto() -> Google_Protobuf_EnumDescriptorProto {
        var result = Google_Protobuf_EnumDescriptorProto()
        result.name = self.name
        result.value = self.values.map { $0.extractProto() }
        if self.options != Google_Protobuf_EnumOptions() {
            result.options = self.options
        }
        result.reservedRange = self.reservedRanges.map {
            var range = Google_Protobuf_EnumDescriptorProto.EnumReservedRange()
            range.start = $0.lowerBound
            range.end = $0.upperBound
            return range
        }
        result.reservedName = self.reservedNames
        if self.visibility != .visibilityUnset {
            result.visibility = self.visibility
        }
        return result
    }

    @available(*, deprecated, renamed: "extractProto()")
    public var proto: Google_Protobuf_EnumDescriptorProto {
        extractProto()
    }

    public let name: String
    public let fullName: String
    public let index: Int

    public var file: FileDescriptor! { _file! }
    public private(set) unowned var containingType: Descriptor?

    public let features: Google_Protobuf_FeatureSet

    public let values: [EnumValueDescriptor]

    public func value(named name: String) -> EnumValueDescriptor? {
        values.first { $0.name == name }
    }

    public func value(numbered number: Int32) -> EnumValueDescriptor? {
        values.first { $0.number == number }
    }

    public let options: Google_Protobuf_EnumOptions

    public let visibility: Google_Protobuf_SymbolVisibility

    public var isNamespacedEnum: Bool {
        guard let containingType else {
            return false
        }

        let defaultVisibility = file.features.defaultSymbolVisibility
        let defaultToLocal = defaultVisibility == .strict || defaultVisibility == .localAll
        let isExported = !defaultToLocal || visibility == .visibilityExport
        return isExported && containingType.isEnumNamespaceMessage
    }

    public let reservedRanges: [ClosedRange<Int32>]
    public let reservedNames: [String]

    public func isReservedNumber(_ number: Int32) -> Bool {
        reservedRange(containing: number) != nil
    }

    public func reservedRange(containing number: Int32) -> ClosedRange<Int32>? {
        reservedRanges.first { $0.contains(number) }
    }

    public func isReservedName(_ name: String) -> Bool {
        reservedNames.contains(name)
    }

    public var isClosed: Bool {
        features.enumType == .closed
    }

    private unowned var _file: FileDescriptor?

    @available(*, deprecated, message: "Please open a GitHub issue if you think functionality is missing.")
    public var defaultValue: EnumValueDescriptor {
        values.first!
    }

    fileprivate init(
        proto: Google_Protobuf_EnumDescriptorProto,
        index: Int,
        parentFeatures: Google_Protobuf_FeatureSet,
        featureResolver: FeatureResolver,
        registry: Registry,
        scope: String
    ) {
        self.name = proto.name
        self.fullName = scope.isEmpty ? proto.name : "\(scope).\(proto.name)"
        self.index = index
        let resolvedFeatures = featureResolver.resolve(proto.options, resolvedParent: parentFeatures)
        self.features = resolvedFeatures
        self.options = proto.options
        self.visibility = proto.visibility
        self.reservedRanges = proto.reservedRange.map { $0.start...$0.end }
        self.reservedNames = proto.reservedName

        self.values = proto.value.enumerated().map {
            EnumValueDescriptor(
                proto: $0.element,
                index: $0.offset,
                features: featureResolver.resolve(
                    $0.element.options,
                    resolvedParent: resolvedFeatures
                ),
                scope: scope
            )
        }

        registry.register(enum: self)

        for v in values { v.bind(enumType: self) }
    }

    fileprivate func bind(file: FileDescriptor, registry: Registry, containingType: Descriptor?) {
        _file = file
        self.containingType = containingType
    }
}

public final class EnumValueDescriptor {
    public func extractProto() -> Google_Protobuf_EnumValueDescriptorProto {
        var result = Google_Protobuf_EnumValueDescriptorProto()
        result.name = self.name
        result.number = self.number
        if self.options != Google_Protobuf_EnumValueOptions() {
            result.options = self.options
        }
        return result
    }

    @available(*, deprecated, renamed: "extractProto()")
    public var proto: Google_Protobuf_EnumValueDescriptorProto {
        extractProto()
    }

    public let name: String

    private var _fullName: String
    public var fullName: String {
        get {
            self._fullName
        }

        @available(*, deprecated, message: "fullName is now read-only")
        set {
            self._fullName = newValue
        }
    }
    public let index: Int
    public let number: Int32

    @available(*, deprecated, message: "Please open a GitHub issue if you think functionality is missing.")
    public private(set) weak var aliasOf: EnumValueDescriptor?
    @available(*, deprecated, message: "Please open a GitHub issue if you think functionality is missing.")
    public fileprivate(set) var aliases: [EnumValueDescriptor] = []

    public let features: Google_Protobuf_FeatureSet

    public var file: FileDescriptor! { enumType.file }
    public var enumType: EnumDescriptor! { _enumType! }

    public let options: Google_Protobuf_EnumValueOptions

    private unowned var _enumType: EnumDescriptor?

    fileprivate init(
        proto: Google_Protobuf_EnumValueDescriptorProto,
        index: Int,
        features: Google_Protobuf_FeatureSet,
        scope: String
    ) {
        self.name = proto.name
        self._fullName = scope.isEmpty ? proto.name : "\(scope).\(proto.name)"
        self.index = index
        self.features = features
        self.number = proto.number
        self.options = proto.options
    }

    fileprivate func bind(enumType: EnumDescriptor) {
        self._enumType = enumType
    }
}

public final class OneofDescriptor {
    public func extractProto() -> Google_Protobuf_OneofDescriptorProto {
        var result = Google_Protobuf_OneofDescriptorProto()
        result.name = self.name
        if self.options != Google_Protobuf_OneofOptions() {
            result.options = self.options
        }
        return result
    }

    @available(*, deprecated, renamed: "extractProto()")
    public var proto: Google_Protobuf_OneofDescriptorProto {
        extractProto()
    }

    public let name: String
    public var fullName: String { "\(containingType.fullName).\(name)" }
    public let index: Int

    public let features: Google_Protobuf_FeatureSet

    var _isSynthetic: Bool {
        fields.count == 1 && fields.first!.proto3Optional
    }
    @available(*, deprecated, message: "Please open a GitHub issue if you think functionality is missing.")
    public var isSynthetic: Bool {
        _isSynthetic
    }

    public var file: FileDescriptor! { containingType.file }
    public var containingType: Descriptor! { _containingType! }

    public let options: Google_Protobuf_OneofOptions

    public private(set) lazy var fields: [FieldDescriptor] = {
        let myIndex = Int32(index)
        return containingType.fields.filter { $0.oneofIndex == myIndex }
    }()

    private unowned var _containingType: Descriptor?

    fileprivate init(
        proto: Google_Protobuf_OneofDescriptorProto,
        index: Int,
        features: Google_Protobuf_FeatureSet,
        registry: Registry
    ) {
        self.name = proto.name
        self.index = index
        self.features = features
        self.options = proto.options
    }

    fileprivate func bind(registry: Registry, containingType: Descriptor) {
        _containingType = containingType
    }
}

public final class FieldDescriptor {
    public func extractProto() -> Google_Protobuf_FieldDescriptorProto {
        var result = Google_Protobuf_FieldDescriptorProto()
        result.name = self.name
        result.number = self.number

        let isLegacyEdition = (self.file.edition == .proto2 || self.file.edition == .proto3)
        if !isLegacyEdition && self._label == .required {
            result.label = .optional
        } else {
            result.label = self._label
        }

        if !isLegacyEdition && self.type == .group {
            result.type = .message
        } else {
            result.type = self.type
        }

        switch self.type {
        case .message, .group:
            result.typeName = ".\(self.messageType.fullName)"

        case .enum:
            result.typeName = ".\(self.enumType.fullName)"

        default:
            break
        }

        if self.isExtension {
            result.extendee = ".\(self.containingType.fullName)"
        }

        if let defaultValue = self.defaultValue {
            result.defaultValue = defaultValue
        }

        if let oneofIndex = self.oneofIndex {
            result.oneofIndex = oneofIndex
        }

        if let jsonName = self.jsonName {
            result.jsonName = jsonName
        }

        if self.options != Google_Protobuf_FieldOptions() {
            result.options = self.options
        }

        if self.proto3Optional {
            result.proto3Optional = true
        }

        return result
    }

    @available(*, deprecated, renamed: "extractProto()")
    public var proto: Google_Protobuf_FieldDescriptorProto {
        extractProto()
    }

    public let name: String
    public var fullName: String {
        guard isExtension else {
            return "\(containingType.fullName).\(name)"
        }
        if let extensionScope {
            return "\(extensionScope.fullName).\(name)"
        }
        let package = file.package
        return package.isEmpty ? name : "\(package).\(name)"
    }
    public let jsonName: String?

    public let features: Google_Protobuf_FeatureSet

    public var file: FileDescriptor! { _file! }

    public let isExtension: Bool
    public let number: Int32

    static let kMaxNumber: Int = (1 << 29) - 1

    static let kFirstReservedNumber: Int = 19000
    static let kLastReservedNumber: Int = 19999

    public private(set) var type: Google_Protobuf_FieldDescriptorProto.TypeEnum

    @available(*, deprecated, message: "Use isRequired or isRepeated instead.")
    public var label: Google_Protobuf_FieldDescriptorProto.Label {
        if isRepeated {
            return .repeated
        } else if isRequired {
            return .required
        } else {
            return .optional
        }
    }

    private var _label: Google_Protobuf_FieldDescriptorProto.Label

    public var isRequired: Bool {
        features.fieldPresence == .legacyRequired
    }
    public var isRepeated: Bool { _label == .repeated }

    @available(*, deprecated, message: "Use !isRequired && !isRepeated instead.")
    public var isOptional: Bool { label == .optional }

    public var isPackable: Bool {
        isRepeated && FieldDescriptor.isPackable(type: type)
    }
    public var isPacked: Bool {
        guard isPackable else { return false }
        return features.repeatedFieldEncoding == .packed
    }
    public var isMap: Bool {
        type == .message && messageType!.options.mapEntry
    }

    package var _hasOptionalKeyword: Bool {
        proto3Optional || (file.edition == .proto2 && !isRequired && !isRepeated && oneofIndex == nil)
    }
    @available(*, deprecated, message: "Please open a GitHub issue if you think functionality is missing.")
    public var hasOptionalKeyword: Bool {
        _hasOptionalKeyword
    }

    public var hasPresence: Bool {
        guard !isRepeated else { return false }
        switch type {
        case .group, .message:
            return true

        default:
            break
        }
        return isExtension || oneofIndex != nil || features.fieldPresence != .implicit
    }

    public var requiresUTF8Validation: Bool {
        type == .string && features.utf8Validation == .verify
    }

    public let index: Int

    @available(*, deprecated, renamed: "defaultValue")
    public var explicitDefaultValue: String? {
        defaultValue
    }

    public let defaultValue: String?

    public var containingType: Descriptor! { _containingType! }

    @available(*, deprecated, renamed: "containingOneof")
    public var oneof: OneofDescriptor? {
        containingOneof
    }
    public var containingOneof: OneofDescriptor? {
        guard let oneofIndex else { return nil }
        return containingType.oneofs[Int(oneofIndex)]
    }

    @available(*, deprecated, renamed: "realContainingOneof")
    public var realOneof: OneofDescriptor? {
        realContainingOneof
    }
    public var realContainingOneof: OneofDescriptor? {
        guard let oneof = containingOneof, !oneof._isSynthetic else { return nil }
        return oneof
    }
    public let oneofIndex: Int32?

    public var indexInOneof: Int? {
        guard let containingOneof else { return nil }
        return containingOneof.fields.firstIndex { $0 === self }
    }

    private enum ExtensionScopeStorage {
        case extendee(String)
        case message(UnownedBox<Descriptor>)
    }
    private var _extensionScopeStorage: ExtensionScopeStorage?

    public var extensionScope: Descriptor? {
        guard case .message(let boxed) = _extensionScopeStorage else { return nil }
        return boxed.value
    }

    private enum FieldTypeStorage {
        case typeName(String)
        case message(UnownedBox<Descriptor>)
        case `enum`(UnownedBox<EnumDescriptor>)
    }
    private var _fieldTypeStorage: FieldTypeStorage?

    public var messageType: Descriptor! {
        guard case .message(let boxed) = _fieldTypeStorage else { return nil }
        return boxed.value
    }
    public var enumType: EnumDescriptor! {
        guard case .enum(let boxed) = _fieldTypeStorage else { return nil }
        return boxed.value
    }

    public var options: Google_Protobuf_FieldOptions

    let proto3Optional: Bool

    private unowned var _containingType: Descriptor?
    private unowned var _file: FileDescriptor?

    fileprivate convenience init(
        messageField proto: Google_Protobuf_FieldDescriptorProto,
        index: Int,
        parentFeatures: Google_Protobuf_FeatureSet,
        featureResolver: FeatureResolver,
        registry: Registry
    ) {
        precondition(proto.extendee.isEmpty)

        precondition(proto.hasOneofIndex || !proto.proto3Optional)

        self.init(
            proto: proto,
            index: index,
            parentFeatures: parentFeatures,
            featureResolver: featureResolver,
            registry: registry,
            isExtension: false
        )
    }

    fileprivate convenience init(
        extension proto: Google_Protobuf_FieldDescriptorProto,
        index: Int,
        parentFeatures: Google_Protobuf_FeatureSet,
        featureResolver: FeatureResolver,
        registry: Registry
    ) {
        precondition(!proto.extendee.isEmpty)

        precondition(!proto.hasOneofIndex)

        self.init(
            proto: proto,
            index: index,
            parentFeatures: parentFeatures,
            featureResolver: featureResolver,
            registry: registry,
            isExtension: true
        )
    }

    private init(
        proto: Google_Protobuf_FieldDescriptorProto,
        index: Int,
        parentFeatures: Google_Protobuf_FeatureSet,
        featureResolver: FeatureResolver,
        registry: Registry,
        isExtension: Bool
    ) {
        self.name = proto.name
        self.index = index
        self.features = featureResolver.resolve(proto, resolvedParent: parentFeatures)
        self.defaultValue = proto.hasDefaultValue ? proto.defaultValue : nil
        precondition(proto.hasJsonName)
        self.jsonName = proto.jsonName
        self.isExtension = isExtension
        self.number = proto.number
        if proto.type == .message && self.features.messageEncoding == .delimited {
            self.type = .group
        } else {
            self.type = proto.type
        }
        if self.features.fieldPresence == .legacyRequired && proto.label == .optional {
            self._label = .required
        } else {
            self._label = proto.label
        }
        self.options = proto.options
        self.oneofIndex = proto.hasOneofIndex ? proto.oneofIndex : nil
        self.proto3Optional = proto.proto3Optional
        self._extensionScopeStorage = isExtension ? .extendee(proto.extendee) : nil
        switch type {
        case .group, .message, .enum:
            _fieldTypeStorage = .typeName(proto.typeName)

        default:
            _fieldTypeStorage = nil
        }
    }

    fileprivate func bind(file: FileDescriptor, registry: Registry, containingType: Descriptor?) {
        _file = file

        if case .extendee(let extendee) = _extensionScopeStorage {
            _containingType = registry.descriptor(named: extendee)!
            if let containingType {
                _extensionScopeStorage = .message(UnownedBox(value: containingType))
            } else {
                _extensionScopeStorage = nil
            }
        } else {
            _containingType = containingType
        }

        if case .typeName(let typeName) = _fieldTypeStorage {
            if type == .enum {
                _fieldTypeStorage = .enum(UnownedBox(value: registry.enumDescriptor(named: typeName)!))
            } else {
                let msgtype = registry.descriptor(named: typeName)!
                _fieldTypeStorage = .message(UnownedBox(value: msgtype))
                if type == .group
                    && (msgtype.options.mapEntry || (_containingType != nil && _containingType!.options.mapEntry))
                {
                    type = .message
                }
            }
        }
    }
}

public final class ServiceDescriptor {
    public func extractProto() -> Google_Protobuf_ServiceDescriptorProto {
        var result = Google_Protobuf_ServiceDescriptorProto()
        result.name = self.name
        result.method = self.methods.map { $0.extractProto() }
        if self.options != Google_Protobuf_ServiceOptions() {
            result.options = self.options
        }
        return result
    }

    @available(*, deprecated, renamed: "extractProto()")
    public var proto: Google_Protobuf_ServiceDescriptorProto {
        extractProto()
    }

    public let name: String
    public let fullName: String
    public let index: Int

    public var file: FileDescriptor! { _file! }

    public let features: Google_Protobuf_FeatureSet

    public let options: Google_Protobuf_ServiceOptions

    public let methods: [MethodDescriptor]

    public func method(named name: String) -> MethodDescriptor? {
        methods.first { $0.name == name }
    }

    private unowned var _file: FileDescriptor?

    fileprivate init(
        proto: Google_Protobuf_ServiceDescriptorProto,
        index: Int,
        fileFeatures: Google_Protobuf_FeatureSet,
        featureResolver: FeatureResolver,
        registry: Registry,
        scope: String
    ) {
        self.name = proto.name
        self.fullName = scope.isEmpty ? proto.name : "\(scope).\(proto.name)"
        self.index = index
        let resolvedFeatures = featureResolver.resolve(proto.options, resolvedParent: fileFeatures)
        self.features = resolvedFeatures
        self.options = proto.options

        self.methods = proto.method.enumerated().map {
            MethodDescriptor(
                proto: $0.element,
                index: $0.offset,
                features: featureResolver.resolve($0.element.options, resolvedParent: resolvedFeatures),
                registry: registry
            )
        }

        registry.register(service: self)
    }

    fileprivate func bind(file: FileDescriptor, registry: Registry) {
        _file = file
        for m in methods { m.bind(service: self, registry: registry) }
    }
}

public final class MethodDescriptor {
    public let name: String
    public var fullName: String { "\(service.fullName).\(name)" }
    public let index: Int

    public var file: FileDescriptor! { service.file }
    public var service: ServiceDescriptor! { _service! }

    public let features: Google_Protobuf_FeatureSet

    public let options: Google_Protobuf_MethodOptions

    public private(set) var inputType: Descriptor!
    public private(set) var outputType: Descriptor!

    public let clientStreaming: Bool
    public let serverStreaming: Bool

    public func extractProto() -> Google_Protobuf_MethodDescriptorProto {
        var result = Google_Protobuf_MethodDescriptorProto()
        result.name = self.name
        result.inputType = ".\(self.inputType.fullName)"
        result.outputType = ".\(self.outputType.fullName)"
        if self.options != Google_Protobuf_MethodOptions() {
            result.options = self.options
        }
        if self.clientStreaming {
            result.clientStreaming = true
        }
        if self.serverStreaming {
            result.serverStreaming = true
        }
        return result
    }

    @available(*, deprecated, renamed: "extractProto()")
    public var proto: Google_Protobuf_MethodDescriptorProto { extractProto() }

    private unowned var _service: ServiceDescriptor?

    fileprivate init(
        proto: Google_Protobuf_MethodDescriptorProto,
        index: Int,
        features: Google_Protobuf_FeatureSet,
        registry: Registry
    ) {
        self.name = proto.name
        self.index = index
        self.features = features
        self.options = proto.options
        self.clientStreaming = proto.clientStreaming
        self.serverStreaming = proto.serverStreaming
        self.inputType = registry.descriptor(named: proto.inputType)!
        self.outputType = registry.descriptor(named: proto.outputType)!
    }

    fileprivate func bind(service: ServiceDescriptor, registry: Registry) {
        self._service = service
    }
}

private final class Registry {
    private var fileMap = [String: FileDescriptor]()
    private var messageMap = [String: Descriptor]()
    private var enumMap = [String: EnumDescriptor]()
    private var serviceMap = [String: ServiceDescriptor]()

    init() {}

    func register(file: FileDescriptor) {
        fileMap[file.name] = file
    }
    func register(message: Descriptor) {
        messageMap[".\(message.fullName)"] = message
    }
    func register(enum e: EnumDescriptor) {
        enumMap[".\(e.fullName)"] = e
    }
    func register(service: ServiceDescriptor) {
        serviceMap[".\(service.fullName)"] = service
    }

    func fileDescriptor(named name: String) -> FileDescriptor? {
        fileMap[name]
    }
    func descriptor(named fullName: String) -> Descriptor? {
        messageMap[fullName]
    }
    func enumDescriptor(named fullName: String) -> EnumDescriptor? {
        enumMap[fullName]
    }
    func serviceDescriptor(named fullName: String) -> ServiceDescriptor? {
        serviceMap[fullName]
    }
}

private struct UnownedBox<T: AnyObject> {
    unowned let value: T
}
