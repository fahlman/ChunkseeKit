import CryptoKit
import Foundation
import Testing
@testable import ChunkseeKit

/// Evidence-only probe for the current accessors, without replacement conversions or expected results.
@Suite struct SavedNumericReaderProbe {
    private struct Manifest: Decodable {
        let sourceSHA256: String
        let cases: [Input]
    }
    private struct Input: Decodable {
        let `case`: String
        let path: String
        let bytes: Int
        let sha256: String
    }

    @Test func captureExistingReaders() throws {
        let root = URL(filePath: "/Users/ryan/Developer/ChunkseeKit-runs/saved-field-codecs-evidence")
        let inputs = root.appendingPathComponent("matrix-inputs")
        let destination = URL(filePath: try #require(
            ProcessInfo.processInfo.environment["CHUNKSEE_SAVED_NUMERIC_OUTPUT"]))
            .standardizedFileURL
        // The controller chooses a fresh evidence file, never a world or a product source file.
        try #require(destination.deletingLastPathComponent().path.hasPrefix(root.path + "/"))
        try #require(!FileManager.default.fileExists(atPath: destination.path))
        let manifestBytes = try Data(contentsOf: inputs.appendingPathComponent("manifest.json"))
        try #require(Self.hash(manifestBytes) == "bc90cc2e668854d2e42eb815557c8f87e77b7cc32e3c2d9796be007b9d610d02")
        let manifest = try JSONDecoder().decode(Manifest.self, from: manifestBytes)
        try #require(manifest.sourceSHA256 == "f143af92a664b87a52a29697d0de196a5a4730e44eaa8359769956348c0c4fea")
        try #require(manifest.cases.count == 190 && Set(manifest.cases.map(\.case)).count == 190)
        try #require(FileManager.default.createFile(atPath: destination.path, contents: nil))
        let output = try FileHandle(forWritingTo: destination)
        defer { try? output.close() }
        var rows = 0

        for input in manifest.cases {
            try #require(!input.path.contains("/") && input.path.hasSuffix(".nbt"))
            let bytes = try Data(contentsOf: inputs.appendingPathComponent(input.path))
            try #require(bytes.count == input.bytes && Self.hash(bytes) == input.sha256)
            let decoded = try NBT.read(Array(bytes))
            try #require(decoded.name.isEmpty && decoded.value.tagType == .compound)
            let tag = decoded.value["value"]
            let results: [(String, [String: Any])] = [
                ("rawSavedTag", Self.raw(tag)),
                ("NBT.int", Self.optional(tag?.int) { Self.integer($0, kind: "Swift.Int") }),
                ("NBT.double", Self.optional(tag?.double, Self.double)),
                ("NBT.bool", Self.optional(tag?.bool) { ["state": "value", "kind": "Swift.Bool", "boolean": $0] }),
                ("NBT.javaInt", Self.optional(tag?.javaInt) { Self.integer($0, kind: "Swift.Int32") }),
                ("NBT.javaFloat", Self.optional(tag?.javaFloat, Self.float)),
            ]
            for (path, outcome) in results {
                let row: [String: Any] = [
                    "case": input.case, "ingress": "saved-named-root", "path": path,
                    "inputTag": tag.map { String($0.tagType.rawValue) } ?? "missing",
                    "outcome": outcome,
                ]
                var encoded = try JSONSerialization.data(withJSONObject: row, options: [.sortedKeys])
                encoded.append(0x0a)
                try output.write(contentsOf: encoded)
                rows += 1
            }
            // Preserve complete preceding cases if a later input or accessor fails.
            try output.synchronize()
        }
        try #require(rows == 1140)
    }

    private static func hash(_ value: Data) -> String {
        SHA256.hash(data: value).map { String(format: "%02x", $0) }.joined()
    }

    private static func optional<T>(_ value: T?, _ encode: (T) -> [String: Any]) -> [String: Any] {
        guard let value else { return ["state": "absent"] }
        return ["state": "present", "value": encode(value)]
    }

    private static func integer<T: BinaryInteger>(_ value: T, kind: String) -> [String: Any] {
        ["state": "value", "kind": kind, "decimal": String(value)]
    }

    private static func float(_ value: Float) -> [String: Any] {
        ["state": "value", "kind": "Swift.Float", "bits": String(format: "%08x", value.bitPattern)]
    }

    private static func double(_ value: Double) -> [String: Any] {
        ["state": "value", "kind": "Swift.Double", "bits": String(format: "%016llx", value.bitPattern)]
    }

    private static func raw(_ value: NBT?) -> [String: Any] {
        guard let value else { return ["state": "absent"] }
        switch value {
        case .byte(let value): return integer(value, kind: "NBT.byte")
        case .short(let value): return integer(value, kind: "NBT.short")
        case .int(let value): return integer(value, kind: "NBT.int")
        case .long(let value): return integer(value, kind: "NBT.long")
        case .float(let value): return float(value)
        case .double(let value): return double(value)
        default: return ["state": "nonnumeric", "tagType": String(value.tagType.rawValue)]
        }
    }
}
