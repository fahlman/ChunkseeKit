import Foundation
import Testing
@testable import GameFacts
import ToolSupport

/// Facts in a form the generator wasn't written for.
@Suite struct ExtractedFactsTests {
    private func parse(_ text: String) throws -> JSON {
        try JSON(parsing: Data(text.utf8))
    }

    private func blockDefaults(_ blocks: String) throws -> String {
        let extraction = try Extraction(facts: parse(#"{"blockDefaults":\#(blocks)}"#), entities: .object([:]), asked: .object([:]))
        return try GameFacts.blockDefaults(extraction)[0].text
    }

    /// Such a block gets no entry, so its name would otherwise go unseen.
    @Test func aBlockWithoutPropertiesNeedsAName() throws {
        let text = try blockDefaults(#"{"minecraft:stone":{"properties":{}},"minecraft:lever":{"properties":{"powered":"false"}}}"#)
        #expect(text.contains("minecraft:lever") && !text.contains("minecraft:stone"))
        #expect(throws: ToolError.self) {
            try blockDefaults(#"{"Stone":{"properties":{}},"minecraft:lever":{"properties":{"powered":"false"}}}"#)
        }
    }

    /// One rename table with these versions, and nothing else that matters.
    private func renames(steps: [Int], attributeSteps: [Int]) throws -> String {
        let blocks = steps.map { #"{"kind":"block","version":\#($0),"source":"Fix","name":"rename","changes":{"minecraft:a":"minecraft:b"}}"# }
        let attributes = attributeSteps.map { #"{"version":\#($0),"source":"Fix","name":"rename","changes":{"a":"b"},"prefixes":[]}"# }
        let facts = #"{"steps":[\#(blocks.joined(separator: ","))],"attributeSteps":[\#(attributes.joined(separator: ","))],"#
            + #""entityIntroductions":{},"numericItems":{"source":"Fix","boundary":1,"fallback":"minecraft:air","mappings":{}},"#
            + #""itemNames":{"source":"Fix","boundary":1,"mappings":{}},"itemDamageChanges":[]}"#
        return try saveRenameTables(parse(facts)).text
    }

    @Test func renamesStartAtMinusOneAndStayInOrder() throws {
        #expect(try renames(steps: [-1, 5, 5, 9], attributeSteps: [-1, 7]).contains("static let lastVersion = 9"))
        #expect(try renames(steps: [3], attributeSteps: []).contains("static let lastVersion = 3"))
    }

    @Test(arguments: [([-2, 5], [7]), ([5], [-2, 7]), ([5, 4], [7]), ([5], [7, 6]), ([], [7])] as [([Int], [Int])])
    func otherRenameVersionsAreRefused(steps: [Int], attributeSteps: [Int]) {
        #expect(throws: ToolError.self) { try renames(steps: steps, attributeSteps: attributeSteps) }
    }

    /// The size that an old border moves to when its save doesn't say is 0.
    @Test func aDecimalBorderFactCanBeZero() throws {
        func written(_ size: String) throws -> String {
            let extraction = try Extraction(facts: parse(#"{"portals":{}}"#), entities: .object([:]),
                                            asked: parse(#"{"worldBorder":{"someSize":\#(size)}}"#))
            return try portalFacts(extraction)[0].text
        }
        #expect(try written("0.0").contains("static let someSize = 0.0\n"))
        for refused in ["-1.0", "0", "null"] {
            #expect(throws: ToolError.self) { try written(refused) }
        }
    }
}
