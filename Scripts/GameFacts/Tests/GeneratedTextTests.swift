import Foundation
import Testing
@testable import GameFacts
import ToolSupport

@Suite struct InterpretationDigestTests {
    private let texts = Dictionary(uniqueKeysWithValues: LibraryFile.allCases.map { ($0, "original \($0.rawValue)") })

    private func domainsChanged(by file: LibraryFile) throws -> Set<CacheDomain> {
        var changed = texts
        changed[file] = "different facts"
        let before = try interpretationDigests(texts), after = try interpretationDigests(changed)
        return Set(CacheDomain.allCases.filter { before[$0] != after[$0] })
    }

    @Test func aChangeReachesOnlyTheResultsThatUseIt() throws {
        #expect(try domainsChanged(by: .lightStorage) == [.light])
        #expect(try domainsChanged(by: .mapColors) == [.assets])
        #expect(try domainsChanged(by: .legacyChunkFacts) == [.terrain, .light, .regionFacts])
        #expect(try domainsChanged(by: .statisticUnits) == [])
    }

    @Test func aMissingFileIsRefused() {
        var missing = texts
        missing[.lightStorage] = nil
        #expect(throws: ToolError.self) { try interpretationDigests(missing) }
    }

    /// The library's identities belong to the files beside them.
    @Test func checkedInIdentitiesMatchTheirFiles() throws {
        let root = URL(filePath: #filePath).appending(path: "../../../..").standardizedFileURL
        var checkedIn = [LibraryFile: String]()
        for file in LibraryFile.allCases {
            checkedIn[file] = try String(contentsOf: root.appending(path: file.path), encoding: .utf8)
        }
        let expected = try interpretationDigestFile(checkedIn)
        #expect(try String(contentsOf: root.appending(path: expected.path), encoding: .utf8) == expected.text)
    }
}

@Suite struct SourceTextTests {
    @Test func literalsAreValidSwift() {
        #expect(literal("say \"hi\"\\\n\u{1}é") == #""say \"hi\"\\\n\u{1}é""#)
        #expect(dictionary([]) == "[:]")
        #expect(dictionary([("1", "\"a\""), ("2", "\"b\"")]) == #"[1: "a", 2: "b"]"#)
    }

    @Test func identifiersNeedANamespaceAndAPath() throws {
        #expect(try identifier("minecraft:entity/cat-1") == #""minecraft:entity/cat-1""#)
        for text in ["stone", "minecraft:", ":stone", "Minecraft:stone", "a:b:c", "minecraft:stone\n"] {
            #expect(throws: ToolError.self) { try identifier(text) }
        }
    }

    @Test func wrappedLinesHoldUpToOneHundredCharacters() {
        let word = String(repeating: "a", count: 33)
        #expect(wrapped([word, word, word + "a"]) == ["\(word) \(word)", word + "a"])
        #expect(wrapped([word, word, String(word.dropLast())]) == ["\(word) \(word) \(word.dropLast())"])
        let long = String(repeating: "b", count: 120)
        #expect(wrapped(["a", long, "c"]) == ["a", long, "c"])
        #expect(wrapped([]) == [])
    }
}
