import Foundation
import ToolSupport

// Collects the official entity classes and the code that saves a mob, for the versions named.
// Nothing here goes into the library. Run it from the repository's top folder. See
// Scripts/EntityTypes/README.md.

runTool {
    let arguments = Array(CommandLine.arguments.dropFirst())
    guard arguments.count >= 4 else {
        throw ToolError("Usage: collect-entity-types <minecraft folder> <Java home> <new evidence folder> <version> "
                        + "[<version> ...]")
    }
    let folders = arguments.prefix(3).map { URL(filePath: $0, directoryHint: .isDirectory).standardizedFileURL }
    let extractor = URL.currentDirectory().appending(path: "Scripts/EntityTypes/ExtractEntityTypes.java")
        .path(percentEncoded: false)
    guard FileManager.default.fileExists(atPath: extractor) else {
        throw ToolError("There is no Scripts/EntityTypes here. Run this from ChunkseeKit's top folder.")
    }
    let java = folders[1].appending(path: "bin")
    func tool(_ name: String) -> String { java.appending(path: name).path(percentEncoded: false) }

    let all = try Evidence(folders[2])
    for version in arguments.dropFirst(3) {
        let release = try InstalledRelease(version, in: folders[0])
        let evidence = try Evidence(all.file(version))
        try evidence.write(release.clientSHA1 + "\n", to: "client-sha1.txt")
        let classes = evidence.folder.path(percentEncoded: false)
        try evidence.run([
            [tool("javac"), "-cp", release.classpath, "-d", classes, extractor],
            [tool("java"), "-Djava.awt.headless=true", "-cp", classes + ":" + release.classpath,
             "ExtractEntityTypes", evidence.path("entity-types.json")],
            [tool("javap"), "-c", "-p", "-classpath", release.classpath, "net.minecraft.world.entity.Mob"],
        ])
        let types = try JSON(contentsOf: evidence.file("entity-types.json")).object.sorted
        let mobs = try types.filter { try $0.value["mob"].bool }
        print("\(version) / \(try release.version["world_version"].int): \(types.count) types, \(mobs.count) mobs; "
              + "client SHA-1 \(release.clientSHA1)")
    }
}
