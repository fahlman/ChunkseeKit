import Foundation

/// A new folder that keeps everything one attempt used and produced, whether or not it worked.
package struct Evidence {
    package let folder: URL

    /// Fails if the folder is already there, so no attempt can replace another's.
    package init(_ folder: URL) throws {
        let files = FileManager.default
        try files.createDirectory(at: folder.deletingLastPathComponent(), withIntermediateDirectories: true)
        try files.createDirectory(at: folder, withIntermediateDirectories: false)
        self.folder = folder
    }

    package func file(_ name: String) -> URL {
        folder.appending(path: name)
    }

    package func path(_ name: String) -> String {
        file(name).path(percentEncoded: false)
    }

    package func write(_ text: String, to name: String) throws {
        try Data(text.utf8).write(to: file(name))
    }

    /// Records the commands, then runs them in order. Each one's output goes to a numbered log.
    package func run(_ commands: [[String]]) throws {
        let list = JSON.array(commands.map { .array($0.map(JSON.string)) })
        try write(list.text(indented: true) + "\n", to: "commands.json")
        for (index, command) in commands.enumerated() {
            try write("", to: "\(index).log")
            try run(command, log: file("\(index).log"))
        }
    }

    private func run(_ command: [String], log: URL) throws {
        let output = try FileHandle(forWritingTo: log)
        defer { try? output.close() }
        let process = Process()
        process.executableURL = URL(filePath: command[0])
        process.arguments = Array(command.dropFirst())
        process.currentDirectoryURL = folder
        process.standardOutput = output
        process.standardError = output
        let ended = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in ended.signal() }
        try process.run()
        // The slowest step takes about ten seconds. Much longer means Java is stuck.
        if ended.wait(timeout: .now() + 180) == .timedOut {
            // 0 and -1 would signal this whole group, or everything this user runs.
            if process.processIdentifier > 1 { kill(process.processIdentifier, SIGKILL) }
            ended.wait()
            throw ToolError("Stopped after three minutes; see \(log.path(percentEncoded: false))")
        }
        guard process.terminationReason == .exit, process.terminationStatus == 0 else {
            throw ToolError("A step failed; see \(log.path(percentEncoded: false))")
        }
    }
}
