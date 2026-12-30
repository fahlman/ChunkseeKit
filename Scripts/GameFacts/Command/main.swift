import Foundation
import GameFacts
import ToolSupport

// Regenerates the facts Minecraft keeps in its code from an installed, hash-checked release.
// Run it from the repository's top folder. See Scripts/GameFacts/README.md.

runTool {
    var arguments = Array(CommandLine.arguments.dropFirst())
    let checksOnly = arguments.last == "--check"
    if checksOnly { arguments.removeLast() }
    guard arguments.count == 4 else {
        throw ToolError("Usage: regenerate-game-facts <minecraft folder> <Java home> <new evidence folder> <release> "
                        + "[--check]")
    }
    let folders = arguments.prefix(3).map { URL(filePath: $0, directoryHint: .isDirectory).standardizedFileURL }
    let root = URL.currentDirectory()

    // Every extractor in the folder is compiled, so a new one can't be left out of the record.
    let extractors = try files(in: "Scripts/GameFacts", under: root, ending: ".java")
        + ["Scripts/EntityTypes/ExtractEntityTypes.java"]
    let tools = try ["Scripts/Support", "Scripts/GameFacts/Generator", "Scripts/GameFacts/Command"].flatMap {
        try files(in: $0, under: root, ending: ".swift")
    } + ["Scripts/Package.swift"]

    let release = try InstalledRelease(arguments[3], in: folders[0])
    guard try release.version["stable"].bool else { throw ToolError("Facts are only generated from a stable release.") }
    let evidence = try Evidence(folders[2])
    var provenance: JSON.Object = [
        "minecraft": release.version,
        "clientSHA1": .string(release.clientSHA1),
        "toolSHA256": try hashes((extractors + tools).map { ($0, root.appending(path: $0)) }),
        "categories": .array(factCategoryNames.map(JSON.string)),
    ]
    try evidence.write(JSON.object(provenance).text(indented: true) + "\n", to: "inputs.json")
    try evidence.write(hashes(release.libraries.map { ($0.path(percentEncoded: false), $0) }).text(indented: true) + "\n",
                       to: "libraries.json")

    let java = folders[1].appending(path: "bin")
    func tool(_ name: String) -> String { java.appending(path: name).path(percentEncoded: false) }
    let classes = evidence.folder.path(percentEncoded: false), dataVersion = try release.version["world_version"].int
    func inGame(_ arguments: String...) -> [String] {
        [tool("java"), "-Djava.awt.headless=true", "-cp", classes + ":" + release.classpath] + arguments
    }
    try evidence.run([
        [tool("javac"), "-cp", release.classpath, "-d", classes]
            + extractors.map { root.appending(path: $0).path(percentEncoded: false) },
        inGame("ExtractGameFacts", evidence.path("facts.raw.json"), evidence.path("entity-types.raw.json"), String(dataVersion)),
    ])
    let asked = try Conversation.hold(with: inGame("AskMinecraft"), in: evidence) {
        try askedFacts(from: $0, currentVersion: dataVersion)
    }

    // The game's own maps don't promise an order, so the recorded hashes are of sorted copies.
    var extractedHashes = JSON.Object()
    func recorded(_ value: JSON, as name: String) throws -> JSON {
        let text = value.text(indented: true) + "\n"
        try evidence.write(text, to: name)
        _ = extractedHashes.append(name, .string(sha256(Data(text.utf8))))
        return value
    }
    let extraction = try Extraction(facts: recorded(JSON(contentsOf: evidence.file("facts.raw.json")), as: "facts.json"),
                                    entities: recorded(JSON(contentsOf: evidence.file("entity-types.raw.json")), as: "entity-types.json"),
                                    asked: recorded(.object(asked), as: "asked.json"))
    _ = provenance.append("extractedSHA256", .object(extractedHashes))

    var outputs = try generatedFiles(from: extraction).map { (path: $0.path, text: $0.text) }
    outputs.append(("Scripts/GameFacts/source.json", JSON.object(provenance).text(indented: true) + "\n"))
    for output in outputs {
        try evidence.write(output.text, to: URL(filePath: output.path).lastPathComponent)
    }
    if checksOnly {
        let different = outputs.filter { (try? Data(contentsOf: root.appending(path: $0.path))) != Data($0.text.utf8) }
        guard different.isEmpty else {
            throw ToolError("These files differ from the generated ones: " + different.map(\.path).joined(separator: ", "))
        }
    } else {
        for output in outputs { try Data(output.text.utf8).write(to: root.appending(path: output.path)) }
    }
    print("\(try release.version["name"].string): \(checksOnly ? "checked" : "generated") \(outputs.count) files; "
          + "client SHA-1 \(release.clientSHA1)")
}

/// Paths from the repository's top folder, in name order.
private func files(in folder: String, under root: URL, ending suffix: String) throws -> [String] {
    let path = root.appending(path: folder).path(percentEncoded: false)
    guard let names = try? FileManager.default.contentsOfDirectory(atPath: path) else {
        throw ToolError("There is no \(folder) here. Run this from ChunkseeKit's top folder.")
    }
    return names.filter { $0.hasSuffix(suffix) }.sorted(by: inCodeOrder).map { folder + "/" + $0 }
}

private func hashes(_ files: [(name: String, file: URL)]) throws -> JSON {
    var hashes = JSON.Object()
    for (name, file) in files { _ = hashes.append(name, .string(sha256(try Data(contentsOf: file)))) }
    return .object(hashes)
}
