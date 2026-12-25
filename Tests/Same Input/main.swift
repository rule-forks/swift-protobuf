import SwiftProtobuf

// The messages are those of the original's own tests: the generated files beside this one are links to Tests/SwiftProtobufTests.

Same(
    make: Input.init,
    show: \.text,
    operations: [
        ("read, and write in every form", { try Reading.plain($0) }),
        ("read ignoring unknown fields, and write with options", { try Reading.options($0) }),
        ("read a well-known type from JSON, and write it", { try Reading.wellKnown($0) }),
    ]
).run()
