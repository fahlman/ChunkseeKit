import Foundation
import GameFacts
import Testing
import ToolSupport

@Suite struct ToolFilesTests {
    /// The generator's files in a made-up repository that also has these.
    private func toolFiles(with others: [String], link: String? = nil) throws -> ToolFiles {
        let manager = FileManager.default
        let root = manager.temporaryDirectory.appending(path: "tool-files-\(UUID())")
        defer { try? manager.removeItem(at: root) }
        let usual = ["Scripts/Support/JSON.swift", "Scripts/GameFacts/ExtractFacts.java", "Scripts/GameFacts/README.md",
                     "Scripts/GameFacts/Generator/Blocks.swift", "Scripts/GameFacts/Command/main.swift"]
        for path in usual + others {
            let file = root.appending(path: path)
            try manager.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data().write(to: file)
        }
        if let link {
            try manager.createSymbolicLink(at: root.appending(path: link), withDestinationURL: root.appending(path: "Scripts/GameFacts/Command"))
        }
        return try ToolFiles(under: root)
    }

    @Test func helpersInFoldersInsideAreRecorded() throws {
        let files = try toolFiles(with: ["Scripts/Support/Game/Question.swift", "Scripts/GameFacts/Generator/Old/Deep/Rules.swift",
                                         "Scripts/GameFacts/Older/ExtractRules.java", "Scripts/GameFacts/Tests/RuleTests.swift",
                                         "Scripts/Support/.hidden", "Scripts/GameFacts/.hidden/Extract.java"])
        #expect(files.extractors == ["Scripts/GameFacts/ExtractFacts.java", "Scripts/GameFacts/Older/ExtractRules.java",
                                     "Scripts/EntityTypes/ExtractEntityTypes.java"])
        #expect(files.swift == ["Scripts/Support/Game/Question.swift", "Scripts/Support/JSON.swift",
                                "Scripts/GameFacts/Generator/Blocks.swift", "Scripts/GameFacts/Generator/Old/Deep/Rules.swift",
                                "Scripts/GameFacts/Command/main.swift", "Scripts/Package.swift"])
    }

    @Test(arguments: ["Scripts/Support/names.json", "Scripts/GameFacts/Generator/Old/helper.c"])
    func aFileTheRecordWouldMissIsRefused(path: String) {
        #expect(throws: ToolError.self) { try toolFiles(with: [path]) }
    }

    @Test func aLinkIsRefused() {
        #expect(throws: ToolError.self) { try toolFiles(with: [], link: "Scripts/GameFacts/Generator/More") }
    }

    /// A tool that changed after its last run leaves an old record.
    @Test func theRecordIsOfTheseFiles() throws {
        let root = URL(filePath: #filePath).appending(path: "../../../..").standardizedFileURL
        let files = try ToolFiles(under: root)
        let recorded = try JSON(contentsOf: root.appending(path: "Scripts/GameFacts/source.json"))["toolSHA256"].object
        #expect(recorded.names.sorted() == (files.extractors + files.swift).sorted())
        for (path, hash) in recorded.sorted {
            let actual = sha256(try Data(contentsOf: root.appending(path: path)))
            #expect(hash == .string(actual), "\(path) changed after the last run")
        }
    }
}
