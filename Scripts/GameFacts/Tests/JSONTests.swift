import Foundation
import Testing
import ToolSupport

@Suite struct JSONTests {
    private func parse(_ text: String) throws -> JSON {
        try JSON(parsing: Data(text.utf8))
    }

    @Test func equalValuesHaveEqualTextWhateverTheirOrderAndSpacing() throws {
        let first = try parse(#"{"steps":[{"output":{"b":2,"a":1},"name":"proof"}],"unicode":"\u00e9"}"#)
        let second = try parse("{ \"unicode\": \"é\", \"steps\": [ { \"name\": \"proof\", \"output\": {\"a\": 1, \"b\": 2} } ] }\n")
        #expect(first == second)
        #expect(first.text(indented: true) == second.text(indented: true))
        #expect(try parse(first.text(indented: true)) == first)
    }

    @Test func arrayOrderAndValuesChangeTheText() throws {
        let texts = try [#"{"steps":[1,2]}"#, #"{"steps":[2,1]}"#, #"{"steps":[1,3]}"#].map { try parse($0).text(indented: true) }
        #expect(Set(texts).count == 3)
    }

    /// `source.json` records hashes of text in this exact format.
    @Test func recordedFormat() throws {
        let value = try parse(#"{"b":[1,1.0,3.8705766E-6,-0.5,30000000.0],"a":{},"c":[],"d":{"😀\n\"\\\u0001":null}}"#)
        #expect(value.text(indented: true) == #"""
        {
          "a": {},
          "b": [
            1,
            1.0,
            3.8705766e-06,
            -0.5,
            30000000.0
          ],
          "c": [],
          "d": {
            "\ud83d\ude00\n\"\\\u0001": null
          }
        }
        """#)
        #expect(try value["d"].text(asciiOnly: false) == #"{"😀\n\"\\\u0001":null}"#)
    }

    @Test func membersKeepTheirWrittenOrder() throws {
        #expect(try parse(#"{"b":1,"a":2,"10":3}"#).object.names == ["b", "a", "10"])
        #expect(try parse(#"{"10":1,"9":2}"#).object.byNumber.map(\.number) == [9, 10])
    }

    @Test(arguments: ["", "{", "[1,]", #"{"a":1,"a":2}"#, "1 2", #""\ud83d""#, "NaN", "\"a\nb\"", "tru"])
    func brokenTextIsRefused(_ text: String) {
        #expect(throws: ToolError.self) { try parse(text) }
    }
}
