// One input: a test message of proto3 or proto2 in one of the three forms, or a well-known type's JSON.

struct Input {
    enum Form {
        case binary([UInt8])
        case json(String)
        case format(String)
    }

    let isProto2: Bool
    let form: Form
    let wellKnown: (name: String, json: String)

    var text: String {
        let message = isProto2 ? "proto2" : "proto3"
        let spelled =
            switch form {
            case .binary(let bytes): "binary \(bytes.map { String($0, radix: 16) }.joined(separator: " "))"
            case .json(let json): "JSON \(json)"
            case .format(let format): "text \(format)"
            }
        return "\(message) \(spelled); \(wellKnown.name) \(wellKnown.json)"
    }

    init(_ random: inout Random) {
        isProto2 = random.chance(30)
        let fields = Node.message(isProto2 ? Schema.proto2 : Schema.proto3, &random)
        let isAltered = random.chance(35)
        switch random.number(0...9) {
        case 0...3:
            let bytes = Binary.message(fields, &random)
            form = .binary(isAltered ? Binary.alter(bytes, &random) : bytes)

        case 4...7:
            let json = JSON.object(fields, &random)
            form = .json(isAltered ? JSON.alter(json, &random) : json)

        default:
            let format = Text.message(fields, &random)
            form = .format(isAltered ? JSON.alter(format, &random) : format)
        }

        let kind = random.pick(["Timestamp", "Duration", "BytesValue", "FieldMask", "Value", "Any", "Int64Value", "DoubleValue"])
        let value: Kind =
            switch kind {
            case "Timestamp": .timestamp
            case "Duration": .duration
            case "BytesValue": .wrapper(.bytes)
            case "FieldMask": .fieldMask
            case "Value": .value
            case "Any": .any
            case "Int64Value": .wrapper(.int64)
            default: .wrapper(.double)
            }
        var json = JSON.spelled(value, Node.node(value, &random, depth: 1), &random)
        if random.chance(20) { json = JSON.alter(json, &random) }
        wellKnown = (kind, json)
    }
}
