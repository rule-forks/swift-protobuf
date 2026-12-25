// The fields of the two test messages of the original that the generator fills, written out so that it
// can spell them in all three forms without asking the library it compares.

indirect enum Kind {
    case int32, int64, uint32, uint64, sint32, sint64, fixed32, fixed64, sfixed32, sfixed64
    case float, double, bool, string, bytes, enumeration
    case message(Schema.Message)
    case group(Schema.Message)
    case map(Kind, Kind)
    case wrapper(Kind)
    case duration, timestamp, fieldMask, structure, any, value, list, null
}

struct Field {
    let number: Int
    let name: String
    let kind: Kind
    var isRepeated = false
}

enum Schema {
    struct Message {
        let fields: [Field]
    }

    static let nested = Message(fields: [Field(number: 1, name: "a", kind: .int32)])

    static let corecursive = Message(fields: [
        Field(number: 1, name: "a", kind: .int32),
        Field(number: 2, name: "corecursive", kind: .message(nested)),
    ])

    static let group = Message(fields: [Field(number: 17, name: "a", kind: .int32)])

    static let repeatedGroup = Message(fields: [Field(number: 47, name: "a", kind: .int32)])

    static let scalars: [Kind] = [
        .int32, .int64, .uint32, .uint64, .sint32, .sint64, .fixed32, .fixed64, .sfixed32, .sfixed64, .float, .double, .bool, .string,
        .bytes,
    ]

    static let scalarNames = [
        "int32", "int64", "uint32", "uint64", "sint32", "sint64", "fixed32", "fixed64", "sfixed32", "sfixed64", "float", "double", "bool",
        "string", "bytes",
    ]

    static let common: [Field] =
        scalars.indices.map { Field(number: $0 + 1, name: "optional_\(scalarNames[$0])", kind: scalars[$0]) }
        + scalars.indices.map { Field(number: $0 + 31, name: "repeated_\(scalarNames[$0])", kind: scalars[$0], isRepeated: true) }
        + [
            Field(number: 18, name: "optional_nested_message", kind: .message(corecursive)),
            Field(number: 21, name: "optional_nested_enum", kind: .enumeration),
            Field(number: 48, name: "repeated_nested_message", kind: .message(corecursive), isRepeated: true),
            Field(number: 51, name: "repeated_nested_enum", kind: .enumeration, isRepeated: true),
        ]

    static let proto2 = Message(
        fields: common + [
            Field(number: 16, name: "optionalgroup", kind: .group(group)),
            Field(number: 46, name: "repeatedgroup", kind: .group(repeatedGroup), isRepeated: true),
            Field(number: 61, name: "default_int32", kind: .int32),
            Field(number: 65, name: "default_sint32", kind: .sint32),
            Field(number: 72, name: "default_double", kind: .double),
            Field(number: 74, name: "default_string", kind: .string),
            Field(number: 75, name: "default_bytes", kind: .bytes),
            Field(number: 111, name: "oneof_uint32", kind: .uint32),
            Field(number: 113, name: "oneof_string", kind: .string),
            Field(number: 114, name: "oneof_bytes", kind: .bytes),
        ]
    )

    static let maps: [Field] = [
        (56, "int32_int32", .int32, .int32), (57, "int64_int64", .int64, .int64), (58, "uint32_uint32", .uint32, .uint32),
        (59, "uint64_uint64", .uint64, .uint64), (60, "sint32_sint32", .sint32, .sint32), (61, "sint64_sint64", .sint64, .sint64),
        (62, "fixed32_fixed32", .fixed32, .fixed32), (63, "fixed64_fixed64", .fixed64, .fixed64),
        (64, "sfixed32_sfixed32", .sfixed32, .sfixed32), (65, "sfixed64_sfixed64", .sfixed64, .sfixed64),
        (66, "int32_float", .int32, .float), (67, "int32_double", .int32, .double), (68, "bool_bool", .bool, .bool),
        (69, "string_string", .string, .string), (70, "string_bytes", .string, .bytes),
        (71, "string_nested_message", .string, .message(corecursive)), (73, "string_nested_enum", .string, .enumeration),
    ].map { (number: Int, name: String, key: Kind, value: Kind) in
        Field(number: number, name: "map_\(name)", kind: .map(key, value))
    }

    static let wrapped: [Kind] = [.bool, .int32, .int64, .uint32, .uint64, .float, .double, .string, .bytes]

    static let wrappedNames = ["bool", "int32", "int64", "uint32", "uint64", "float", "double", "string", "bytes"]

    static let wellKnown: [Field] =
        wrapped.indices.map { Field(number: $0 + 201, name: "optional_\(wrappedNames[$0])_wrapper", kind: .wrapper(wrapped[$0])) }
        + wrapped.indices.map {
            Field(number: $0 + 211, name: "repeated_\(wrappedNames[$0])_wrapper", kind: .wrapper(wrapped[$0]), isRepeated: true)
        }
        + [
            Field(number: 301, name: "optional_duration", kind: .duration),
            Field(number: 302, name: "optional_timestamp", kind: .timestamp),
            Field(number: 303, name: "optional_field_mask", kind: .fieldMask),
            Field(number: 304, name: "optional_struct", kind: .structure),
            Field(number: 305, name: "optional_any", kind: .any),
            Field(number: 306, name: "optional_value", kind: .value),
            Field(number: 307, name: "optional_null_value", kind: .null),
            Field(number: 311, name: "repeated_duration", kind: .duration, isRepeated: true),
            Field(number: 312, name: "repeated_timestamp", kind: .timestamp, isRepeated: true),
            Field(number: 313, name: "repeated_fieldmask", kind: .fieldMask, isRepeated: true),
            Field(number: 315, name: "repeated_any", kind: .any, isRepeated: true),
            Field(number: 316, name: "repeated_value", kind: .value, isRepeated: true),
            Field(number: 317, name: "repeated_list_value", kind: .list, isRepeated: true),
            Field(number: 324, name: "repeated_struct", kind: .structure, isRepeated: true),
        ]

    static let jsonNames: [Field] = [
        "fieldname1", "field_name2", "_field_name3", "field__name4_", "field0name5", "field_0_name6", "fieldName7", "FieldName8",
        "field_Name9", "Field_Name10", "FIELD_NAME11", "FIELD_name12", "__field_name13", "__Field_name14", "field__name15",
        "field__Name16", "field_name17__", "Field_name18__",
    ].enumerated().map { Field(number: 401 + $0.offset, name: $0.element, kind: .int32) }

    static let oneofs: [Field] = [
        Field(number: 111, name: "oneof_uint32", kind: .uint32),
        Field(number: 112, name: "oneof_nested_message", kind: .message(corecursive)),
        Field(number: 113, name: "oneof_string", kind: .string),
        Field(number: 114, name: "oneof_bytes", kind: .bytes),
        Field(number: 115, name: "oneof_bool", kind: .bool),
        Field(number: 116, name: "oneof_uint64", kind: .uint64),
        Field(number: 117, name: "oneof_float", kind: .float),
        Field(number: 118, name: "oneof_double", kind: .double),
        Field(number: 119, name: "oneof_enum", kind: .enumeration),
        Field(number: 120, name: "oneof_null_value", kind: .null),
    ]

    static let proto3 = Message(fields: common + maps + oneofs + wellKnown + jsonNames)
}
