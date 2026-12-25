import SwiftProtobuf

struct Refused: Error, CustomStringConvertible {
    let description: String
}

enum Reading {
    static func plain(_ input: Input) throws -> String {
        try input.isProto2
            ? read(SwiftProtoTesting_TestAllTypes.self, input.form, ignoring: false)
            : read(SwiftProtoTesting_Test3_TestAllTypesProto3.self, input.form, ignoring: false)
    }

    static func options(_ input: Input) throws -> String {
        try input.isProto2
            ? read(SwiftProtoTesting_TestAllTypes.self, input.form, ignoring: true)
            : read(SwiftProtoTesting_Test3_TestAllTypesProto3.self, input.form, ignoring: true)
    }

    static func read<Value: Message>(_: Value.Type, _ form: Input.Form, ignoring: Bool) throws -> String {
        let message: Value
        var json = JSONDecodingOptions()
        json.ignoreUnknownFields = ignoring
        var binary = BinaryDecodingOptions()
        binary.discardUnknownFields = ignoring
        var format = TextFormatDecodingOptions()
        format.ignoreUnknownFields = ignoring
        format.ignoreUnknownExtensionFields = ignoring
        do {
            switch form {
            case .binary(let bytes): message = try Value(serializedBytes: bytes, partial: ignoring, options: binary)
            case .json(let text): message = try Value(jsonString: text, options: json)
            case .format(let text): message = try Value(textFormatString: text, options: format)
            }
        } catch {
            throw Refused(description: described(error))
        }
        return written(message, withOptions: ignoring)
    }

    static func written(_ message: some Message, withOptions: Bool) -> String {
        var json = JSONEncodingOptions()
        json.useDeterministicOrdering = true
        json.preserveProtoFieldNames = withOptions
        json.alwaysPrintEnumsAsInts = withOptions
        json.alwaysPrintInt64sAsNumbers = withOptions
        var binary = BinaryEncodingOptions()
        binary.useDeterministicOrdering = true
        return [
            "message \(message.textFormatString())",
            "bytes \(given { try message.serializedBytes(partial: true, options: binary) as [UInt8] })",
            "JSON \(given { try message.jsonString(options: json) })",
        ].joined(separator: "\n")
    }

    static func given<Value>(_ body: () throws -> Value) -> String {
        do {
            return "\(try body())"
        } catch {
            return "refused \(described(error))"
        }
    }

    // Where an error holds the place in the library's sources that threw it, the line is the library's layout.
    static func described(_ error: any Error) -> String {
        "\(type(of: error)).\(error)".replacing(#/line: \d+/#, with: "line")
    }

    static func wellKnown(_ input: Input) throws -> String {
        let (name, json) = input.wellKnown
        switch name {
        case "Timestamp": return try read(Google_Protobuf_Timestamp.self, .json(json), ignoring: false)
        case "Duration": return try read(Google_Protobuf_Duration.self, .json(json), ignoring: false)
        case "BytesValue": return try read(Google_Protobuf_BytesValue.self, .json(json), ignoring: false)
        case "FieldMask": return try read(Google_Protobuf_FieldMask.self, .json(json), ignoring: false)
        case "Value": return try read(Google_Protobuf_Value.self, .json(json), ignoring: false)
        case "Any": return try read(Google_Protobuf_Any.self, .json(json), ignoring: false)
        case "Int64Value": return try read(Google_Protobuf_Int64Value.self, .json(json), ignoring: false)
        default: return try read(Google_Protobuf_DoubleValue.self, .json(json), ignoring: false)
        }
    }
}
