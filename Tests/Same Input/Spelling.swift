// The JSON and text spellings of the generator's values, valid and with the faults that writers make.

enum JSON {
    static func quoted(_ text: String, _ random: inout Random) -> String {
        var quoted = "\""
        for scalar in text.unicodeScalars {
            switch scalar {
            case "\"", "\\": quoted += "\\\(scalar)"
            case "/": quoted += random.chance(30) ? "\\/" : "/"
            case "\n": quoted += "\\n"
            case _ where scalar.value < 0x20: quoted += "\\u" + hex(scalar.value)
            case _ where random.chance(5):
                for unit in String(scalar).utf16 { quoted += "\\u" + hex(UInt32(unit)) }

            default: quoted.unicodeScalars.append(scalar)
            }
        }
        return quoted + "\""
    }

    static func hex(_ value: UInt32) -> String {
        let digits = String(value, radix: 16)
        return String(repeating: "0", count: max(0, 4 - digits.count)) + digits
    }

    static func base64(_ bytes: [UInt8], _ random: inout Random) -> String {
        let isURL = random.chance(30)
        var digits = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789")
        digits += isURL ? ["-", "_"] : ["+", "/"]
        var text = ""
        var index = 0
        while index < bytes.count {
            let chunk = Array(bytes[index..<min(index + 3, bytes.count)])
            let bits = chunk.enumerated().reduce(0) { $0 | Int($1.element) << (16 - 8 * $1.offset) }
            for digit in 0...chunk.count { text.append(digits[bits >> (18 - 6 * digit) & 63]) }
            index += 3
        }
        while !isURL && text.count % 4 != 0 { text += "=" }
        if random.chance(25) {
            switch random.number(0...6) {
            case 0: text += "="
            case 1: text = String(text.filter { $0 != "=" })
            case 2: text += random.pick(["A", "==", "AA=", "A==="])
            case 3: text += random.pick(["+_", "/-", "+-", "_/"])
            case 4: text.insert(random.pick([" ", "!", "=", "é", "."]), at: text.index(text.startIndex, offsetBy: random.number(0...text.count)))
            case 5: text = String(text.dropLast())
            default: text += random.pick(["\\/", "\\n", "\\u0041", " "])
            }
        }
        return "\"\(text)\""
    }

    static func padded(_ value: Int64, _ width: Int) -> String {
        let digits = String(value)
        return String(repeating: "0", count: max(0, width - digits.count)) + digits
    }

    static func fraction(_ nanos: Int64, _ random: inout Random) -> String {
        if nanos == 0 && random.chance(80) { return "" }
        var digits = padded(abs(nanos), 9)
        if random.chance(70) { while digits.hasSuffix("000") { digits.removeLast(3) } }
        if random.chance(10) { while digits.hasSuffix("0") { digits.removeLast() } }
        if random.chance(5) { digits += random.pick(["0", "1", ""]) }
        return "." + (random.chance(3) ? "" : digits)
    }

    static func duration(_ seconds: Int64, _ nanos: Int64, _ random: inout Random) -> String {
        let sign = seconds < 0 || nanos < 0 ? "-" : (random.chance(3) ? "+" : "")
        let text = sign + String(seconds.magnitude) + fraction(nanos, &random) + (random.chance(96) ? "s" : random.pick(["", "S", "s ", "ms"]))
        return "\"\(text)\""
    }

    static func timestamp(_ seconds: Int64, _ nanos: Int64, _ random: inout Random) -> String {
        var (days, rest) = (seconds / 86400, seconds % 86400)
        if rest < 0 { (days, rest) = (days - 1, rest + 86400) }
        let shifted = days + 719_468
        let era = (shifted >= 0 ? shifted : shifted - 146_096) / 146_097
        let ofEra = shifted - era * 146_097
        let year = (ofEra - ofEra / 1460 + ofEra / 36524 - ofEra / 146_096) / 365
        let ofYear = ofEra - (365 * year + year / 4 - year / 100)
        let shiftedMonth = (5 * ofYear + 2) / 153
        var day = ofYear - (153 * shiftedMonth + 2) / 5 + 1
        var month = shiftedMonth < 10 ? shiftedMonth + 3 : shiftedMonth - 9
        var (hour, minute, second) = (rest / 3600, rest / 60 % 60, rest % 60)
        if random.chance(4) { day = Int64(random.number(0...32)) }
        if random.chance(3) { month = Int64(random.number(0...13)) }
        if random.chance(3) { (hour, minute, second) = (24, 60, random.pick([59, 60, 61])) }
        let zone =
            random.chance(70)
            ? "Z"
            : random.pick(["+00:00", "-00:00", "+01:30", "-23:59", "+23:59", "+24:00", "+0100", "+01", "z", "", "+00:60"])
        let text =
            padded(year + era * 400 + (month <= 2 ? 1 : 0), 4) + "-" + padded(month, 2) + "-" + padded(day, 2)
            + (random.chance(97) ? "T" : random.pick(["t", " ", "_"])) + padded(hour, 2) + ":" + padded(minute, 2) + ":" + padded(second, 2)
            + fraction(nanos, &random) + zone
        return "\"\(text)\""
    }

    static func camel(_ name: String) -> String {
        var (camel, up) = ("", false)
        for character in name {
            if character == "_" {
                up = true
            } else {
                camel += up ? character.uppercased() : String(character)
                up = false
            }
        }
        return camel
    }

    static func number(_ text: String, asString percent: Int, _ random: inout Random) -> String {
        var text = text
        if random.chance(4) { text += random.pick([".0", ".5", "e0", "e+2", " ", "x"]) }
        if random.chance(2) { text = random.pick(["0", "+", "-", " "]) + text }
        return random.chance(percent) ? "\"\(text)\"" : text
    }

    static func real(_ value: Double, _ random: inout Random) -> String {
        if value.isNaN { return random.pick(["\"NaN\"", "\"NaN\"", "NaN", "\"nan\""]) }
        if value.isInfinite { return value > 0 ? random.pick(["\"Infinity\"", "\"Inf\"", "1e999"]) : random.pick(["\"-Infinity\"", "\"-Inf\""]) }
        return number(value.description, asString: 10, &random)
    }

    static func spelled(_ kind: Kind, _ node: Node, _ random: inout Random) -> String {
        if random.chance(2) { return random.pick(["null", "true", "1", "\"\"", "{}", "[]", "\"x\"", "-1.5", "[null]"]) }
        switch node {
        case .signed(let value):
            if case .int64 = kind { return number(String(value), asString: 70, &random) }
            return number(String(value), asString: 15, &random)

        case .unsigned(let value):
            if case .uint64 = kind { return number(String(value), asString: 70, &random) }
            return number(String(value), asString: 15, &random)

        case .real(let value): return real(value, &random)
        case .truth(let value): return value ? "true" : "false"
        case .string(let text): return quoted(text, &random)
        case .bytes(let bytes): return base64(bytes, &random)
        case .enumeration(let value):
            if random.chance(40) { return String(value) }
            return "\"\(random.pick(["FOO", "BAR", "BAZ", "NEG", "foo", "ZERO", "FOREIGN_FOO"]))\""

        case .message(let fields): return object(fields, &random)
        case .time(let seconds, let nanos, let which):
            return which == "duration" ? duration(seconds, nanos, &random) : timestamp(seconds, nanos, &random)

        case .paths(let paths):
            return "\"\(paths.map { random.chance(75) ? camel($0) : $0 }.joined(separator: ","))\""

        case .object(let members):
            let spelled = members.map { "\(quoted($0.0, &random)):\(Self.spelled(.value, $0.1, &random))" }
            return "{\(spelled.joined(separator: ","))}"

        case .array(let elements): return "[\(elements.map { spelled(.value, $0, &random) }.joined(separator: ","))]"
        case .packed(let name, let inner):
            let url = "\"@type\":\"type.googleapis.com/google.protobuf.\(name)\""
            if name == "Empty" { return "{\(url)}" }
            return "{\(url),\"value\":\(spelled(.value, inner, &random))}"

        case .entry, .nothing: return "null"
        }
    }

    static func object(_ fields: [(Field, Node)], _ random: inout Random) -> String {
        var order: [Int] = []
        var members: [Int: [(Field, Node)]] = [:]
        for member in fields {
            if members[member.0.number] == nil { order.append(member.0.number) }
            members[member.0.number, default: []].append(member)
        }
        let written = order.flatMap { number -> [String] in
            let all = members[number, default: []]
            let field = all[0].0
            var name = random.chance(70) ? camel(field.name) : field.name
            if case .group = field.kind, random.chance(50) { name = field.name.hasPrefix("optional") ? "OptionalGroup" : "RepeatedGroup" }
            if random.chance(3) { name = random.pick([name.uppercased(), name + "_", "_" + name, "[ext]", "unknown"]) }
            let value: String
            if case .map(_, let kind) = field.kind {
                let entries = all.map { member -> String in
                    guard case .entry(let key, let element) = member.1 else { return "" }
                    let keyed =
                        switch key {
                        case .string(let text): quoted(text, &random)
                        case .signed(let value): "\"\(value)\""
                        case .unsigned(let value): "\"\(value)\""
                        case .truth(let value): "\"\(value)\""
                        default: "\"\""
                        }
                    return "\(keyed):\(spelled(kind, element, &random))"
                }
                value = "{\(entries.joined(separator: ","))}"
            } else if field.isRepeated {
                value = "[\(all.map { spelled(field.kind, $0.1, &random) }.joined(separator: ","))]"
            } else {
                value = spelled(field.kind, all[all.count - 1].1, &random)
            }
            let member = "\(quoted(name, &random)):\(value)"
            return random.chance(1) ? [member, member] : [member]
        }
        return "{\(written.joined(separator: random.chance(90) ? "," : ", "))}"
    }

    static func alter(_ text: String, _ random: inout Random) -> String {
        var scalars = Array(text.unicodeScalars)
        guard !scalars.isEmpty else { return random.pick(["", " ", "{"]) }
        let place = random.number(0...(scalars.count - 1))
        let other: [Unicode.Scalar] = ["\"", "{", "}", "[", "]", ",", ":", " ", "0", "9", "a", "=", "-", ".", "\\", "_", "é", "<", ">", "#"]
        switch random.number(0...3) {
        case 0: scalars[place] = random.pick(other)
        case 1: scalars.remove(at: place)
        case 2: scalars.insert(random.pick(other), at: place)
        default: scalars.removeLast(min(scalars.count, random.number(1...4)))
        }
        var altered = String.UnicodeScalarView()
        altered.append(contentsOf: scalars)
        return String(altered)
    }
}

enum Text {
    static func quoted(_ bytes: [UInt8], _ random: inout Random) -> String {
        var quoted = "\""
        for byte in bytes {
            switch byte {
            case 0x22, 0x5C: quoted += "\\" + String(UnicodeScalar(byte))
            case 0x20..<0x7F: quoted.append(Character(UnicodeScalar(byte)))
            default:
                let octal = String(byte, radix: 8)
                quoted += "\\" + String(repeating: "0", count: 3 - octal.count) + octal
            }
        }
        return quoted + "\""
    }

    static func value(_ field: Field, _ kind: Kind, _ node: Node, _ random: inout Random) -> String {
        switch node {
        case .signed(let value): String(value)
        case .unsigned(let value): String(value)
        case .real(let value): value.isNaN ? "nan" : (value.isInfinite ? (value > 0 ? "inf" : "-infinity") : value.description)
        case .truth(let value): random.pick(value ? ["true", "True", "t", "1"] : ["false", "False", "f", "0"])
        case .string(let text): random.chance(50) ? quoted(Array(text.utf8), &random) : JSON.quoted(text, &random)
        case .bytes(let bytes): quoted(bytes, &random)
        case .enumeration(let value): random.chance(50) ? String(value) : random.pick(["FOO", "BAR", "BAZ", "NEG", "FOREIGN_FOO"])
        case .message(let fields): "{ \(message(fields, &random)) }"
        case .entry(let key, let element):
            if case .map(let first, let second) = kind {
                "{ key: \(Self.value(field, first, key, &random)) value: \(Self.value(field, second, element, &random)) }"
            } else {
                "{}"
            }

        case .time(let seconds, let nanos, _): "{ seconds: \(seconds) nanos: \(nanos) }"
        case .paths(let paths): "{ \(paths.map { "paths: \"\($0)\"" }.joined(separator: " ")) }"
        case .object(let members):
            if case .value = kind {
                "{ struct_value \(Self.value(field, .structure, node, &random)) }"
            } else {
                "{ \(members.map { "fields { key: \(quoted(Array($0.0.utf8), &random)) value \(Self.value(field, .value, $0.1, &random)) }" }.joined(separator: " ")) }"
            }

        case .array(let elements):
            if case .value = kind {
                "{ list_value \(Self.value(field, .list, node, &random)) }"
            } else {
                "{ \(elements.map { "values \(Self.value(field, .value, $0, &random))" }.joined(separator: " ")) }"
            }

        case .packed(let name, let inner):
            "{ [type.googleapis.com/google.protobuf.\(name)] { \(packed(inner, &random)) } }"

        case .nothing:
            if case .value = kind { "{ null_value: NULL_VALUE }" } else { "NULL_VALUE" }
        }
    }

    static func packed(_ node: Node, _ random: inout Random) -> String {
        switch node {
        case .time(let seconds, let nanos, _): "seconds: \(seconds) nanos: \(nanos)"
        case .string(let text): "value: \(quoted(Array(text.utf8), &random))"
        case .bytes(let bytes): "value: \(quoted(bytes, &random))"
        case .signed(let value): "value: \(value)"
        default: ""
        }
    }

    static func boxed(_ field: Field, _ node: Node, _ random: inout Random) -> String {
        switch field.kind {
        case .value:
            switch node {
            case .truth(let value): "{ bool_value: \(value) }"
            case .real: "{ number_value: \(value(field, .double, node, &random)) }"
            case .string: "{ string_value: \(value(field, .string, node, &random)) }"
            default: value(field, .value, node, &random)
            }

        case .wrapper: "{ value: \(value(field, field.kind, node, &random)) }"
        default: value(field, field.kind, node, &random)
        }
    }

    static func message(_ fields: [(Field, Node)], _ random: inout Random) -> String {
        fields.map { field, node in
            var name = field.name
            if case .group = field.kind { name = field.name.hasPrefix("optional") ? "OptionalGroup" : "RepeatedGroup" }
            let isNested = node.isNested
            let separator = random.chance(isNested ? 60 : 96) ? ": " : " "
            return name + separator + boxed(field, node, &random)
        }.joined(separator: random.pick([" ", "\n", "; ", ", "]))
    }
}
