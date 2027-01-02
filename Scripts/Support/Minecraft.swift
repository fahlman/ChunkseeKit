/// Asks Minecraft's own code. The Java program on the other side only passes questions on, and returns answers as they
/// are: what to ask, the saves that go in, checks and conclusions belong in the Swift that uses this.
///
/// These are the four kinds of questions that have a use so far. None needs to keep a game object between questions.
/// One that does would name it by a tagged reference of that run, never by a plain number.
package struct Minecraft {
    private let answer: (JSON.Object) throws -> JSON

    /// `answer` puts one question to the program, or makes up a reply in tests.
    package init(answer: @escaping (JSON.Object) throws -> JSON) {
        self.answer = answer
    }

    /// The number, text or flag that is in a static field, or in a field of the object there.
    package func value(_ type: String, _ fields: String...) throws -> JSON {
        try answer(["ask": .string("value"), "class": .string(type), "fields": .array(fields.map(JSON.string))])
    }

    /// The instructions of one method that the class itself declares.
    package func code(of method: Method) throws -> [Instruction] {
        let found = try answer(["ask": .string("code"), "method": method.json])
        guard try Method(found["method"]) == method else { throw ToolError("Asked for \(method), got \(try found["method"].text())") }
        return try found["instructions"].array.map(Instruction.init)
    }

    /// Every upgrade step, in the game's order.
    package func steps() throws -> [UpgradeStep] {
        try answer(["ask": .string("steps")]).array.map {
            UpgradeStep(type: try $0["class"].string, version: try $0["version"].int, part: try $0["part"].int)
        }
    }

    /// What the game's upgrades make of a save, from one data version to another. `type` is the game's name for the kind
    /// of save. The game's own converter writes the answer as JSON, which doesn't tell a byte from a long, or a float from
    /// a double: nothing can be concluded about that from it.
    package func upgrade(_ save: SavedTag, as type: String, from: Int, to: Int) throws -> JSON {
        try answer(["ask": .string("upgrade"), "type": .string(type), "save": .string(save.text), "from": .int(from), "to": .int(to)])
    }
}

/// One of the game's upgrade steps.
package struct UpgradeStep: Equatable, Sendable {
    package let type: String, version: Int
    /// Several steps can share a version. The first ones have part 0.
    package let part: Int
}

/// Which method, with its types as the class file has them, such as `(ID)Ljava/lang/String;`.
package struct Method: Equatable, Sendable, CustomStringConvertible {
    package let type: String, name: String, descriptor: String

    package init(_ type: String, _ name: String, _ descriptor: String) {
        self.type = type
        self.name = name
        self.descriptor = descriptor
    }

    init(_ json: JSON) throws {
        self.init(try json["class"].string, try json["name"].string, try json["descriptor"].string)
    }

    var json: JSON { .object(["class": .string(type), "name": .string(name), "descriptor": .string(descriptor)]) }

    package var description: String { "\(type).\(name)\(descriptor)" }
}

/// One instruction as the class file has it. Only what its kind of instruction has isn't nil.
package struct Instruction: Equatable, Sendable {
    /// The class file format's name for it, such as `ALOAD_1`.
    package let name: String
    /// The variable it loads or stores. A static method's variables begin with its arguments.
    package let variable: Int?
    /// The number or text it loads, and `int`, `long`, `float`, `double` or a class for which it is.
    package let constant: JSON?, constantType: String?
    /// The method it calls. For a function made from another method, that other method.
    package let method: Method?

    init(_ json: JSON) throws {
        name = try json["name"].string
        variable = try json.optional("variable")?.int
        constant = try json.optional("constant")
        constantType = try json.optional("constantType")?.string
        method = try json.optional("method").map { try Method($0) }
    }
}
