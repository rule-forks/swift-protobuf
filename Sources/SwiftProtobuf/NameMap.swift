// Sources/SwiftProtobuf/NameMap.swift - Bidirectional number/name mapping
//
// Copyright (c) 2014 - 2016 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.

internal import Google_Protocol_Buffers

private func toJSONFieldName(_ s: UnsafeBufferPointer<UInt8>) -> String {
    unsafe Google.ProtocolBuffers.Schema.Field.jsonName(for: String(decoding: s, as: UTF8.self))
}
#if !REMOVE_LEGACY_NAMEMAP_INITIALIZERS
    private func toJSONFieldName(_ s: StaticString) -> String {
        guard s.hasPointerRepresentation else {
            return s.description
        }
        return unsafe toJSONFieldName(UnsafeBufferPointer(start: s.utf8Start, count: s.utf8CodeUnitCount))
    }
#endif

@safe
private class InternPool {
    private var interned = unsafe [UnsafeRawBufferPointer]()

    func intern(utf8: String.UTF8View) -> UnsafeRawBufferPointer {
        let mutable = UnsafeMutableRawBufferPointer.allocate(
            byteCount: utf8.count,
            alignment: MemoryLayout<UInt8>.alignment
        )
        unsafe mutable.copyBytes(from: utf8)
        let immutable = UnsafeRawBufferPointer(mutable)
        unsafe interned.append(immutable)
        return unsafe immutable
    }

    func intern(utf8Ptr: UnsafeBufferPointer<UInt8>) -> UnsafeRawBufferPointer {
        let mutable = UnsafeMutableRawBufferPointer.allocate(
            byteCount: utf8Ptr.count,
            alignment: MemoryLayout<UInt8>.alignment
        )
        unsafe mutable.copyBytes(from: utf8Ptr)
        let immutable = UnsafeRawBufferPointer(mutable)
        unsafe interned.append(immutable)
        return unsafe immutable
    }

    deinit {
        for unsafe buff in unsafe interned {
            unsafe buff.deallocate()
        }
    }
}

package enum ProtoNameInstruction: UInt64, CaseIterable {
    case sameNext = 1
    case sameDelta = 2

    case standardNext = 3
    case standardDelta = 4

    case uniqueNext = 5
    case uniqueDelta = 6

    case groupNext = 7
    case groupDelta = 8

    case aliasNext = 9
    case aliasDelta = 10

    case reservedName = 11

    case reservedNumbers = 12

    var hasExplicitDelta: Bool {
        switch self {
        case .sameDelta, .standardDelta, .uniqueDelta, .groupDelta, .aliasDelta: return true
        default: return false
        }
    }
}

public struct _NameMap: ExpressibleByDictionaryLiteral {

    @safe
    package struct Name: Hashable, CustomStringConvertible {
        #if !REMOVE_LEGACY_NAMEMAP_INITIALIZERS
            fileprivate init(staticString: StaticString, pool: InternPool) {
                if staticString.hasPointerRepresentation {
                    unsafe self.utf8Buffer = unsafe UnsafeRawBufferPointer(
                        start: staticString.utf8Start,
                        count: staticString.utf8CodeUnitCount
                    )
                } else {
                    unsafe self.utf8Buffer = staticString.withUTF8Buffer { unsafe pool.intern(utf8Ptr: $0) }
                }
            }
        #endif

        fileprivate init(string: String, pool: InternPool) {
            let utf8 = string.utf8
            unsafe self.utf8Buffer = unsafe pool.intern(utf8: utf8)
        }

        fileprivate init(transientUtf8Buffer: UnsafeRawBufferPointer) {
            unsafe self.utf8Buffer = unsafe transientUtf8Buffer
        }

        fileprivate init(bytecodeUTF8Buffer: UnsafeBufferPointer<UInt8>) {
            unsafe self.utf8Buffer = UnsafeRawBufferPointer(bytecodeUTF8Buffer)
        }

        internal let utf8Buffer: UnsafeRawBufferPointer

        public var description: String {
            unsafe String(decoding: self.utf8Buffer, as: UTF8.self)
        }

        public func hash(into hasher: inout Hasher) {
            for unsafe byte in unsafe utf8Buffer {
                hasher.combine(byte)
            }
        }

        public static func == (lhs: Name, rhs: Name) -> Bool {
            if unsafe lhs.utf8Buffer.count != rhs.utf8Buffer.count {
                return false
            }
            return unsafe lhs.utf8Buffer.elementsEqual(rhs.utf8Buffer)
        }
    }

    internal struct Names {
        private(set) var json: Name?
        private(set) var proto: Name
        private(set) var isGroup: Bool = false

        var protoFieldName: Name {
            if isGroup, let json {
                return json
            }
            return proto
        }
    }

    #if !REMOVE_LEGACY_NAMEMAP_INITIALIZERS

        public enum NameDescription {

            case same(proto: StaticString)

            case standard(proto: StaticString)

            case unique(proto: StaticString, json: StaticString)

            case aliased(proto: StaticString, aliases: [StaticString])
        }

    #endif

    private var internPool = InternPool()

    private var numberToNameMap: [Int: Names] = [:]

    private var protoToNumberMap: [Name: Int] = [:]

    private var textOnlyToNumberMap: [Name: Int] = [:]

    private var jsonToNumberMap: [Name: Int] = [:]

    private var reservedNames: [String] = []

    private var reservedRanges: [Range<Int32>] = []

    public init() {}

    #if REMOVE_LEGACY_NAMEMAP_INITIALIZERS

        public init(dictionaryLiteral elements: (Int, Int)...) {
            fatalError("Support compiled out removed")
        }

    #else

        @available(
            *,
            deprecated,
            message: "Please regenerate your .pb.swift files with the current version of the SwiftProtobuf protoc plugin."
        )
        public init(
            reservedNames: [String],
            reservedRanges: [Range<Int32>],
            numberNameMappings: KeyValuePairs<Int, NameDescription>
        ) {
            self.reservedNames = reservedNames
            self.reservedRanges = reservedRanges

            initHelper(numberNameMappings)
        }

        @available(
            *,
            deprecated,
            message: "Please regenerate your .pb.swift files with the current version of the SwiftProtobuf protoc plugin."
        )
        public init(dictionaryLiteral elements: (Int, NameDescription)...) {
            initHelper(elements)
        }

        private mutating func initHelper<Pairs: Swift.Collection>(
            _ elements: Pairs
        ) where Pairs.Element == (key: Int, value: NameDescription) {
            for (number, description) in elements {
                switch description {

                case .same(proto: let p):
                    let protoName = Name(staticString: p, pool: internPool)
                    let names = Names(json: protoName, proto: protoName)
                    numberToNameMap[number] = names
                    protoToNumberMap[protoName] = number

                case .standard(proto: let p):
                    let protoName = Name(staticString: p, pool: internPool)
                    let jsonString = toJSONFieldName(p)
                    let jsonName = Name(string: jsonString, pool: internPool)
                    let names = Names(json: jsonName, proto: protoName)
                    numberToNameMap[number] = names
                    protoToNumberMap[protoName] = number
                    jsonToNumberMap[jsonName] = number

                case .unique(proto: let p, json: let j):
                    let jsonName = Name(staticString: j, pool: internPool)
                    let protoName = Name(staticString: p, pool: internPool)
                    let names = Names(json: jsonName, proto: protoName)
                    numberToNameMap[number] = names
                    protoToNumberMap[protoName] = number
                    jsonToNumberMap[jsonName] = number

                case .aliased(proto: let p, let aliases):
                    let protoName = Name(staticString: p, pool: internPool)
                    let names = Names(json: protoName, proto: protoName)
                    numberToNameMap[number] = names
                    protoToNumberMap[protoName] = number
                    for alias in aliases {
                        let protoName = Name(staticString: alias, pool: internPool)
                        protoToNumberMap[protoName] = number
                    }
                }
            }
        }

    #endif

    public init(bytecode: StaticString) {
        var previousNumber: Int32 = 0
        BytecodeInterpreter<ProtoNameInstruction>(program: bytecode).execute { instruction, reader in
            func nextNumber() -> Int {
                if instruction.hasExplicitDelta {
                    previousNumber &+= reader.nextInt32()
                } else {
                    previousNumber &+= 1
                }
                return Int(previousNumber)
            }

            switch instruction {
            case .sameNext, .sameDelta:
                let number = nextNumber()
                let protoName = unsafe Name(bytecodeUTF8Buffer: reader.nextNullTerminatedString())
                numberToNameMap[number] = Names(json: protoName, proto: protoName)
                protoToNumberMap[protoName] = number

            case .standardNext, .standardDelta:
                let number = nextNumber()
                let protoNameBuffer = unsafe reader.nextNullTerminatedString()
                let protoName = unsafe Name(bytecodeUTF8Buffer: protoNameBuffer)
                let jsonString = unsafe toJSONFieldName(protoNameBuffer)
                let jsonName = Name(string: jsonString, pool: internPool)
                numberToNameMap[number] = Names(json: jsonName, proto: protoName)
                protoToNumberMap[protoName] = number
                jsonToNumberMap[jsonName] = number

            case .uniqueNext, .uniqueDelta:
                let number = nextNumber()
                let protoName = unsafe Name(bytecodeUTF8Buffer: reader.nextNullTerminatedString())
                let jsonName = unsafe Name(bytecodeUTF8Buffer: reader.nextNullTerminatedString())
                numberToNameMap[number] = Names(json: jsonName, proto: protoName)
                protoToNumberMap[protoName] = number
                jsonToNumberMap[jsonName] = number

            case .groupNext, .groupDelta:
                let number = nextNumber()
                let protoNameBuffer = unsafe reader.nextNullTerminatedString()
                let protoName = unsafe Name(bytecodeUTF8Buffer: protoNameBuffer)

                let lowercaseName: Name
                let hasUppercase = unsafe protoNameBuffer.contains { (UInt8(ascii: "A")...UInt8(ascii: "Z")).contains($0) }
                if hasUppercase {
                    lowercaseName = unsafe Name(
                        string: String(decoding: protoNameBuffer, as: UTF8.self).lowercased(),
                        pool: internPool
                    )
                    textOnlyToNumberMap[protoName] = number
                    jsonToNumberMap[lowercaseName] = number
                } else {
                    lowercaseName = protoName
                }
                protoToNumberMap[lowercaseName] = number
                numberToNameMap[number] = Names(json: lowercaseName, proto: protoName, isGroup: true)

            case .aliasNext, .aliasDelta:
                let number = nextNumber()
                let protoName = unsafe Name(bytecodeUTF8Buffer: reader.nextNullTerminatedString())
                numberToNameMap[number] = Names(json: protoName, proto: protoName)
                protoToNumberMap[protoName] = number
                for unsafe alias in unsafe reader.nextNullTerminatedStringArray() {
                    let protoName = unsafe Name(bytecodeUTF8Buffer: alias)
                    protoToNumberMap[protoName] = number
                }

            case .reservedName:
                let name = unsafe String(decoding: reader.nextNullTerminatedString(), as: UTF8.self)
                reservedNames.append(name)

            case .reservedNumbers:
                let lowerBound = reader.nextInt32()
                let upperBound = lowerBound + reader.nextInt32()
                reservedRanges.append(lowerBound..<upperBound)
            }
        }
    }

    internal func names(for number: Int) -> Names? {
        numberToNameMap[number]
    }

    internal func number(forProtoName raw: UnsafeRawBufferPointer) -> Int? {
        let n = unsafe Name(transientUtf8Buffer: raw)
        if let number = protoToNumberMap[n] {
            return number
        }
        return textOnlyToNumberMap.isEmpty ? nil : textOnlyToNumberMap[n]
    }

    internal func number(forJSONName name: String) -> Int? {
        let utf8 = Array(name.utf8)
        return utf8.withUnsafeBytes { (buffer: UnsafeRawBufferPointer) in
            let n = unsafe Name(transientUtf8Buffer: buffer)
            return jsonToNumberMap[n] ?? protoToNumberMap[n]
        }
    }

    internal func number(forJSONName raw: UnsafeRawBufferPointer) -> Int? {
        let n = unsafe Name(transientUtf8Buffer: raw)
        return jsonToNumberMap[n] ?? protoToNumberMap[n]
    }

    internal var names: [Name] {
        numberToNameMap.map(\.value.proto)
    }

    internal func isReserved(name: UnsafeRawBufferPointer) -> Bool {
        guard !reservedNames.isEmpty,
            let baseAddress = name.baseAddress,
            let s = unsafe utf8ToString(bytes: baseAddress, count: name.count)
        else {
            return false
        }
        return reservedNames.contains(s)
    }

    internal func isReserved(number: Int32) -> Bool {
        for range in reservedRanges {
            if range.contains(number) {
                return true
            }
        }
        return false
    }
}

extension _NameMap: Sendable {}
extension _NameMap.Name: @unchecked Sendable {}
extension InternPool: @unchecked Sendable {}
