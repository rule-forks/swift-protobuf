// Sources/SwiftProtobuf/AnyMessageStorage.swift - Custom storage for Any WKT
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
/// Hand written storage class for Google_Protobuf_Any to support on demand
/// transforms between the formats.
///
// -----------------------------------------------------------------------------

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

private func serializeAnyJSON(
    for message: any Message,
    typeURL: String,
    options: JSONEncodingOptions
) throws -> String {
    var visitor = try JSONEncodingVisitor(type: type(of: message), options: options)
    visitor.startObject(message: message)
    visitor.encodeField(name: "@type", stringValue: typeURL)
    if let value = message as? Google_Protobuf_Value, value.kind == nil {
    } else if let m = message as? (any _CustomJSONCodable) {
        let value = try m.encodedJSONString(options: options)
        visitor.encodeField(name: "value", jsonText: value)
    } else {
        try message.traverse(visitor: &visitor)
    }
    visitor.endObject()
    return visitor.stringResult
}

private func emitVerboseTextForm(visitor: inout TextFormatEncodingVisitor, message: any Message, typeURL: String) {
    let url: String
    if typeURL.isEmpty {
        url = buildTypeURL(forMessage: message, typePrefix: defaultAnyTypeURLPrefix)
    } else {
        url = typeURL
    }
    visitor.visitAnyVerbose(value: message, typeURL: url)
}

private func hasNonEmptyTypeURLPrefixAndName(_ typeURL: String) -> Bool {
    let utf8 = typeURL.utf8
    guard let lastSlash = utf8.lastIndex(of: UInt8(ascii: "/")),
        utf8[utf8.startIndex] != UInt8(ascii: "/"),
        utf8.index(after: lastSlash) < utf8.endIndex
    else {
        return false
    }
    return true
}

private func canUseVerboseTextForm(typeURL: String) -> Bool {
    func isHexDigit(_ c: UInt8?) -> Bool {
        guard let c else { return false }
        return (c >= UInt8(ascii: "0") && c <= UInt8(ascii: "9"))
            || (c >= UInt8(ascii: "a") && c <= UInt8(ascii: "f"))
            || (c >= UInt8(ascii: "A") && c <= UInt8(ascii: "F"))
    }
    guard hasNonEmptyTypeURLPrefixAndName(typeURL) else {
        return false
    }
    var bytes = typeURL.utf8.makeIterator()
    while let c = bytes.next() {
        switch c {
        case UInt8(ascii: "a")...UInt8(ascii: "z"),
            UInt8(ascii: "A")...UInt8(ascii: "Z"),
            UInt8(ascii: "0")...UInt8(ascii: "9"):
            continue

        case UInt8(ascii: "%"):
            guard isHexDigit(bytes.next()), isHexDigit(bytes.next()) else {
                return false
            }

        default:
            guard "_.-~!$&()*=+,;/".utf8.contains(c) else {
                return false
            }
        }
    }
    return true
}

private func asJSONObject(body: [UInt8]) -> Data {
    let asciiOpenCurlyBracket = UInt8(ascii: "{")
    let asciiCloseCurlyBracket = UInt8(ascii: "}")

    var result = Data()
    result.reserveCapacity(body.count + 2)
    result.append(asciiOpenCurlyBracket)
    result.append(contentsOf: body)
    result.append(asciiCloseCurlyBracket)
    return result
}

private func unpack(
    contentJSON: [UInt8],
    extensions: any ExtensionMap,
    options: JSONDecodingOptions,
    as messageType: any Message.Type
) throws -> any Message {
    guard messageType is any _CustomJSONCodable.Type else {
        let contentJSONAsObject = asJSONObject(body: contentJSON)
        return try messageType.init(jsonUTF8Bytes: contentJSONAsObject, extensions: extensions, options: options)
    }

    var value: String?
    try contentJSON.withUnsafeBytes { (body: UnsafeRawBufferPointer) in
        if body.count > 0 {
            var scanner = unsafe JSONScanner(source: body, options: options, extensions: extensions)
            while !scanner.complete {
                let key = try scanner.nextQuotedString()
                try scanner.skipRequiredColon()
                if key == "value" {
                    guard value == nil else {
                        throw AnyUnpackError.malformedWellKnownTypeJSON
                    }
                    value = try scanner.skip()
                } else if options.ignoreUnknownFields {
                    let _ = try scanner.skip()
                } else {
                    throw AnyUnpackError.malformedWellKnownTypeJSON
                }
                if !scanner.complete {
                    try scanner.skipRequiredComma()
                }
            }
        }
    }
    guard options.messageDepthLimit > 1 else {
        throw JSONDecodingError.messageDepthLimit
    }
    guard let value else {
        return messageType.init()
    }
    var nestedOptions = options
    nestedOptions.messageDepthLimit -= 1
    return try messageType.init(jsonString: value, extensions: extensions, options: nestedOptions)
}

internal class AnyMessageStorage {
    var _typeURL = String()
    var _value: Data {
        get {
            switch state {
            case .binary(let value):
                return value

            case .message(let message):
                do {
                    return try message.serializedBytes(partial: true)
                } catch {
                    return Data()
                }

            case .contentJSON(let contentJSON, let options):
                guard let messageType = Google_Protobuf_Any.messageType(forTypeURL: _typeURL) else {
                    return Data()
                }
                do {
                    let m = try unpack(
                        contentJSON: contentJSON,
                        extensions: SimpleExtensionMap(),
                        options: options,
                        as: messageType
                    )
                    return try m.serializedBytes(partial: true)
                } catch {
                    return Data()
                }
            }
        }
        set {
            state = .binary(newValue)
        }
    }

    internal func traverseForBinaryEncoding<V: Visitor>(
        visitor: inout V,
        unknownFields: UnknownStorage,
        visitValue: (inout V, any Message, Int) throws -> Void
    ) throws -> Bool {
        let valueMessage: any Message
        switch state {
        case .binary:
            return false

        case .message(let message):
            valueMessage = message

        case .contentJSON(let contentJSON, let options):
            guard let messageType = Google_Protobuf_Any.messageType(forTypeURL: _typeURL) else {
                throw BinaryEncodingError.anyTranscodeFailure
            }
            do {
                valueMessage = try unpack(
                    contentJSON: contentJSON,
                    extensions: SimpleExtensionMap(),
                    options: options,
                    as: messageType
                )
            } catch {
                throw BinaryEncodingError.anyTranscodeFailure
            }
        }
        if !_typeURL.isEmpty {
            try visitor.visitSingularStringField(value: _typeURL, fieldNumber: 1)
        }
        let valueSize = try BinaryEncodingSizeVisitor.serializedSize(of: valueMessage)
        if valueSize > 0 {
            try visitValue(&visitor, valueMessage, valueSize)
        }
        try unknownFields.traverse(visitor: &visitor)
        return true
    }

    enum InternalState {
        case binary(Data)
        case message(any Message)
        case contentJSON([UInt8], JSONDecodingOptions)
    }
    var state: InternalState = .binary(Data()) {
        didSet {
            _binaryRemainingDepth = nil
        }
    }
    var _binaryRemainingDepth: Int?

    internal func recordDecodedBinaryDepthBudget(_ budget: Int) {
        guard unsafe self !== AnyMessageStorage.defaultInstance else { return }
        if case .binary = state {
            _binaryRemainingDepth = budget
        }
    }

    nonisolated(unsafe) static let defaultInstance = AnyMessageStorage()

    private init() {}

    init(copying source: AnyMessageStorage) {
        _typeURL = source._typeURL
        state = source.state
        _binaryRemainingDepth = source._binaryRemainingDepth
    }

    func isA<M: Message>(_ type: M.Type) -> Bool {
        if _typeURL.isEmpty {
            return false
        }
        let encodedType = typeName(fromURL: _typeURL)
        return encodedType == M.protoMessageName
    }

    func unpackTo<M: Message>(
        target: inout M,
        extensions: (any ExtensionMap)?,
        options: BinaryDecodingOptions
    ) throws {
        guard isA(M.self) else {
            throw AnyUnpackError.typeMismatch
        }

        switch state {
        case .binary(let data):
            var unpackOptions = options
            if let remainingDepth = _binaryRemainingDepth, remainingDepth < unpackOptions.messageDepthLimit {
                unpackOptions.messageDepthLimit = remainingDepth
            }
            guard unpackOptions.messageDepthLimit > 0 else {
                throw BinaryDecodingError.messageDepthLimit
            }
            target = try M(serializedBytes: data, extensions: extensions, partial: true, options: unpackOptions)

        case .message(let msg):
            if let message = msg as? M {
                target = message
            } else {
                let bytes: [UInt8] = try msg.serializedBytes(partial: true)
                target = try M(serializedBytes: bytes, extensions: extensions, partial: true)
            }

        case .contentJSON(let contentJSON, let options):
            target =
                try unpack(
                    contentJSON: contentJSON,
                    extensions: extensions ?? SimpleExtensionMap(),
                    options: options,
                    as: M.self
                ) as! M
        }
    }

    func preTraverse() throws {
        switch state {
        case .binary:
            break

        case .message:
            break

        case .contentJSON(let contentJSON, let options):
            guard let messageType = Google_Protobuf_Any.messageType(forTypeURL: _typeURL) else {
                throw BinaryEncodingError.anyTranscodeFailure
            }
            do {
                _ = try unpack(
                    contentJSON: contentJSON,
                    extensions: SimpleExtensionMap(),
                    options: options,
                    as: messageType
                )
            } catch {
                throw BinaryEncodingError.anyTranscodeFailure
            }
        }
    }

    #if FieldMaskUtilities
        internal func serializedContentJSONBytes(
            contentJSON: [UInt8],
            options: JSONDecodingOptions
        ) throws -> Data {
            guard let messageType = Google_Protobuf_Any.messageType(forTypeURL: _typeURL) else {
                throw BinaryEncodingError.anyTranscodeFailure
            }
            do {
                let m = try unpack(
                    contentJSON: contentJSON,
                    extensions: SimpleExtensionMap(),
                    options: options,
                    as: messageType
                )
                return try m.serializedBytes(partial: true)
            } catch {
                throw BinaryEncodingError.anyTranscodeFailure
            }
        }
    #endif
}

extension AnyMessageStorage {
    func decodeTextFormat(typeURL url: String, decoder: inout TextFormatDecoder) throws {
        guard hasNonEmptyTypeURLPrefixAndName(url),
            let messageType = Google_Protobuf_Any.messageType(forTypeURL: url)
        else {
            throw TextFormatDecodingError.malformedText
        }
        _ = decoder.scanner.skipOptionalColon()
        let terminator = try decoder.scanner.skipObjectStart()
        var subDecoder = try TextFormatDecoder(
            messageType: messageType,
            scanner: decoder.scanner,
            terminator: terminator
        )
        let decodedMessage: any Message
        if messageType == Google_Protobuf_Any.self {
            var any = Google_Protobuf_Any()
            try any.decodeTextFormat(decoder: &subDecoder)
            decodedMessage = any
        } else {
            var m = messageType.init()
            try m.decodeMessage(decoder: &subDecoder)
            decodedMessage = m
        }
        decoder.scanner = subDecoder.scanner
        _typeURL = url
        state = .message(decodedMessage)
    }

    internal func textTraverse(visitor: inout TextFormatEncodingVisitor) {
        switch state {
        case .binary(let valueData):
            let effectiveBudget =
                _binaryRemainingDepth.map { min(visitor.recursionBudget, $0) } ?? visitor.recursionBudget
            if effectiveBudget > 0,
                canUseVerboseTextForm(typeURL: _typeURL),
                let messageType = Google_Protobuf_Any.messageType(forTypeURL: _typeURL)
            {
                do {
                    var binaryOptions = BinaryDecodingOptions()
                    binaryOptions.messageDepthLimit = effectiveBudget
                    let m = try messageType.init(
                        serializedBytes: valueData,
                        partial: true,
                        options: binaryOptions
                    )
                    let savedBudget = visitor.recursionBudget
                    visitor.recursionBudget = effectiveBudget
                    emitVerboseTextForm(visitor: &visitor, message: m, typeURL: _typeURL)
                    visitor.recursionBudget = savedBudget
                    return
                } catch {
                }
            }
            if !_typeURL.isEmpty {
                try! visitor.visitSingularStringField(value: _typeURL, fieldNumber: 1)
            }
            if !valueData.isEmpty {
                try! visitor.visitSingularBytesField(value: valueData, fieldNumber: 2)
            }

        case .message(let msg):
            if visitor.recursionBudget > 0 && (_typeURL.isEmpty || canUseVerboseTextForm(typeURL: _typeURL)) {
                emitVerboseTextForm(visitor: &visitor, message: msg, typeURL: _typeURL)
            } else {
                let url =
                    _typeURL.isEmpty ? buildTypeURL(forMessage: msg, typePrefix: defaultAnyTypeURLPrefix) : _typeURL
                if !url.isEmpty {
                    try! visitor.visitSingularStringField(value: url, fieldNumber: 1)
                }
                let valueData = _value
                if !valueData.isEmpty {
                    try! visitor.visitSingularBytesField(value: valueData, fieldNumber: 2)
                }
            }

        case .contentJSON(let contentJSON, let options):
            if canUseVerboseTextForm(typeURL: _typeURL),
                let messageType = Google_Protobuf_Any.messageType(forTypeURL: _typeURL)
            {
                let isCustomCodable = messageType is any _CustomJSONCodable.Type
                let effectiveBudget = min(
                    visitor.recursionBudget,
                    isCustomCodable ? options.messageDepthLimit - 1 : options.messageDepthLimit
                )
                if effectiveBudget > 0 {
                    do {
                        var unpackOptions = options
                        unpackOptions.messageDepthLimit =
                            isCustomCodable ? effectiveBudget + 1 : effectiveBudget
                        let m = try unpack(
                            contentJSON: contentJSON,
                            extensions: SimpleExtensionMap(),
                            options: unpackOptions,
                            as: messageType
                        )
                        let savedBudget = visitor.recursionBudget
                        visitor.recursionBudget = effectiveBudget
                        emitVerboseTextForm(visitor: &visitor, message: m, typeURL: _typeURL)
                        visitor.recursionBudget = savedBudget
                        return
                    } catch {
                    }
                }
            }
            if !_typeURL.isEmpty {
                try! visitor.visitSingularStringField(value: _typeURL, fieldNumber: 1)
            }
            let contentJSONAsObject = asJSONObject(body: contentJSON)
            visitor.visitAnyJSONBytesField(value: contentJSONAsObject)
        }
    }
}

extension AnyMessageStorage {
    public func hash(into hasher: inout Hasher) {
        if !_typeURL.isEmpty {
            hasher.combine(_typeURL)
        }
    }

    func isEqualTo(other: AnyMessageStorage) -> Bool {
        if _typeURL != other._typeURL {
            return false
        }

        if case .message(let myMsg) = state, case .message(let otherMsg) = other.state,
            type(of: myMsg) == type(of: otherMsg)
        {
            return myMsg.isEqualTo(message: otherMsg)
        }

        if case .binary(let myValue) = state, case .binary(let otherValue) = other.state, myValue == otherValue {
            return true
        }

        if case .contentJSON(let myJSON, _) = state,
            case .contentJSON(let otherJSON, _) = other.state,
            myJSON == otherJSON
        {
            return true
        }

        return false
    }
}

extension AnyMessageStorage {
    fileprivate func isTypeURLValid() -> Bool {
        _typeURL.contains(where: { $0 == "/" })
    }

    func encodedJSONString(options: JSONEncodingOptions) throws -> String {
        guard options.recursionBudget > 0 else {
            throw JSONEncodingError.anyTranscodeFailure
        }
        switch state {
        case .binary(let valueData):
            if valueData.isEmpty && _typeURL.isEmpty {
                return "{}"
            }
            guard isTypeURLValid() else {
                if _typeURL.isEmpty {
                    throw SwiftProtobufError.JSONEncoding.emptyAnyTypeURL()
                }
                throw SwiftProtobufError.JSONEncoding.invalidAnyTypeURL(type_url: _typeURL)
            }
            let messageType = Google_Protobuf_Any.messageType(forTypeURL: _typeURL)
            if valueData.isEmpty && !(messageType is any _CustomJSONCodable.Type) {
                var jsonEncoder = JSONEncoder()
                jsonEncoder.startObject()
                jsonEncoder.startField(name: "@type")
                jsonEncoder.putStringValue(value: _typeURL)
                jsonEncoder.endObject()
                return jsonEncoder.stringResult
            }
            guard let messageType else {
                throw JSONEncodingError.anyTranscodeFailure
            }
            var nestedOptions = options
            nestedOptions.recursionBudget -= 1
            if let remainingDepth = _binaryRemainingDepth, remainingDepth < nestedOptions.recursionBudget {
                nestedOptions.recursionBudget = remainingDepth
            }
            guard nestedOptions.recursionBudget > 0 else {
                throw JSONEncodingError.anyTranscodeFailure
            }
            var binaryOptions = BinaryDecodingOptions()
            binaryOptions.messageDepthLimit = nestedOptions.recursionBudget
            guard
                let m = try? messageType.init(
                    serializedBytes: valueData,
                    partial: true,
                    options: binaryOptions
                )
            else {
                throw JSONEncodingError.anyTranscodeFailure
            }
            return try serializeAnyJSON(for: m, typeURL: _typeURL, options: nestedOptions)

        case .message(let msg):
            if !_typeURL.isEmpty && !isTypeURLValid() {
                throw SwiftProtobufError.JSONEncoding.invalidAnyTypeURL(type_url: _typeURL)
            }
            var nestedOptions = options
            nestedOptions.recursionBudget -= 1
            guard nestedOptions.recursionBudget > 0 else {
                throw JSONEncodingError.anyTranscodeFailure
            }
            let url = !_typeURL.isEmpty ? _typeURL : buildTypeURL(forMessage: msg, typePrefix: defaultAnyTypeURLPrefix)
            return try serializeAnyJSON(for: msg, typeURL: url, options: nestedOptions)

        case .contentJSON(let contentJSON, _):
            guard isTypeURLValid() else {
                if _typeURL.isEmpty {
                    throw SwiftProtobufError.JSONEncoding.emptyAnyTypeURL()
                }
                throw SwiftProtobufError.JSONEncoding.invalidAnyTypeURL(type_url: _typeURL)
            }
            var jsonEncoder = JSONEncoder()
            jsonEncoder.startObject()
            jsonEncoder.startField(name: "@type")
            jsonEncoder.putStringValue(value: _typeURL)
            if !contentJSON.isEmpty {
                jsonEncoder.append(staticText: ",")
                jsonEncoder.append(utf8Bytes: contentJSON)
            }
            jsonEncoder.endObject()
            return jsonEncoder.stringResult
        }
    }

    func decodeJSON(from decoder: inout JSONDecoder) throws {
        try decoder.scanner.skipRequiredObjectStart()
        _typeURL = String()
        state = .binary(Data())
        if decoder.scanner.skipOptionalObjectEnd() {
            return
        }

        var jsonEncoder = JSONEncoder()
        while true {
            let key = try decoder.scanner.nextQuotedString()
            try decoder.scanner.skipRequiredColon()
            if key == "@type" {
                let typeURL = try decoder.scanner.nextQuotedString()
                guard _typeURL.isEmpty else {
                    throw SwiftProtobufError.JSONDecoding.duplicateAnyTypeURL(
                        type_url: _typeURL,
                        duplicate_type_url: typeURL
                    )
                }
                _typeURL = typeURL
                guard isTypeURLValid() else {
                    throw SwiftProtobufError.JSONDecoding.invalidAnyTypeURL(type_url: _typeURL)
                }
            } else {
                jsonEncoder.startField(name: key)
                let keyValueJSON = try decoder.scanner.skip()
                jsonEncoder.append(text: keyValueJSON)
            }
            if decoder.scanner.skipOptionalObjectEnd() {
                if _typeURL.isEmpty {
                    throw SwiftProtobufError.JSONDecoding.emptyAnyTypeURL()
                }
                var updatedOptions = decoder.options
                updatedOptions.messageDepthLimit = decoder.scanner.recursionBudget
                state = .contentJSON(Array(jsonEncoder.dataResult), updatedOptions)
                return
            }
            try decoder.scanner.skipRequiredComma()
        }
    }
}
