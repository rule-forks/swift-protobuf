// Sources/SwiftProtobufPluginLibrary/SwiftProtobufNamer.swift - A helper that generates SwiftProtobuf names.
//
// Copyright (c) 2014 - 2017 Apple Inc. and the project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See LICENSE.txt for license information:
// https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt
//
// -----------------------------------------------------------------------------

// Changed by rule-forks from the original. The changes are in the history of this repository.
///
/// A helper that can generate SwiftProtobuf names from types.
///
// -----------------------------------------------------------------------------

package import SwiftProtobufPluginLibrary

extension SwiftProtobufNamer {

    package func uniquelyNamedValues(
        valueAliasInfo aliasInfo: EnumDescriptor.ValueAliasInfo
    ) -> [EnumValueDescriptor] {
        aliasInfo.mainValues.first!.enumType.values.filter {
            guard let aliasOf = aliasInfo.original(of: $0) else { return true }
            let relativeName = self.relativeName(enumValue: $0)
            let aliasOfRelativeName = self.relativeName(enumValue: aliasOf)
            guard relativeName != aliasOfRelativeName else { return false }
            let firstAlias = aliasInfo.aliases(aliasOf)!.firstIndex {
                let otherRelativeName = self.relativeName(enumValue: $0)
                return relativeName == otherRelativeName
            }
            return aliasInfo.aliases(aliasOf)![firstAlias!] === $0
        }
    }
}
