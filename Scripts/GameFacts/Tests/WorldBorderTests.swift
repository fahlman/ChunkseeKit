import Foundation
import Testing
@testable import GameFacts
import ToolSupport

@Suite struct WorldBorderTests {
    private typealias Replies = [String: String]

    private static let fix = "net.minecraft.util.filefix.fixes.LevelDatToSavedDataFileFix"
    private static let file = "Lnet/minecraft/util/filefix/access/FileAccess;", tag = "Lcom/mojang/serialization/Dynamic;"
    private static let writeAll = method(fix, "extractWorldBorderToFiles", "(\(file)\(file)\(file)\(tag))\(tag)")
    private static let writeOne = method(fix, "extractWorldBorderToFile", "(\(file)\(tag)D)V")
    private static let divideX = method(fix, "lambda$x", "(D\(tag))\(tag)"), divideZ = method(fix, "lambda$z", "(D\(tag))\(tag)")

    private static func method(_ type: String, _ name: String, _ descriptor: String) -> String {
        #"{"class":"\#(type)","descriptor":"\#(descriptor)","name":"\#(name)"}"#
    }

    private static func dynamic(_ name: String, _ descriptor: String) -> String {
        #"{"name":"INVOKEVIRTUAL","method":\#(method("com.mojang.serialization.Dynamic", name, descriptor))}"#
    }

    private static func load(_ kind: String, _ variable: Int) -> String {
        #"{"name":"\#(kind)_\#(variable)","variable":\#(variable)}"#
    }

    private static func constant(_ text: String, _ type: String = "double") -> String {
        #"{"name":"LDC","constant":\#(text),"constantType":"\#(type)"}"#
    }

    private static func question(_ method: String) -> String {
        #"{"ask":"code","method":\#(method)}"#
    }

    private static func code(_ method: String, _ instructions: [String]) -> String {
        #"{"method":\#(method),"instructions":[\#(instructions.joined(separator: ","))]}"#
    }

    /// The calls for the three files, each with its divisor.
    private static func files(_ divisors: [String], in order: [Int] = [0, 1, 2]) -> [String] {
        zip(order, divisors).flatMap { [load("ALOAD", $0), load("ALOAD", 3), $1, #"{"name":"INVOKESTATIC","method":\#(writeOne)}"#] }
            + [#"{"name":"ARETURN"}"#]
    }

    private static func update(_ coordinate: String, with method: String, divisor variable: Int = 2) -> [String] {
        [constant("\"\(coordinate)\"", "java.lang.String"), load("DLOAD", variable), #"{"name":"INVOKEDYNAMIC","method":\#(method)}"#,
         dynamic("update", "(Ljava/lang/String;Ljava/util/function/Function;)\(tag)")]
    }

    private static func division(_ operation: String = "DDIV") -> [String] {
        [load("ALOAD", 2), load("ALOAD", 2), constant("0.0"), dynamic("asDouble", "(D)D"), load("DLOAD", 0), #"{"name":"\#(operation)"}"#,
         dynamic("createDouble", "(D)\(tag)"), #"{"name":"ARETURN"}"#]
    }

    private static func setting(_ name: String) -> String {
        #"{"ask":"value","class":"net.minecraft.world.level.border.WorldBorder$Settings","fields":["DEFAULT","\#(name)"]}"#
    }

    private static func steps(legacyPart: Int = 0) -> String {
        #"[{"class":"net.minecraft.util.datafix.fixes.LegacyWorldBorderFix","version":100,"part":\#(legacyPart)},"#
            + #"{"class":"net.minecraft.util.datafix.fixes.WorldBorderWarningTimeFix","version":110,"part":0}]"#
    }

    private static func legacy(_ settings: String) -> String {
        #"{"ask":"upgrade","from":99,"save":"{\#(settings)}","to":100,"type":"LEVEL"}"#
    }

    /// An old border with only a movement time, and one with a size and warnings too.
    private static let bare = legacy(#"\"BorderSizeLerpTime\":12345L"#)
    private static let sized = legacy(#"\"BorderSize\":2000.0d,\"BorderSizeLerpTime\":12345L,\"BorderWarningTime\":7.9d,\"BorderWarningBlocks\":9.9d"#)

    /// What an upgrade made of one, with some values changed.
    private static func border(_ values: [String: String], _ changes: [String: String]) -> String {
        let members = values.merging(changes) { $1 }.sorted { $0.key < $1.key }.map { "\"\($0)\":\($1)" }
        return "{\"world_border\":{\(members.joined(separator: ","))}}"
    }

    private static func fromBare(_ changes: [String: String] = [:]) -> String {
        border(["center_x": "0.0", "center_z": "0.0", "size": "700.0", "lerp_target": "2.5", "lerp_time": "12345",
                "damage_per_block": "0.3", "safe_zone": "6.0", "warning_blocks": "4", "warning_time": "3"], changes)
    }

    private static func fromSized(_ changes: [String: String] = [:]) -> String {
        border(["size": "2000.0", "lerp_target": "2.5", "lerp_time": "12345", "warning_blocks": "9", "warning_time": "7"], changes)
    }

    private static func upgrade(_ time: Int, _ from: Int, _ to: Int) -> String {
        #"{"ask":"upgrade","from":\#(from),"save":"{\"data\":{\"warning_time\":\#(time),\"lerp_time\":12345L}}","to":\#(to),"type":"SAVED_DATA_WORLD_BORDER"}"#
    }

    private static func data(_ time: Int, movement: Int = 12_345) -> String {
        #"{"data":{"warning_time":\#(time),"lerp_time":\#(movement)}}"#
    }

    /// Made-up replies in place of the game's. The numbers aren't the game's either.
    private static let replies: Replies = [
        setting("centerX"): "0.0", setting("centerZ"): "0.0", setting("size"): "700.0", setting("lerpTime"): "0",
        setting("damagePerBlock"): "0.3", setting("safeZone"): "6.0", setting("warningBlocks"): "4", setting("warningTime"): "90",
        #"{"ask":"steps"}"#: steps(),
        bare: fromBare(), sized: fromSized(),
        upgrade(1, 109, 110): data(30), upgrade(7, 109, 110): data(210), upgrade(7, 110, 120): data(7),
        question(writeAll): code(writeAll, files([constant("1.0"), constant("4.0"), constant("1.0")])),
        question(writeOne): code(writeOne, [load("ALOAD", 1)] + update("center_x", with: divideX) + update("center_z", with: divideZ)),
        question(divideX): code(divideX, division()), question(divideZ): code(divideZ, division()),
    ]

    private func facts(changing changes: Replies = [:]) throws -> JSON.Object {
        let replies = Self.replies.merging(changes) { $1 }
        return try borderFacts(asking: Minecraft { question in
            let text = JSON.object(question).text()
            guard let reply = replies[text] else {
                Issue.record("No reply for \(text)")
                throw ToolError("No reply")
            }
            return try JSON(parsing: Data(reply.utf8))
        }, currentVersion: 120)
    }

    /// The order is the generated file's.
    @Test func factsComeFromTheReplies() throws {
        let found = try facts()
        #expect(found.names == ["defaultBorderDamage", "defaultBorderSafeZone", "defaultBorderWarningBlocks", "defaultBorderWarningTime",
                                "borderWarningTicksVersion", "borderWarningTicksPerSecond", "sharedBorderNetherDivisor",
                                "sharedBorderMissingTarget"])
        #expect(found.names.compactMap { found[$0] }
            == [.decimal(0.3), .decimal(6), .int(4), .int(90), .int(110), .int(30), .decimal(4), .decimal(2.5)])
    }

    /// Each is one way in which the game could change and the reader would be wrong.
    private static let changedRules: [Replies] = [
        [setting("centerX"): "0.5"], [setting("centerZ"): "0.5"], [setting("lerpTime"): "1"],
        [#"{"ask":"steps"}"#: "[]"], [#"{"ask":"steps"}"#: steps(legacyPart: 2)],
        [bare: fromBare(["lerp_time": "246"])], [sized: fromSized(["lerp_time": "246"])],
        [sized: fromSized(["warning_time": "7.9"])], [sized: fromSized(["warning_blocks": "9.0"])],
        // A missing target that follows the size, and other settings that no longer start at the initial ones.
        [bare: fromBare(["lerp_target": "700.0"]), sized: fromSized(["lerp_target": "2000.0"])], [sized: fromSized(["size": "700.0"])],
        [bare: fromBare(["center_x": "0.5"])], [bare: fromBare(["center_z": "0.5"])], [bare: fromBare(["size": "701.0"])],
        [bare: fromBare(["damage_per_block": "0.2"])], [bare: fromBare(["safe_zone": "5.0"])],
        [bare: fromBare(["warning_blocks": "5"])], [bare: fromBare(["warning_time": "90"])],
        [upgrade(1, 109, 110): data(30, movement: 246)], [upgrade(7, 110, 120): data(7, movement: 246)],
        [upgrade(7, 109, 110): data(211)], [upgrade(1, 109, 110): data(1), upgrade(7, 109, 110): data(7)], [upgrade(7, 110, 120): data(8)],
    ]

    /// In each, the same three numbers are there, but they don't say what the Nether's center is divided by.
    private static let otherUses: [Replies] = {
        let numbers = [constant("1.0"), constant("4.0"), constant("1.0")]
        return [
            // The reply is about another method, or another form of the same one.
            [question(writeAll): code(writeOne, files(numbers))],
            [question(writeAll): code(method(fix, "extractWorldBorderToFiles", "(\(tag))V"), files(numbers))],
            [question(writeAll): code(method("net.minecraft.Other", "extractWorldBorderToFiles", "(\(file)\(file)\(file)\(tag))\(tag)"), files(numbers))],
            // Only the numbers, other files, other numbers, one file less or more.
            [question(writeAll): code(writeAll, numbers)],
            [question(writeAll): code(writeAll, files(numbers, in: [1, 0, 2]))],
            [question(writeAll): code(writeAll, files([constant("4.0"), constant("1.0"), constant("1.0")]))],
            [question(writeAll): code(writeAll, files([constant("1.0"), constant("4.0", "float"), constant("1.0")]))],
            [question(writeAll): code(writeAll, files(Array(numbers.prefix(2))))],
            [question(writeAll): code(writeAll, files(numbers + [constant("1.0")], in: [0, 1, 2, 2]))],
            // The number isn't used for the center, only for one coordinate, or it isn't divided by.
            [question(writeOne): code(writeOne, [load("ALOAD", 1)])],
            [question(writeOne): code(writeOne, update("center_x", with: divideX))],
            [question(writeOne): code(writeOne, update("center_x", with: divideX) + update("center_z", with: divideZ, divisor: 4))],
            [question(writeOne): code(writeOne, update("center_x", with: divideX) + update("size", with: divideZ))],
            [question(divideX): code(divideX, division("DMUL"))], [question(divideZ): code(divideZ, division("DMUL"))],
            [question(divideZ): code(divideZ, Array(division().dropLast(3)))],
        ]
    }()

    @Test(arguments: WorldBorderTests.changedRules + WorldBorderTests.otherUses)
    func aChangeInTheGameStopsTheRun(changes: [String: String]) {
        #expect(throws: ToolError.self) { try facts(changing: changes) }
    }

    @Test func madeUpSavesTheGameCannotReadAreRefused() throws {
        #expect(try (["a \"b\" \\c": .int(-1)] as SavedTag).text == #"{"a \"b\" \\c":-1}"#)
        #expect(throws: ToolError.self) { try SavedTag.compound([("id", .int(1)), ("id", .int(2))]).text }
        #expect(throws: ToolError.self) { try SavedTag.double(.nan).text }
    }
}
