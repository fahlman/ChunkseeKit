import Foundation

/// A program that gives one line of JSON for each one it gets, as the program that asks Minecraft does. Its standard output
/// holds replies only. The evidence folder keeps every question, every complete reply that was taken in, and what it logs.
///
/// A question goes out with a number. Its reply has that number and either an `answer` or a `problem`, and nothing else.
/// Everything happens on the caller's thread, and no wait is without an end.
package final class Conversation {
    /// How long the program may take before it counts as stuck, and how it's then stopped.
    package struct Limits {
        /// From the first byte of a question to the last of its reply.
        package var toAnswer = Duration.seconds(180)
        /// How many bytes of a reply are taken in before it counts as one that never ends.
        package var ofReply = 1 << 26
        /// To exit after its input ends, and again after it's stopped.
        package var toEnd = Duration.seconds(10)
        /// Tests can make this fail.
        package var stop: (Process) -> Void = { program in
            // 0 and -1 would signal this whole group, or everything this user runs.
            if program.isRunning, program.processIdentifier > 1 { kill(program.processIdentifier, SIGKILL) }
        }

        package init() {}
    }

    /// The program is still there after all. `cause` is what went wrong before that, if anything did.
    package struct StillRunning: Error, CustomStringConvertible {
        package let cause: (any Error)?
        let program: Int32

        package var description: String {
            (cause.map { "\($0)\n" } ?? "") + "The program that asks Minecraft can't be stopped. It is process \(program)."
        }
    }

    private let process = Process(), ended = DispatchSemaphore(value: 0)
    private let questions = Pipe(), replies = Pipe()
    private let questionRecord: FileHandle, replyRecord: FileHandle, log: FileHandle
    private let evidence: Evidence, limits: Limits
    private var received = Data(), number = 0

    /// Starts the program, lets `work` ask, and ends the program again, whatever happens. Fails too when the program doesn't end
    /// well, or said something that nobody asked for.
    package static func hold<Result>(with command: [String], in evidence: Evidence, limits: Limits = Limits(),
                                     _ work: (Minecraft) throws -> Result) throws -> Result {
        let conversation = try Conversation(command, evidence, limits)
        let result: Result
        do {
            result = try work(Minecraft(answer: conversation.ask))
        } catch {
            guard conversation.end() != .stillRunning else { throw StillRunning(cause: error, program: conversation.process.processIdentifier) }
            throw error
        }
        switch conversation.end() {
        case .inTime: try conversation.checkEnd()
        // However well it ended after that.
        case .late: throw conversation.problem("didn't end in time")
        case .stillRunning: throw StillRunning(cause: nil, program: conversation.process.processIdentifier)
        }
        return result
    }

    private init(_ command: [String], _ evidence: Evidence, _ limits: Limits) throws {
        func newFile(_ name: String) throws -> FileHandle {
            try evidence.write("", to: name)
            return try FileHandle(forWritingTo: evidence.file(name))
        }
        self.evidence = evidence
        self.limits = limits
        questionRecord = try newFile("questions.jsonl")
        replyRecord = try newFile("replies.jsonl")
        log = try newFile("minecraft.log")
        // Before it starts, so that a run that fails has it too.
        try evidence.write(JSON.array(command.map(JSON.string)).text(indented: true) + "\n", to: "minecraft-command.json")
        process.executableURL = URL(filePath: command[0])
        process.arguments = Array(command.dropFirst())
        process.currentDirectoryURL = evidence.folder
        process.standardInput = questions
        process.standardOutput = replies
        process.standardError = log
        let ended = self.ended
        process.terminationHandler = { _ in ended.signal() }
        // Writing to a program that has ended is then an error here, and doesn't end this tool too. And neither side of the
        // conversation can hold this one up: `wait` does that, with an end.
        let input = questions.fileHandleForWriting.fileDescriptor, output = replies.fileHandleForReading.fileDescriptor
        guard fcntl(input, F_SETNOSIGPIPE, 1) == 0, fcntl(input, F_SETFL, O_NONBLOCK) == 0, fcntl(output, F_SETFL, O_NONBLOCK) == 0 else {
            throw ToolError("Can't set up the pipes to the program that asks Minecraft")
        }
        try process.run()
    }

    private func ask(_ question: JSON.Object) throws -> JSON {
        number += 1
        var numbered = question
        guard numbered.append("number", .int(number)) else { throw ToolError("A question can't have a number of its own") }
        let line = Data((JSON.object(numbered).text() + "\n").utf8), deadline = ContinuousClock.now + limits.toAnswer
        try questionRecord.write(contentsOf: line)
        try send(line, by: deadline)
        while !received.contains(UInt8(ascii: "\n")) {
            guard received.count <= limits.ofReply else { throw problem("gave a reply that's too long to question \(number)") }
            // A last line without an end isn't a reply.
            guard try receive(by: deadline) else { throw problem("ended without a reply to question \(number)") }
        }
        let end = received.firstIndex(of: UInt8(ascii: "\n"))!, reply = Data(received[..<end])
        received = Data(received[received.index(after: end)...])
        try replyRecord.write(contentsOf: reply + Data("\n".utf8))

        guard let members = try? JSON(parsing: reply).object, members.names.count == 2, members["number"] == .int(number) else {
            throw problem("gave something else than the reply to question \(number)")
        }
        if let answer = members["answer"] { return answer }
        guard case .string(let reason)? = members["problem"] else {
            throw problem("gave neither an answer nor a problem for question \(number)")
        }
        throw ToolError("Minecraft can't answer question \(number), \(JSON.object(question).text().prefix(300)): \(reason)")
    }

    private func send(_ line: Data, by deadline: ContinuousClock.Instant) throws {
        let input = questions.fileHandleForWriting.fileDescriptor
        var rest = [UInt8](line)[...]
        while !rest.isEmpty {
            try wait(for: input, POLLOUT, by: deadline)
            let count = rest.withUnsafeBytes { write(input, $0.baseAddress, $0.count) }
            if count > 0 { rest = rest.dropFirst(count) } else if errno != EAGAIN, errno != EINTR { throw problem("ended before question \(number)") }
        }
    }

    /// Adds what the program has said since. False once it has closed its output.
    private func receive(by deadline: ContinuousClock.Instant) throws -> Bool {
        let output = replies.fileHandleForReading.fileDescriptor
        var buffer = [UInt8](repeating: 0, count: 1 << 16)
        while true {
            try wait(for: output, POLLIN, by: deadline)
            let count = buffer.withUnsafeMutableBytes { read(output, $0.baseAddress, $0.count) }
            // What comes after the deadline is late, however little.
            guard ContinuousClock.now < deadline else { throw problem("took too long") }
            if count > 0 { received += buffer[..<count] }
            if count >= 0 { return count > 0 }
            guard errno == EAGAIN || errno == EINTR else { throw problem("can't be read from any more") }
        }
    }

    private func wait(for file: Int32, _ event: Int32, by deadline: ContinuousClock.Instant) throws {
        while true {
            let left = ContinuousClock.now.duration(to: deadline)
            guard left > .zero else { throw problem("took too long") }
            var state = pollfd(fd: file, events: Int16(event), revents: 0)
            if poll(&state, 1, Int32(min(left / .milliseconds(1), 60_000)) + 1) > 0 { return }
        }
    }

    private enum End { case inTime, late, stillRunning }

    /// Ending its input ends the program. One that stays is stopped. The second wait only shows whether it's gone.
    private func end() -> End {
        try? questions.fileHandleForWriting.close()
        if hasEnded() { return .inTime }
        limits.stop(process)
        return hasEnded() ? .late : .stillRunning
    }

    private func hasEnded() -> Bool {
        let time = limits.toEnd.components
        return ended.wait(timeout: .now() + Double(time.seconds) + Double(time.attoseconds) / 1e18) == .success
    }

    private func checkEnd() throws {
        guard process.terminationReason == .exit, process.terminationStatus == 0 else { throw problem("didn't end well") }
        let deadline = ContinuousClock.now + limits.toEnd
        // The first byte is one too many. What comes after it isn't waited for.
        guard try received.isEmpty && !receive(by: deadline) else {
            throw problem("said more than it was asked: \(String(decoding: received.prefix(80), as: UTF8.self))")
        }
    }

    private func problem(_ what: String) -> ToolError {
        ToolError("The program that asks Minecraft \(what); see \(evidence.path("minecraft.log"))")
    }
}
