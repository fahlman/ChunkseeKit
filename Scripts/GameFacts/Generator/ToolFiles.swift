import Foundation
import ToolSupport

/// The generator's own files, as paths from the repository's top folder. `source.json` records their hashes, so none of
/// them can be missed.
package struct ToolFiles {
    /// Every extractor is compiled, also one in a folder inside.
    package let extractors: [String]
    package let swift: [String]

    package init(under root: URL) throws {
        extractors = try files(in: "Scripts/GameFacts", under: root).filter { $0.hasSuffix(".java") }
            + ["Scripts/EntityTypes/ExtractEntityTypes.java"]
        // The generator's targets in `Scripts/Package.swift`. SwiftPM builds each from its folder and all folders inside.
        let sources = try ["Scripts/Support", "Scripts/GameFacts/Generator", "Scripts/GameFacts/Command"].flatMap {
            try files(in: $0, under: root)
        }
        if let other = sources.first(where: { !$0.hasSuffix(".swift") }) {
            throw ToolError("\(other) isn't Swift, but it is in a folder that the generator is built from.")
        }
        swift = sources + ["Scripts/Package.swift"]
    }
}

/// Every file in a folder and the folders inside it, in name order. SwiftPM leaves out hidden files, and so does this.
private func files(in folder: String, under root: URL) throws -> [String] {
    let manager = FileManager.default, top = root.appending(path: folder).path(percentEncoded: false)
    guard let names = try? manager.subpathsOfDirectory(atPath: top) else {
        throw ToolError("There is no \(folder) here. Run this from ChunkseeKit's top folder.")
    }
    let visible = names.filter { !$0.split(separator: "/").contains { $0.hasPrefix(".") } }
    return try visible.filter { name in
        let type = try manager.attributesOfItem(atPath: top + "/" + name)[.type] as? FileAttributeType
        // SwiftPM might follow a link to more files.
        guard type == .typeRegular || type == .typeDirectory else { throw ToolError("\(folder)/\(name) is neither a file nor a folder.") }
        return type == .typeRegular
    }.sorted(by: inCodeOrder).map { folder + "/" + $0 }
}
