// Sources/SwiftProtobuf/Message.swift - Message support
//
// Copyright (c) 2014 - 2016 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//

// Changed by rule-forks from the original. The changes are in the history of this repository.

@preconcurrency
public protocol Message: Sendable, CustomDebugStringConvertible {
    init()

    static var protoMessageName: String { get }

    var isInitialized: Bool { get }

    var unknownFields: UnknownStorage { get set }

    mutating func decodeMessage<D: Decoder>(decoder: inout D) throws

    func traverse<V: Visitor>(visitor: inout V) throws

    func hash(into hasher: inout Hasher)

    func isEqualTo(message: any Message) -> Bool
}

extension Message {
    public var isInitialized: Bool {
        true
    }

    public func hash(into hasher: inout Hasher) {
        var visitor = HashVisitor(hasher)
        try? traverse(visitor: &visitor)
        hasher = visitor.hasher
    }

    public var debugDescription: String {
        #if DEBUG
            let className = String(reflecting: type(of: self))
            let header = "\(className):\n"
            return header + textFormatString()
        #else
            return String(reflecting: type(of: self))
        #endif
    }

    public static func with(
        _ populator: (inout Self) throws -> Void
    ) rethrows -> Self {
        var message = Self()
        try populator(&message)
        return message
    }
}

@preconcurrency
public protocol _MessageImplementationBase: Message, Hashable {

    func _protobuf_generated_isEqualTo(other: Self) -> Bool
}

extension _MessageImplementationBase {
    public func isEqualTo(message: any Message) -> Bool {
        guard let other = message as? Self else {
            return false
        }
        return self == other
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs._protobuf_generated_isEqualTo(other: rhs)
    }

    public func _protobuf_generated_isEqualTo(other: Self) -> Bool {
        self == other
    }
}
