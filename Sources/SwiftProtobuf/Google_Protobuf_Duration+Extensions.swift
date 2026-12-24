// Sources/SwiftProtobuf/Google_Protobuf_Duration+Extensions.swift - Extensions for Duration type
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
/// Extends the generated Duration struct with various custom behaviors:
/// * JSON coding and decoding
/// * Arithmetic operations
///
// -----------------------------------------------------------------------------

internal import Google_Protocol_Buffers_JSON

#if canImport(FoundationEssentials)
    public import FoundationEssentials
#else
    public import Foundation
#endif

extension Google_Protobuf_Duration {
    public init(seconds: Int64 = 0, nanos: Int32 = 0) {
        self.init()
        self.seconds = seconds
        self.nanos = nanos
    }
}

extension Google_Protobuf_Duration: _CustomJSONCodable {
    mutating func decodeJSON(from decoder: inout JSONDecoder) throws {
        let s = try decoder.scanner.nextQuotedString()
        guard let duration = Google.ProtocolBuffers.Duration(jsonString: s) else {
            throw JSONDecodingError.malformedDuration
        }
        (seconds, nanos) = (duration.seconds, duration.nanoseconds)
    }
    func encodedJSONString(options: JSONEncodingOptions) throws -> String {
        guard let formatted = Google.ProtocolBuffers.Duration(seconds: seconds, nanoseconds: nanos)?.jsonString else {
            throw JSONEncodingError.durationRange
        }
        return "\"\(formatted)\""
    }
}

extension Google_Protobuf_Duration: ExpressibleByFloatLiteral {
    public typealias FloatLiteralType = Double

    public init(floatLiteral value: Double) {
        self.init(rounding: value, rule: .toNearestOrAwayFromZero)
    }
}

extension Google_Protobuf_Duration {
    #if !REMOVE_DEPRECATED_APIS
        @available(*, deprecated, renamed: "init(rounding:rule:)")
        public init(timeInterval: TimeInterval) {
            self.init(rounding: timeInterval, rule: .toNearestOrAwayFromZero)
        }
    #endif

    public init(
        rounding timeInterval: TimeInterval,
        rule: FloatingPointRoundingRule = .toNearestOrAwayFromZero
    ) {
        let sd = Int64(timeInterval)
        let nd = ((timeInterval - Double(sd)) * TimeInterval(nanosPerSecond)).rounded(rule)
        let (s, n) = normalizeForDuration(seconds: sd, nanos: Int64(nd))
        self.init(seconds: s, nanos: n)
    }

    public var timeInterval: TimeInterval {
        TimeInterval(self.seconds) + TimeInterval(self.nanos) / TimeInterval(nanosPerSecond)
    }
}

@available(macOS 13.0, iOS 16.0, watchOS 9.0, tvOS 16.0, *)
extension Google_Protobuf_Duration {
    public init(
        rounding duration: Duration,
        rule: FloatingPointRoundingRule = .toNearestOrAwayFromZero
    ) {
        let secs = duration.components.seconds
        let attos = duration.components.attoseconds
        let fracNanos =
            (Double(attos % attosPerNanosecond) / Double(attosPerNanosecond)).rounded(rule)
        let nanos = attos / attosPerNanosecond &+ Int64(fracNanos)
        let (s, n) = normalizeForDuration(seconds: secs, nanos: nanos)
        self.init(seconds: s, nanos: n)
    }
}

@available(macOS 13.0, iOS 16.0, watchOS 9.0, tvOS 16.0, *)
extension Duration {
    public init(_ duration: Google_Protobuf_Duration) {
        self.init(
            secondsComponent: duration.seconds,
            attosecondsComponent: Int64(duration.nanos) * attosPerNanosecond
        )
    }
}

private func normalizeForDuration(
    seconds: Int64,
    nanos: Int64
) -> (seconds: Int64, nanos: Int32) {
    let nanosPerSecond64 = Int64(nanosPerSecond)
    var s = seconds
    var n = nanos

    if n >= nanosPerSecond64 || n <= -nanosPerSecond64 {
        s += n / nanosPerSecond64
        n = n % nanosPerSecond64
    }

    if s > 0 && n < 0 {
        n &+= nanosPerSecond64
        s -= 1
    } else if s < 0 && n > 0 {
        n &-= nanosPerSecond64
        s += 1
    }

    return (seconds: s, nanos: Int32(truncatingIfNeeded: n))
}

public prefix func - (
    operand: Google_Protobuf_Duration
) -> Google_Protobuf_Duration {
    let (s, n) = normalizeForDuration(
        seconds: -operand.seconds,
        nanos: 0 &- Int64(operand.nanos)
    )
    return Google_Protobuf_Duration(seconds: s, nanos: n)
}

public func + (
    lhs: Google_Protobuf_Duration,
    rhs: Google_Protobuf_Duration
) -> Google_Protobuf_Duration {
    let (s, n) = normalizeForDuration(
        seconds: lhs.seconds + rhs.seconds,
        nanos: Int64(lhs.nanos) &+ Int64(rhs.nanos)
    )
    return Google_Protobuf_Duration(seconds: s, nanos: n)
}

public func - (
    lhs: Google_Protobuf_Duration,
    rhs: Google_Protobuf_Duration
) -> Google_Protobuf_Duration {
    let (s, n) = normalizeForDuration(
        seconds: lhs.seconds - rhs.seconds,
        nanos: Int64(lhs.nanos) &- Int64(rhs.nanos)
    )
    return Google_Protobuf_Duration(seconds: s, nanos: n)
}

public func - (
    lhs: Google_Protobuf_Timestamp,
    rhs: Google_Protobuf_Timestamp
) -> Google_Protobuf_Duration {
    let (s, n) = normalizeForDuration(
        seconds: lhs.seconds - rhs.seconds,
        nanos: Int64(lhs.nanos) &- Int64(rhs.nanos)
    )
    return Google_Protobuf_Duration(seconds: s, nanos: n)
}
