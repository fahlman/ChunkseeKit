/// A piece of a save, made up as input for the game's own code. Each number keeps the size it has in a file, because
/// some upgrades look at it. It has only the kinds of tags that are in use.
package enum SavedTag: Sendable, ExpressibleByDictionaryLiteral {
    case int(Int32), long(Int64), double(Double)
    case compound([(name: String, value: SavedTag)])

    package init(dictionaryLiteral members: (String, SavedTag)...) {
        self = .compound(members.map { (name: $0, value: $1) })
    }

    /// The text form that the game's own parser reads, as in its commands.
    package var text: String {
        get throws {
            switch self {
            case .int(let value): return "\(value)"
            case .long(let value): return "\(value)L"
            case .double(let value):
                guard value.isFinite else { throw ToolError("The game's text form has no \(value)") }
                return "\(value)d"
            case .compound(let members):
                guard Set(members.map(\.name)).count == members.count else {
                    throw ToolError("A made-up save has one name twice: \(members.map(\.name).joined(separator: ", "))")
                }
                return "{" + (try members.map { "\(Self.quoted($0.name)):\(try $0.value.text)" }).joined(separator: ",") + "}"
            }
        }
    }

    private static func quoted(_ text: String) -> String {
        "\"" + text.replacing("\\", with: "\\\\").replacing("\"", with: "\\\"") + "\""
    }
}
