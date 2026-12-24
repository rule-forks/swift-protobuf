import Foundation
import SwiftProtobuf
import Testing

@Suite
struct `SwiftProtobuf Tests` {
    static func failure(_ body: () throws -> Void) -> String? {
        do {
            try body()
            return nil
        } catch {
            return "\(type(of: error)).\(error)"
        }
    }
}

extension `SwiftProtobuf Tests` {
    @Test(
        arguments: [
            ("1970-01-01T00:00:00Z", 0, 0), ("0001-01-01T00:00:00Z", -62_135_596_800, 0),
            ("9999-12-31T23:59:59.999999999Z", 253_402_300_799, 999_999_999), ("2000-02-29T00:00:00.010Z", 951_782_400, 10_000_000),
            ("1970-01-01T01:30:00+01:30", 0, 0), ("1969-12-31T00:01:00-23:59", 0, 0), ("1970-01-01T00:00:00-00:00", 0, 0),
        ] as [(String, Int64, Int32)]
    )
    func `a timestamp is read from RFC 3339 text`(text: String, seconds: Int64, nanos: Int32) throws {
        let timestamp = try Google_Protobuf_Timestamp(jsonString: "\"\(text)\"")
        #expect(timestamp == Google_Protobuf_Timestamp(seconds: seconds, nanos: nanos))
    }

    @Test(arguments: [
        "", "1970-01-01T00:00:00", "1970-01-01t00:00:00Z", "1970-01-01T00:00:00z", "1970-01-01 00:00:00Z", "1970-02-29T00:00:00Z",
        "1970-01-01T24:00:00Z", "1970-01-01T00:00:60Z", "1970-01-01T00:00:00.Z", "1970-01-01T00:00:00.1234567890Z",
        "0000-12-31T23:59:59Z", "0001-01-01T00:00:00+00:01", "1970-01-01T00:00:00+24:00", "1970-01-01T00:00:00+0100",
    ])
    func `text that is no timestamp throws Apple's error`(text: String) {
        #expect(Self.failure { _ = try Google_Protobuf_Timestamp(jsonString: "\"\(text)\"") } == "JSONDecodingError.malformedTimestamp")
    }

    @Test(arguments: ["", "s", "-s", ".5s", "1.s", "+1s", "1", "1s ", "1.5.5s", "1.0000000001s", "315576000001s"])
    func `text that is no duration throws Apple's error`(text: String) {
        #expect(Self.failure { _ = try Google_Protobuf_Duration(jsonString: "\"\(text)\"") } == "JSONDecodingError.malformedDuration")
    }

    @Test
    func `times out of range are not written`() {
        #expect(Self.failure { _ = try Google_Protobuf_Timestamp(seconds: 253_402_300_800).jsonString() } == "JSONEncodingError.timestampRange")
        #expect(Self.failure { _ = try Google_Protobuf_Timestamp(seconds: 0, nanos: -1).jsonString() } == "JSONEncodingError.timestampRange")
        #expect(Self.failure { _ = try Google_Protobuf_Duration(seconds: 1, nanos: -1).jsonString() } == "JSONEncodingError.durationRange")
        #expect(Self.failure { _ = try Google_Protobuf_Duration(seconds: 315_576_000_001).jsonString() } == "JSONEncodingError.durationRange")
    }
}

extension `SwiftProtobuf Tests` {
    static func bytes(_ text: String) throws -> [UInt8] {
        Array(try Google_Protobuf_BytesValue(jsonString: "\"\(text)\"").value)
    }

    @Test
    func `bytes of every length are written as padded base64 and read again`() throws {
        for count in 0...64 {
            let value = Data((0..<count).map { UInt8(truncatingIfNeeded: $0 &* 73 &+ count) })
            let json = try Google_Protobuf_BytesValue(value).jsonString()
            #expect(json == "\"\(value.base64EncodedString())\"")
            #expect(try Google_Protobuf_BytesValue(jsonString: json).value == value)
        }
    }

    @Test(arguments: ["+/8=", "+/8", "+\\/8=", "-_8=", "-_8", " + / 8 = "])
    func `bytes are read from both alphabets, with spaces and an escaped slash`(text: String) throws {
        #expect(try Self.bytes(text) == [0xFB, 0xFF])
    }

    @Test(arguments: ["=", "====", "A", "A===", "AA=", "AA===", "AAA==", "AAAA=", "AA==A", "+_AA", "\\/-AA", "\\u0041AAA", "\\n", "A!AA", "AAé"])
    func `text that is no base64 throws Apple's error`(text: String) {
        #expect(Self.failure { _ = try Self.bytes(text) } == "JSONDecodingError.malformedString")
    }
}

extension `SwiftProtobuf Tests` {
    @Test
    func `signed varints keep their size at every width`() throws {
        for shift in 0..<63 {
            for value in [1 << shift, -(1 << shift), (1 << shift) - 1] as [Int64] {
                let message = Google_Protobuf_Int64Value(value)
                let written: [UInt8] = try message.serializedBytes()
                let bits = 64 - UInt64(bitPattern: value).leadingZeroBitCount
                #expect(written.count == (value == 0 ? 0 : 1 + (bits + 6) / 7))
                #expect(try Google_Protobuf_Int64Value(serializedBytes: written) == message)
            }
        }
    }

    @Test(arguments: [[0x00, 0x00], [0x06, 0x00], [0x07, 0x00], [0x0F, 0x01]] as [[UInt8]])
    func `a tag with field number zero or an unknown wire type is refused`(bytes: [UInt8]) {
        #expect(Self.failure { _ = try Google_Protobuf_Empty(serializedBytes: bytes) } == "BinaryDecodingError.malformedProtobuf")
    }
}
