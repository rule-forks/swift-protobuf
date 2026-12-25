// A value of the generator, made before it is spelled as binary, JSON or text.

indirect enum Node {
    case signed(Int64)
    case unsigned(UInt64)
    case real(Double)
    case truth(Bool)
    case string(String)
    case bytes([UInt8])
    case enumeration(Int)
    case message([(Field, Node)])
    case entry(Node, Node)
    case time(Int64, Int64, String)
    case paths([String])
    case object([(String, Node)])
    case array([Node])
    case packed(String, Node)
    case nothing

    var isNested: Bool {
        switch self {
        case .message, .entry, .time, .paths, .object, .array, .packed: true
        default: false
        }
    }

    static let signeds: [Int64] = [
        0, 1, -1, 2, 63, 64, -64, -65, 127, 128, 300, -300, 8191, 8192, 16383, 16384, 2_097_151, 2_097_152, 268_435_455, 268_435_456,
        Int64(Int32.max), Int64(Int32.min), Int64(Int32.max) + 1, Int64(Int32.min) - 1, Int64(UInt32.max), 1 << 53, (1 << 53) + 1,
        Int64.max, Int64.min,
    ]

    static let unsigneds: [UInt64] = [
        0, 1, 127, 128, 16383, 16384, UInt64(Int32.max), UInt64(Int32.max) + 1, UInt64(UInt32.max), UInt64(UInt32.max) + 1,
        1 << 53, UInt64(Int64.max), UInt64(Int64.max) + 1, UInt64.max - 1, UInt64.max,
    ]

    static let reals: [Double] = [
        0, -0.0, 1, -1, 1.5, 0.1, 100, 1e10, 1e-10, 3.4028234e38, 3.5e38, 1.7976931348623157e308, 5e-324, .infinity, -.infinity, .nan,
        16_777_217, 9_007_199_254_740_993,
    ]

    static let strings = [
        "", "a", "hello", "a b", "\"", "\\", "/", "\n\t\r", "\u{1}\u{1f}\u{7f}", "é", "日本", "\u{2028}\u{2029}", "😀", "\u{feff}x",
        "1", "true", "null", "NaN", "Infinity", "foo_bar", "fooBar",
    ]

    static func scalar(_ kind: Kind, _ random: inout Random) -> Node {
        switch kind {
        case .int32, .sint32, .sfixed32:
            return .signed(Int64(Int32(truncatingIfNeeded: integer(&random))))

        case .int64, .sint64, .sfixed64:
            return .signed(integer(&random))

        case .uint32, .fixed32:
            return .unsigned(UInt64(UInt32(truncatingIfNeeded: unsigned(&random))))

        case .uint64, .fixed64:
            return .unsigned(unsigned(&random))

        case .float, .double:
            return .real(random.chance(70) ? random.pick(reals) : Double(random.number(-100_000...100_000)) / 128)

        case .bool:
            return .truth(random.chance(60))

        case .string:
            return .string(text(&random))

        case .bytes:
            return .bytes((0..<random.number(0...random.pick([3, 8, 40]))).map { _ in UInt8(truncatingIfNeeded: random.next()) })

        case .enumeration:
            return .enumeration(random.pick([0, 1, 2, -1, 7, 4, 5, 6]))

        default:
            return .nothing
        }
    }

    static func integer(_ random: inout Random) -> Int64 {
        random.chance(60) ? random.pick(signeds) : Int64(truncatingIfNeeded: random.next()) >> Int64(random.number(0...62))
    }

    static func unsigned(_ random: inout Random) -> UInt64 {
        random.chance(60) ? random.pick(unsigneds) : random.next() >> UInt64(random.number(0...63))
    }

    static func text(_ random: inout Random) -> String {
        random.chance(70) ? random.pick(strings) : (0..<random.number(1...4)).map { _ in random.pick(strings) }.joined()
    }

    static func message(_ schema: Schema.Message, _ random: inout Random, depth: Int = 0) -> [(Field, Node)] {
        let count = depth == 0 ? random.number(0...random.pick([1, 3, 6, 12])) : random.number(0...2)
        return (0..<count).map { _ in
            let field = random.pick(schema.fields)
            return (field, node(field.kind, &random, depth: depth))
        }
    }

    static func node(_ kind: Kind, _ random: inout Random, depth: Int) -> Node {
        switch kind {
        case .message(let schema), .group(let schema):
            return .message(depth < 3 ? message(schema, &random, depth: depth + 1) : [])

        case .map(let key, let value):
            return .entry(node(key, &random, depth: depth + 1), node(value, &random, depth: depth + 1))

        case .wrapper(let wrapped):
            return scalar(wrapped, &random)

        case .duration:
            let seconds = random.pick([0, 1, -1, 3600, 315_576_000_000, -315_576_000_000, 315_576_000_001, -315_576_000_001] as [Int64])
            return .time(seconds, nanos(&random), "duration")

        case .timestamp:
            let seconds = random.pick(
                [0, 1, -1, 951_782_400, 1_700_000_000, -62_135_596_800, -62_135_596_801, 253_402_300_799, 253_402_300_800] as [Int64]
            )
            return .time(random.chance(30) ? Int64(random.number(-70_000_000...70_000_000)) * 977 : seconds, nanos(&random), "timestamp")

        case .fieldMask:
            let paths = ["", "a", "foo_bar", "fooBar", "foo.bar_baz", "foo_3_bar", "_a", "a__b", "A", "a_", "x.y.z"]
            return .paths((0..<random.number(0...3)).map { _ in random.pick(paths) })

        case .structure:
            return .object((0..<random.number(0...3)).map { _ in (random.pick(strings), node(.value, &random, depth: depth + 1)) })

        case .list:
            return .array((0..<random.number(0...3)).map { _ in node(.value, &random, depth: depth + 1) })

        case .value:
            switch random.number(0...(depth < 3 ? 5 : 3)) {
            case 0: return .nothing
            case 1: return .truth(random.chance(50))
            case 2: return scalar(.double, &random)
            case 3: return scalar(.string, &random)
            case 4: return node(.structure, &random, depth: depth)
            default: return node(.list, &random, depth: depth)
            }

        case .any:
            let name = random.pick(["Duration", "Timestamp", "StringValue", "BytesValue", "Int64Value", "Value", "Empty", "Missing"])
            let inner: Kind =
                switch name {
                case "Duration": .duration
                case "Timestamp": .timestamp
                case "StringValue": .wrapper(.string)
                case "BytesValue": .wrapper(.bytes)
                case "Int64Value": .wrapper(.int64)
                case "Value": .value
                default: .null
                }
            return .packed(name, node(inner, &random, depth: depth + 1))

        case .null:
            return .nothing

        default:
            return scalar(kind, &random)
        }
    }

    static func nanos(_ random: inout Random) -> Int64 {
        random.pick([0, 1, -1, 1000, 1_000_000, 10_000_000, 100_000_000, 123_456_789, 999_999_999, -999_999_999, 1_000_000_000])
    }
}
