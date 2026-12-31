import Foundation
import Testing
import ToolSupport

@Suite struct ConversationTests {
    private func hold<Result>(_ behavior: String? = nil, limits: Conversation.Limits = Conversation.Limits(),
                              _ work: (Minecraft, Evidence) throws -> Result) throws -> Result {
        // SwiftPM puts the stand-in beside this test bundle.
        let program = Bundle(for: ConversationTestBundle.self).bundleURL.deletingLastPathComponent().appending(path: "conversation-stand-in")
        let evidence = try Evidence(FileManager.default.temporaryDirectory.appending(path: "conversation-\(UUID())"))
        defer { try? FileManager.default.removeItem(at: evidence.folder) }
        return try Conversation.hold(with: [program.path(percentEncoded: false)] + (behavior.map { [$0] } ?? []), in: evidence, limits: limits) {
            try work($0, evidence)
        }
    }

    /// One `#expect(throws:)` can't stand inside another.
    private func expectRefusal<Answer>(of question: () throws -> Answer) {
        #expect(throws: ToolError.self) { try question() }
    }

    /// Short enough for the stand-in's slow behaviors.
    private var short: Conversation.Limits {
        var limits = Conversation.Limits()
        limits.toAnswer = .milliseconds(200)
        limits.toEnd = .milliseconds(200)
        return limits
    }

    @Test func bothSidesAreKept() throws {
        // Longer than a pipe holds at once.
        let long = String(repeating: "x", count: 300_000)
        try hold { game, evidence in
            #expect(try game.value("a.B", "C", "d")["fields"] == .array([.string("C"), .string("d")]))
            #expect(try game.value(long)["class"] == .string(long))
            let questions = try String(contentsOf: evidence.file("questions.jsonl"), encoding: .utf8)
            #expect(questions == #"{"ask":"value","class":"a.B","fields":["C","d"],"number":1}"# + "\n"
                + #"{"ask":"value","class":"\#(long)","fields":[],"number":2}"# + "\n")
            let replies = try String(contentsOf: evidence.file("replies.jsonl"), encoding: .utf8).split(separator: "\n")
            #expect(replies.count == 2 && replies[0].hasPrefix(#"{"number":1,"#) && replies[1].contains(long))
            #expect(try String(contentsOf: evidence.file("minecraft.log"), encoding: .utf8) == "started\n")
        }
    }

    /// Whoever looks into a failed run needs the command too, also one that couldn't start.
    @Test func theCommandIsKept() throws {
        let evidence = try Evidence(FileManager.default.temporaryDirectory.appending(path: "conversation-\(UUID())"))
        defer { try? FileManager.default.removeItem(at: evidence.folder) }
        let command = ["/nowhere/java", "-cp", "a folder:another", "AskMinecraft"]
        #expect(throws: (any Error).self) { try Conversation.hold(with: command, in: evidence) { _ in } }
        #expect(try JSON(contentsOf: evidence.file("minecraft-command.json")) == .array(command.map(JSON.string)))
    }

    /// Each would otherwise pass for an answer, or leave this tool waiting.
    @Test(arguments: ["problem", "ends early", "half a reply", "not JSON", "another number", "number with a zero", "number with a plus",
                      "bad number inside", "too large inside", "both", "neither"])
    func aBadReplyIsRefused(behavior: String) throws {
        #expect(throws: CancellationError.self) {
            try hold(behavior) { game, _ in
                expectRefusal { try game.value("a.B", "C") }
                throw CancellationError()
            }
        }
    }

    /// The work's own problem stays the one that's reported, and nothing goes on for longer than the limits.
    @Test(arguments: ["never answers", "answers late", "never stops talking"])
    func aReplyThatIsNotInTimeIsRefused(behavior: String) throws {
        let time = ContinuousClock().measure {
            #expect(throws: CancellationError.self) {
                try hold(behavior, limits: short) { game, _ in
                    expectRefusal { try game.value("a.B", "C") }
                    throw CancellationError()
                }
            }
        }
        #expect(time < .seconds(2))
    }

    /// However fast it comes, it isn't all kept in memory.
    @Test(arguments: [nil, "never stops talking"] as [String?])
    func aReplyThatIsTooLongIsRefused(behavior: String?) throws {
        var limits = short
        limits.toAnswer = .seconds(10)
        limits.ofReply = 100_000
        let long = String(repeating: "x", count: 300_000)
        let error = #expect(throws: ToolError.self) {
            try hold(behavior, limits: limits) { game, _ in _ = try game.value(long) }
        }
        #expect(error?.description.contains("too long") == true)
    }

    @Test func slowIsFineWithinTheLimits() throws {
        #expect(try hold("answers late") { game, _ in try game.value("a.B")["class"] } == .string("a.B"))
        #expect(try hold("ends late") { game, _ in try game.value("a.B")["class"] } == .string("a.B"))
    }

    @Test(arguments: ["twice", "ends badly", "one more line"])
    func aBadEndIsRefused(behavior: String) throws {
        #expect(throws: ToolError.self) {
            try hold(behavior) { game, _ in
                do { _ = try game.value("a.B", "C") } catch { Issue.record("The first reply was good: \(error)") }
            }
        }
    }

    @Test(arguments: ["ends late", "never ends"])
    func anEndThatIsNotInTimeIsRefused(behavior: String) throws {
        var limits = short
        limits.toAnswer = .seconds(10)
        let time = ContinuousClock().measure {
            #expect(throws: ToolError.self) { try hold(behavior, limits: limits) { game, _ in _ = try game.value("a.B", "C") } }
        }
        #expect(time < .seconds(2))
    }

    /// It can't be stopped, and then ends well by itself after all. It's gone, but that was too late.
    @Test(arguments: [true, false])
    func aGoodEndAfterTheLimitIsStillTooLate(afterAProblem: Bool) throws {
        var limits = Conversation.Limits(), left: Process?
        limits.toEnd = .milliseconds(600)
        limits.stop = { left = $0 }
        let time = ContinuousClock().measure {
            let error = #expect(throws: (any Error).self) {
                try hold("ends late", limits: limits) { game, _ in
                    _ = try game.value("a.B", "C")
                    if afterAProblem { throw CancellationError() }
                }
            }
            if afterAProblem { #expect(error is CancellationError) } else {
                #expect((error as? ToolError)?.description.contains("didn't end in time") == true)
            }
        }
        #expect(time < .seconds(2))
        let program = try #require(left)
        #expect(!program.isRunning && program.terminationReason == .exit && program.terminationStatus == 0)
    }

    @Test func aRepeatedReplyIsNotTheNextAnswer() throws {
        #expect(throws: ToolError.self) {
            try hold("twice") { game, _ in
                _ = try game.value("a.B", "C")
                expectRefusal { try game.value("a.B", "D") }
            }
        }
    }

    /// Whoever runs the tool has to know about a program that's still there, and what went wrong first.
    @Test(arguments: [true, false])
    func aProgramThatCannotBeStoppedIsReported(afterAProblem: Bool) throws {
        var limits = short, left: Process?
        limits.toAnswer = .seconds(10)
        limits.stop = { left = $0 }
        let time = ContinuousClock().measure {
            let error = #expect(throws: Conversation.StillRunning.self) {
                try hold("never ends", limits: limits) { game, _ in
                    _ = try game.value("a.B", "C")
                    if afterAProblem { throw CancellationError() }
                }
            }
            #expect((error?.cause is CancellationError) == afterAProblem)
        }
        #expect(time < .seconds(2))
        // The test leaves nothing behind. The stand-in would end by itself soon.
        let program = try #require(left)
        if program.isRunning, program.processIdentifier > 1 { program.terminate() }
        program.waitUntilExit()
    }
}

private final class ConversationTestBundle: NSObject {}
