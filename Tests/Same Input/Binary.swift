// The binary spelling of the generator's values, with its own varints, so that both sides read the same bytes.

enum Binary {
    static func varint(_ value: UInt64, _ random: inout Random) -> [UInt8] {
        var (value, bytes) = (value, [UInt8]())
        while value >= 0x80 {
            bytes.append(UInt8(truncatingIfNeeded: value) | 0x80)
            value >>= 7
        }
        bytes.append(UInt8(value))
        if random.chance(2) {
            bytes[bytes.count - 1] |= 0x80
            bytes += Array(repeating: 0x80, count: random.number(0...3)) + [random.pick([0, 0, 1, 2])]
        }
        return bytes
    }

    static func tag(_ number: Int, _ wire: Int, _ random: inout Random) -> [UInt8] {
        varint(UInt64(number) << 3 | UInt64(wire), &random)
    }

    static func delimited(_ number: Int, _ payload: [UInt8], _ random: inout Random) -> [UInt8] {
        tag(number, 2, &random) + varint(UInt64(payload.count), &random) + payload
    }

    static func little<Value: FixedWidthInteger>(_ value: Value) -> [UInt8] {
        (0..<(Value.bitWidth / 8)).map { UInt8(truncatingIfNeeded: value >> Value($0 * 8)) }
    }

    static func wire(_ kind: Kind) -> Int {
        switch kind {
        case .fixed64, .sfixed64, .double: 1
        case .fixed32, .sfixed32, .float: 5
        case .int32, .int64, .uint32, .uint64, .sint32, .sint64, .bool, .enumeration, .null: 0
        case .group: 3
        default: 2
        }
    }

    static func payload(_ kind: Kind, _ node: Node, _ random: inout Random) -> [UInt8] {
        switch (kind, node) {
        case (.sint32, .signed(let value)), (.sint64, .signed(let value)):
            return varint(UInt64(bitPattern: value << 1 ^ value >> 63), &random)

        case (.fixed32, .unsigned(let value)):
            return little(UInt32(truncatingIfNeeded: value))

        case (.fixed64, .unsigned(let value)):
            return little(value)

        case (.sfixed32, .signed(let value)):
            return little(Int32(truncatingIfNeeded: value))

        case (.sfixed64, .signed(let value)):
            return little(value)

        case (.float, .real(let value)):
            return little(Float(value).bitPattern)

        case (.double, .real(let value)):
            return little(value.bitPattern)

        case (_, .signed(let value)):
            return varint(UInt64(bitPattern: value), &random)

        case (_, .unsigned(let value)):
            return varint(value, &random)

        case (_, .truth(let value)):
            return varint(value ? (random.chance(10) ? random.pick([2, 256, UInt64.max]) : 1) : 0, &random)

        case (_, .enumeration(let value)):
            return varint(UInt64(bitPattern: Int64(value)), &random)

        default:
            return []
        }
    }

    static func field(_ field: Field, _ node: Node, _ random: inout Random) -> [UInt8] {
        value(field.number, field.kind, node, &random)
    }

    static func value(_ number: Int, _ kind: Kind, _ node: Node, _ random: inout Random) -> [UInt8] {
        switch (kind, node) {
        case (.group(let schema), .message(let fields)):
            _ = schema
            return tag(number, 3, &random) + message(fields, &random) + tag(number, 4, &random)

        case (.message, .message(let fields)):
            return delimited(number, message(fields, &random), &random)

        case (.map(let key, let kind), .entry(let first, let second)):
            var entry: [UInt8] = []
            if random.chance(92) { entry += value(1, key, first, &random) }
            if random.chance(92) { entry += value(2, kind, second, &random) }
            return delimited(number, entry, &random)

        case (.wrapper(let wrapped), _):
            return delimited(number, value(1, wrapped, node, &random), &random)

        case (.string, .string(let text)):
            return delimited(number, random.chance(3) ? [0xC3, 0x28] + Array(text.utf8) : Array(text.utf8), &random)

        case (.bytes, .bytes(let bytes)):
            return delimited(number, bytes, &random)

        case (_, .time(let seconds, let nanos, _)):
            let inner = value(1, .int64, .signed(seconds), &random) + value(2, .int32, .signed(nanos), &random)
            return delimited(number, inner, &random)

        case (_, .paths(let paths)):
            var inner: [UInt8] = []
            for path in paths { inner += delimited(1, Array(path.utf8), &random) }
            return delimited(number, inner, &random)

        case (.structure, .object(let members)):
            return delimited(number, structure(members, &random), &random)

        case (.list, .array(let elements)):
            return delimited(number, list(elements, &random), &random)

        case (.value, _):
            return delimited(number, boxed(node, &random), &random)

        case (.any, .packed(let name, let inner)):
            let url = "type.googleapis.com/google.protobuf.\(name)"
            var body: [UInt8] = []
            switch inner {
            case .time(let seconds, let nanos, _):
                body = value(1, .int64, .signed(seconds), &random) + value(2, .int32, .signed(nanos), &random)

            case .string(let text): body = value(1, .string, .string(text), &random)
            case .bytes(let bytes): body = value(1, .bytes, .bytes(bytes), &random)
            case .signed(let number): body = value(1, .int64, .signed(number), &random)
            default: body = boxed(inner, &random)
            }
            return delimited(number, delimited(1, Array(url.utf8), &random) + delimited(2, body, &random), &random)

        default:
            return tag(number, wire(kind), &random) + payload(kind, node, &random)
        }
    }

    static func structure(_ members: [(String, Node)], _ random: inout Random) -> [UInt8] {
        var bytes: [UInt8] = []
        for (key, member) in members {
            bytes += delimited(1, delimited(1, Array(key.utf8), &random) + delimited(2, boxed(member, &random), &random), &random)
        }
        return bytes
    }

    static func list(_ elements: [Node], _ random: inout Random) -> [UInt8] {
        var bytes: [UInt8] = []
        for element in elements { bytes += delimited(1, boxed(element, &random), &random) }
        return bytes
    }

    static func boxed(_ node: Node, _ random: inout Random) -> [UInt8] {
        switch node {
        case .truth(let value): tag(4, 0, &random) + [value ? 1 : 0]
        case .real(let value): tag(2, 1, &random) + little(value.bitPattern)
        case .string(let text): delimited(3, Array(text.utf8), &random)
        case .object(let members): delimited(5, structure(members, &random), &random)
        case .array(let elements): delimited(6, list(elements, &random), &random)
        default: random.chance(90) ? tag(1, 0, &random) + [0] : []
        }
    }

    static func message(_ fields: [(Field, Node)], _ random: inout Random) -> [UInt8] {
        var bytes: [UInt8] = []
        var done: Set<Int> = []
        for (index, (field, node)) in fields.enumerated() {
            if field.isRepeated, wire(field.kind) != 2, wire(field.kind) != 3 {
                guard !done.contains(index) else { continue }
                let same = fields.indices.filter { fields[$0].0.number == field.number }
                done.formUnion(same)
                if random.chance(60) {
                    var packed: [UInt8] = []
                    for element in same { packed += payload(field.kind, fields[element].1, &random) }
                    bytes += delimited(field.number, packed, &random)
                } else {
                    for element in same { bytes += value(field.number, field.kind, fields[element].1, &random) }
                }
            } else {
                bytes += value(field.number, field.kind, node, &random)
            }
        }
        if random.chance(12) { bytes += unknown(&random) }
        return bytes
    }

    static func unknown(_ random: inout Random) -> [UInt8] {
        let number = random.pick([19000, 999, 2047, 2048, 536_870_911, 3000])
        switch random.number(0...4) {
        case 0: return tag(number, 0, &random) + varint(Node.unsigned(&random), &random)
        case 1: return tag(number, 1, &random) + little(random.next())
        case 2: return delimited(number, Array(Node.text(&random).utf8), &random)
        case 3: return tag(number, 3, &random) + tag(1, 0, &random) + [1] + tag(number, 4, &random)
        default: return tag(number, 5, &random) + little(UInt32(truncatingIfNeeded: random.next()))
        }
    }

    // One change of the kind that breaks a reader, or one that leaves the bytes readable.
    static func alter(_ bytes: [UInt8], _ random: inout Random) -> [UInt8] {
        var bytes = bytes
        let place = bytes.isEmpty ? 0 : random.number(0...(bytes.count - 1))
        switch random.number(0...6) {
        case 0 where !bytes.isEmpty:
            bytes[place] = UInt8(truncatingIfNeeded: random.next())

        case 1 where !bytes.isEmpty:
            bytes[place] ^= 1 << random.number(0...7)

        case 2:
            bytes.removeLast(min(bytes.count, random.number(1...3)))

        case 3:
            bytes.insert(random.pick([0x00, 0x03, 0x04, 0x06, 0x07, 0x80, 0xFF]), at: place)

        case 4:
            bytes += random.pick([[0x00, 0x00], [0x06, 0x00], [0x07], [0x0B], [0x0C], [0x80], [0x08, 0x80]] as [[UInt8]])

        case 5:
            bytes += tag(random.number(1...60), random.number(0...7), &random) + [UInt8(random.number(0...5))]

        default:
            bytes += [0x08] + Array(repeating: 0xFF, count: random.number(8...11)) + [random.pick([0x00, 0x01, 0x02, 0x7F])]
        }
        return bytes
    }
}
