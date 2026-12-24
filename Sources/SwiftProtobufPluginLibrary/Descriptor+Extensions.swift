// Sources/SwiftProtobufPluginLibrary/Descriptor+Extensions.swift - Additions to Descriptor
//
// Copyright (c) 2014 - 2017 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

public import Foundation
public import SwiftProtobuf

extension FileDescriptor: ProvidesSourceCodeLocation {
    public var sourceCodeInfoLocation: Google_Protobuf_SourceCodeInfo.Location? {
        sourceCodeInfoLocation(path: IndexPath())
    }
}

extension Descriptor: ProvidesLocationPath, ProvidesSourceCodeLocation, TypeOrFileProvidesDeprecationComment {
    public func getLocationPath(path: inout IndexPath) {
        if let containingType {
            containingType.getLocationPath(path: &path)
            path.append(Google_Protobuf_DescriptorProto.FieldNumbers.nestedType)
        } else {
            path.append(Google_Protobuf_FileDescriptorProto.FieldNumbers.messageType)
        }
        path.append(index)
    }

    public var typeName: String { "message" }
    public var isDeprecated: Bool { options.deprecated }
}

extension Descriptor.ExtensionRange: ProvidesLocationPath, ProvidesSourceCodeLocation {
    public func getLocationPath(path: inout IndexPath) {
        containingType.getLocationPath(path: &path)
        path.append(Google_Protobuf_DescriptorProto.FieldNumbers.extensionRange)
        path.append(index)
    }
}

extension EnumDescriptor: ProvidesLocationPath, ProvidesSourceCodeLocation, TypeOrFileProvidesDeprecationComment {
    public func getLocationPath(path: inout IndexPath) {
        if let containingType {
            containingType.getLocationPath(path: &path)
            path.append(Google_Protobuf_DescriptorProto.FieldNumbers.enumType)
        } else {
            path.append(Google_Protobuf_FileDescriptorProto.FieldNumbers.enumType)
        }
        path.append(index)
    }

    public var typeName: String { "enum" }
    public var isDeprecated: Bool { options.deprecated }
}

extension EnumValueDescriptor: ProvidesLocationPath, ProvidesSourceCodeLocation, SimpleProvidesDeprecationComment {
    public func getLocationPath(path: inout IndexPath) {
        enumType.getLocationPath(path: &path)
        path.append(Google_Protobuf_EnumDescriptorProto.FieldNumbers.value)
        path.append(index)
    }

    public var typeName: String { "enum value" }
    public var isDeprecated: Bool { options.deprecated }
}

extension OneofDescriptor: ProvidesLocationPath, ProvidesSourceCodeLocation {
    public func getLocationPath(path: inout IndexPath) {
        containingType.getLocationPath(path: &path)
        path.append(Google_Protobuf_DescriptorProto.FieldNumbers.oneofDecl)
        path.append(index)
    }
}

extension FieldDescriptor: ProvidesLocationPath, ProvidesSourceCodeLocation, ProvidesDeprecationComment {
    public func getLocationPath(path: inout IndexPath) {
        if isExtension {
            if let extensionScope {
                extensionScope.getLocationPath(path: &path)
                path.append(Google_Protobuf_DescriptorProto.FieldNumbers.extension)
            } else {
                path.append(Google_Protobuf_FileDescriptorProto.FieldNumbers.extension)
            }
        } else {
            containingType.getLocationPath(path: &path)
            path.append(Google_Protobuf_DescriptorProto.FieldNumbers.field)
        }
        path.append(index)
    }

    public func deprecationComment(commentPrefix: String) -> String {
        if options.deprecated {
            return
                "\(commentPrefix) NOTE: This \(isExtension ? "extension field" : "field") was marked as deprecated in the .proto file.\n"
        }
        if isExtension && file.options.deprecated {
            return
                "\(commentPrefix) NOTE: The whole .proto file that defined this extension field was marked as deprecated.\n"
        }
        return String()
    }

    static func isPackable(type: Google_Protobuf_FieldDescriptorProto.TypeEnum) -> Bool {
        switch type {
        case .string, .group, .message, .bytes:
            return false

        default:
            return true
        }
    }

    var namingBase: String { isGroupLike ? messageType!.name : name }

    @available(*, deprecated, message: "Please open a GitHub issue if you think functionality is missing.")
    public var internal_isGroupLike: Bool { isGroupLike }

    package var isGroupLike: Bool {
        guard type == .group else {
            return false
        }
        let messageType = messageType!

        guard name == messageType.name.lowercased() else {
            return false
        }

        guard isExtension else {
            return messageType.containingType === containingType
        }
        guard extensionScope == nil else {
            return messageType.containingType === extensionScope
        }
        return messageType.file === file && messageType.containingType == nil
    }
}

extension ServiceDescriptor: ProvidesLocationPath, ProvidesSourceCodeLocation, TypeOrFileProvidesDeprecationComment {
    public func getLocationPath(path: inout IndexPath) {
        path.append(Google_Protobuf_FileDescriptorProto.FieldNumbers.service)
        path.append(index)
    }

    public var typeName: String { "service" }
    public var isDeprecated: Bool { options.deprecated }
}

extension MethodDescriptor: ProvidesLocationPath, ProvidesSourceCodeLocation, SimpleProvidesDeprecationComment {
    public func getLocationPath(path: inout IndexPath) {
        service.getLocationPath(path: &path)
        path.append(Google_Protobuf_ServiceDescriptorProto.FieldNumbers.method)
        path.append(index)
    }

    public var typeName: String { "method" }
    public var isDeprecated: Bool { options.deprecated }
}
