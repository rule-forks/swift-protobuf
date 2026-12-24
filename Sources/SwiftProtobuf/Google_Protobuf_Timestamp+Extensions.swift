// Sources/SwiftProtobuf/Google_Protobuf_Timestamp+Extensions.swift - Timestamp extensions
//
// Copyright (c) 2014 - 2016 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.
///
/// Extend the generated Timestamp message with customized JSON coding,
/// arithmetic operations, and convenience methods.
///
// -----------------------------------------------------------------------------

internal import Google_Protocol_Buffers_JSON

#if canImport(FoundationEssentials)
    public import FoundationEssentials
#else
    public import Foundation
#endif

extension Google_Protobuf_Timestamp {
    public init(seconds: Int64 = 0, nanos: Int32 = 0) {
        self.init()
        self.seconds = seconds
        self.nanos = nanos
    }
}

extension Google_Protobuf_Timestamp: _CustomJSONCodable {
    mutating func decodeJSON(from decoder: inout JSONDecoder) throws {
        let s = try decoder.scanner.nextQuotedString()
        guard let timestamp = Google.ProtocolBuffers.Timestamp(jsonString: s) else {
            throw JSONDecodingError.malformedTimestamp
        }
        (seconds, nanos) = (timestamp.seconds, timestamp.nanoseconds)
    }

    func encodedJSONString(options: JSONEncodingOptions) throws -> String {
        guard let formatted = Google.ProtocolBuffers.Timestamp(seconds: seconds, nanoseconds: nanos)?.jsonString else {
            throw JSONEncodingError.timestampRange
        }
        return "\"\(formatted)\""
    }
}

extension Google_Protobuf_Timestamp {
    #if !REMOVE_DEPRECATED_APIS
        @available(*, deprecated, renamed: "init(roundingTimeIntervalSince1970:rule:)")
        public init(timeIntervalSince1970: TimeInterval) {
            self.init(roundingTimeIntervalSince1970: timeIntervalSince1970, rule: .toNearestOrAwayFromZero)
        }
    #endif

    public init(
        roundingTimeIntervalSince1970 timeIntervalSince1970: TimeInterval,
        rule: FloatingPointRoundingRule = .toNearestOrAwayFromZero
    ) {
        let sd = Int64(timeIntervalSince1970)
        let nd = ((timeIntervalSince1970 - Double(sd)) * TimeInterval(nanosPerSecond)).rounded(rule)
        let (s, n) = normalizeForTimestamp(seconds: sd, nanos: Int64(nd))
        self.init(seconds: s, nanos: n)
    }

    #if !REMOVE_DEPRECATED_APIS
        @available(*, deprecated, renamed: "init(roundingTimeIntervalSinceReferenceDate:rule:)")
        public init(timeIntervalSinceReferenceDate: TimeInterval) {
            self.init(
                roundingTimeIntervalSinceReferenceDate: timeIntervalSinceReferenceDate,
                rule: .toNearestOrAwayFromZero
            )
        }
    #endif

    public init(
        roundingTimeIntervalSinceReferenceDate timeIntervalSinceReferenceDate: TimeInterval,
        rule: FloatingPointRoundingRule = .toNearestOrAwayFromZero
    ) {
        let sd = Int64(timeIntervalSinceReferenceDate)
        let nd = ((timeIntervalSinceReferenceDate - Double(sd)) * TimeInterval(nanosPerSecond)).rounded(rule)

        let (s, n) = normalizeForTimestamp(
            seconds: sd + Int64(Date.timeIntervalBetween1970AndReferenceDate),
            nanos: Int64(nd)
        )
        self.init(seconds: s, nanos: n)
    }

    public init(date: Date) {
        self.init(roundingTimeIntervalSinceReferenceDate: date.timeIntervalSinceReferenceDate)
    }

    public var timeIntervalSince1970: TimeInterval {
        TimeInterval(self.seconds) + TimeInterval(self.nanos) / TimeInterval(nanosPerSecond)
    }

    public var timeIntervalSinceReferenceDate: TimeInterval {
        let (secondsSinceReferenceDate, overflow) = self.seconds.subtractingReportingOverflow(
            Int64(Date.timeIntervalBetween1970AndReferenceDate)
        )
        let wholeSeconds: TimeInterval
        if overflow {
            wholeSeconds = TimeInterval(self.seconds) - Date.timeIntervalBetween1970AndReferenceDate
        } else {
            wholeSeconds = TimeInterval(secondsSinceReferenceDate)
        }
        return wholeSeconds + TimeInterval(self.nanos) / TimeInterval(nanosPerSecond)
    }

    public var date: Date {
        Date(
            timeIntervalSinceReferenceDate: self.timeIntervalSinceReferenceDate
        )
    }
}

private func normalizeForTimestamp(
    seconds: Int64,
    nanos: Int64
) -> (seconds: Int64, nanos: Int32) {
    let nanosPerSecond64 = Int64(nanosPerSecond)
    let s = seconds + div(nanos, nanosPerSecond64)
    let n = Int32(truncatingIfNeeded: mod(nanos, nanosPerSecond64))
    return (seconds: s, nanos: n)
}

public func + (
    lhs: Google_Protobuf_Timestamp,
    rhs: Google_Protobuf_Duration
) -> Google_Protobuf_Timestamp {
    let (s, n) = normalizeForTimestamp(
        seconds: lhs.seconds + rhs.seconds,
        nanos: Int64(lhs.nanos) &+ Int64(rhs.nanos)
    )
    return Google_Protobuf_Timestamp(seconds: s, nanos: n)
}

public func + (
    lhs: Google_Protobuf_Duration,
    rhs: Google_Protobuf_Timestamp
) -> Google_Protobuf_Timestamp {
    let (s, n) = normalizeForTimestamp(
        seconds: lhs.seconds + rhs.seconds,
        nanos: Int64(lhs.nanos) &+ Int64(rhs.nanos)
    )
    return Google_Protobuf_Timestamp(seconds: s, nanos: n)
}

public func - (
    lhs: Google_Protobuf_Timestamp,
    rhs: Google_Protobuf_Duration
) -> Google_Protobuf_Timestamp {
    let (s, n) = normalizeForTimestamp(
        seconds: lhs.seconds - rhs.seconds,
        nanos: Int64(lhs.nanos) &- Int64(rhs.nanos)
    )
    return Google_Protobuf_Timestamp(seconds: s, nanos: n)
}
