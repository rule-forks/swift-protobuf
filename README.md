# swift-protobuf

Building this package gives a work under the AGPL 3.0 (`LICENSE`) or under rule.codes' commercial licence, sold at https://rule.codes.

A fork of `apple/swift-protobuf`. Not affiliated with `apple`.

The API of Apple's [swift-protobuf](https://github.com/apple/swift-protobuf) 1.44.0, over rule.codes' [google-protocol-buffers](https://github.com/rule-codes/google-protocol-buffers) and [ietf-rfc-4648](https://github.com/rule-codes/ietf-rfc-4648).

Code that is written against Apple's library, and code that `protoc-gen-swift` 1.44.0 generated, builds against this one when its manifest changes the lines below. The modules are still `SwiftProtobuf` and `SwiftProtobufPluginLibrary`, and Apple's own tests pass against it, unchanged.

| Apple's name | What gives it here |
|---|---|
| Wire types, the check of a tag, ZigZag, the size of a varint | `WireType`, `Tag` and `Varint` of google-protocol-buffers |
| The JSON text of `Google_Protobuf_Timestamp` and `Google_Protobuf_Duration`, and their ranges | `Timestamp` and `Duration` of google-protocol-buffers. The errors are Apple's |
| The JSON name of a field, in the library and in the generator | `Schema.Field.jsonName(for:)` of google-protocol-buffers |
| `bytes` in JSON | Base64 and Base64URL of ietf-rfc-4648. Spaces between the digits, an escaped slash and the refusal of mixed alphabets are Apple's |
| `Message`, `Visitor`, `Decoder`, `ExtensionMap`, `_NameMap` and the types that generated code uses | Apple's code. Its messages are Swift types made by a generator, those of google-protocol-buffers are values read by a schema, and generated code compiles only against Apple's protocols |
| The readers and writers of the binary, JSON and text formats | Apple's code over the parts named above. They call a message's generated methods and read in place from the caller's memory |
| The well-known types and the descriptor messages | Apple's generated code |
| `SwiftProtobufPluginLibrary`, `protoc-gen-swift`, `SwiftProtobufPlugin` | Apple's code. The generator is a tool and has no fork of its own; it stays here because a manifest that takes the plugin or the plugin library takes them from this package |
| `protoc` | Google's C++ sources, as Apple's package holds them |

```swift
// Apple's package
.package(url: "https://github.com/apple/swift-protobuf", from: "1.44.0")
.product(name: "SwiftProtobuf", package: "swift-protobuf")
.plugin(name: "SwiftProtobufPlugin", package: "swift-protobuf")

// This fork
.package(url: "https://github.com/rule-forks/swift-protobuf", branch: "main")
.product(name: "SwiftProtobuf", package: "swift-protobuf")
.plugin(name: "SwiftProtobufPlugin", package: "swift-protobuf")
```

On Apple platforms the manifest also declares at least version 27 for each platform it builds for, because this package does:

```swift
platforms: [.macOS("27.0"), .iOS("27.0")]
```

SwiftPM names a package by the last part of its URL, which is the same here as for Apple's, so only the `.package` line changes and each `package:` name stays. Where another dependency still takes `https://github.com/apple/swift-protobuf`, the root package also sets a mirror, and SwiftPM fetches this fork in its place:

```sh
swift package config set-mirror --original https://github.com/apple/swift-protobuf --mirror https://github.com/rule-forks/swift-protobuf
swift package config set-mirror --original https://github.com/apple/swift-protobuf.git --mirror https://github.com/rule-forks/swift-protobuf
```

SwiftPM reads the two spellings of the address as two, and packages such as grpc-swift-protobuf write the second. Remove a `Package.resolved` that still pins Apple's package before the next resolve: its commit is in this repository's history too, so SwiftPM would keep it.

A scratch package on Linux with Swift 6.4.4 that also takes grpc-swift-protobuf 2.5.0 proved these lines on 25 December 2026: with the mirror it generates code with `SwiftProtobufPlugin`, builds and runs. Without the mirror the two addresses are one package identity, and `swift build` had not finished after 20 minutes.

On Apple platforms a mirror helps only where the package that takes the original declares version 27 too: SwiftPM refuses a package that depends on one with a higher minimum version than its own. Most libraries declare a lower one, and such a library needs a fork of its own before it can stand beside this one there. Linux has no such limit.

Name the branch `main`: there are no version tags until rule.codes' packages have theirs. It builds with Swift 6.4 for Linux and for macOS, iOS, tvOS, watchOS and visionOS 27.

The traits are Apple's: `BinaryDelimitedStreams` and `FieldMaskUtilities`, both on by default.

The fork's own tests, in `Fork Tests`, cover what Apple's tests do not reach: every length of `bytes`, malformed Base64, the edges of timestamps and durations, and the size of signed varints. They pass against Apple's 1.44.0 too.

`rule codes fork input` gives this package and Apple's the same messages of Apple's test types, made from a seed by `Tests/Same Input`, in binary, JSON and text form, valid and broken, and finds no difference.

Apple also tests with small packages of their own, which `swift test` at the root does not reach. They are not on `main`, because a library here is one package, but they are in this repository's history. All of them pass against this fork on Linux with nothing changed:

| Folder | What it shows |
|---|---|
| `CompileTests/MultiModule` | generated code spread over modules with `import public` |
| `CompileTests/ExperimentalHiddenNames` | code generated with hidden names |
| `CompileTests/InternalImportsByDefault` | the plugin's code in a module that imports internally by default, warnings as errors |
| `CompileTests/NonisolatedDeclarations` | the plugin's code in a module isolated to the main actor |
| `CompileTests/LinkageTest` | without traits, a program on Linux does not link the full Foundation |
| `PluginExamples` | the build plugin with each of its settings |
| `FuzzTesting` | the inputs that once broke Apple's readers |

To run them, clone the repository into its default folder, `swift-protobuf`, which their manifests expect, and take them from the commit of Apple's 1.44.0:

```sh
git clone https://github.com/rule-forks/swift-protobuf
cd swift-protobuf
git checkout d872f9c7082449ce9319f7c427afc411422be4de -- Makefile CompileTests PluginExamples FuzzTesting scripts/run-linkage-test.sh
make compile-tests test-spm-plugin
scripts/run-linkage-test.sh
FuzzTesting/do_build.sh --run-regressions
```

On macOS each of their manifests also needs the `platforms` line above.

Apple's benchmarks, conformance runner, reference output, documentation and the protos its generated files come from are not here. They are in Apple's repository.

No rule.codes package depends on this one.

## License

This package's own code is under AGPL 3.0 only, in `LICENSE`. rule.codes sells a commercial licence for it at https://rule.codes. The names, tests and the code marked above as Apple's are Apple's and are under the Apache License 2.0 with its Runtime Library Exception, in `LICENSE-APACHE`. The generated well-known types come from Google's Protocol Buffers, under the BSD licence in `Sources/protobuf/protobuf/LICENSE`. `protoc` holds Protocol Buffers and Abseil, whose licences are beside their sources in `Sources/protobuf`. Each file that comes from Apple keeps its header, and says so where it was changed.
