// Sources/SwiftProtobuf/Google_Protobuf_Any+Registry.swift - Registry for JSON support
//
// Copyright (c) 2014 - 2017 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------
///
/// Support for registering and looking up Message types. Used
/// in support of Google_Protobuf_Any.
///
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

#if !os(WASI)
    #if canImport(Dispatch)
        import Dispatch
        private let knownTypesQueue =
            DispatchQueue(
                label: "org.swift.protobuf.typeRegistry",
                attributes: .concurrent
            )
    #endif
#endif

internal func buildTypeURL(forMessage message: any Message, typePrefix: String) -> String {
    var url = typePrefix
    let needsSlash = typePrefix.isEmpty || typePrefix.last != "/"
    if needsSlash {
        url += "/"
    }
    return url + typeName(fromMessage: message)
}

internal func typeName(fromMessage message: any Message) -> String {
    let messageType = type(of: message)
    return messageType.protoMessageName
}

internal func typeName(fromURL s: String) -> String {
    var typeStart = s.startIndex
    var i = typeStart
    while i < s.endIndex {
        let c = s[i]
        i = s.index(after: i)
        if c == "/" {
            typeStart = i
        }
    }

    return String(s[typeStart..<s.endIndex])
}

private final class UnsafeMutableTransferBox<Wrapped> {
    var wrappedValue: Wrapped
    init(_ wrappedValue: Wrapped) {
        self.wrappedValue = wrappedValue
    }
}

extension UnsafeMutableTransferBox: @unchecked Sendable {}

private let knownTypes: UnsafeMutableTransferBox<[String: any Message.Type]> = .init([
    "google.protobuf.Any": Google_Protobuf_Any.self,
    "google.protobuf.BoolValue": Google_Protobuf_BoolValue.self,
    "google.protobuf.BytesValue": Google_Protobuf_BytesValue.self,
    "google.protobuf.DoubleValue": Google_Protobuf_DoubleValue.self,
    "google.protobuf.Duration": Google_Protobuf_Duration.self,
    "google.protobuf.Empty": Google_Protobuf_Empty.self,
    "google.protobuf.FieldMask": Google_Protobuf_FieldMask.self,
    "google.protobuf.FloatValue": Google_Protobuf_FloatValue.self,
    "google.protobuf.Int32Value": Google_Protobuf_Int32Value.self,
    "google.protobuf.Int64Value": Google_Protobuf_Int64Value.self,
    "google.protobuf.ListValue": Google_Protobuf_ListValue.self,
    "google.protobuf.StringValue": Google_Protobuf_StringValue.self,
    "google.protobuf.Struct": Google_Protobuf_Struct.self,
    "google.protobuf.Timestamp": Google_Protobuf_Timestamp.self,
    "google.protobuf.UInt32Value": Google_Protobuf_UInt32Value.self,
    "google.protobuf.UInt64Value": Google_Protobuf_UInt64Value.self,
    "google.protobuf.Value": Google_Protobuf_Value.self,
])

extension Google_Protobuf_Any {

    @discardableResult public static func register(messageType: any Message.Type) -> Bool {
        let messageTypeName = messageType.protoMessageName
        guard !messageTypeName.isEmpty else {
            return false
        }
        var result: Bool = false
        execute(flags: .barrier) {
            if let alreadyRegistered = knownTypes.wrappedValue[messageTypeName] {
                result = alreadyRegistered == messageType
            } else {
                knownTypes.wrappedValue[messageTypeName] = messageType
                result = true
            }
        }

        return result
    }

    public static func messageType(forTypeURL url: String) -> (any Message.Type)? {
        let messageTypeName = typeName(fromURL: url)
        return messageType(forMessageName: messageTypeName)
    }

    public static func messageType(forMessageName name: String) -> (any Message.Type)? {
        var result: (any Message.Type)?
        execute(flags: .none) {
            result = knownTypes.wrappedValue[name]
        }
        return result
    }

}

private enum DispatchFlags {
    case barrier
    case none
}

private func execute(flags: DispatchFlags, _ closure: () -> Void) {
    #if !os(WASI)
        switch flags {
        case .barrier:
            knownTypesQueue.sync(flags: .barrier) {
                closure()
            }

        case .none:
            knownTypesQueue.sync {
                closure()
            }
        }
    #else
        closure()
    #endif
}
