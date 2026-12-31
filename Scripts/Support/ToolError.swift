import Foundation

/// A problem that stops a release tool, in words for the person running it.
package struct ToolError: Error, CustomStringConvertible {
    package let description: String

    package init(_ description: String) {
        self.description = description
    }
}

/// Runs a tool's work. A failure is printed and becomes the exit status, not a crash report.
package func runTool(_ work: () throws -> Void) {
    do {
        try work()
    } catch {
        FileHandle.standardError.write(Data("error: \(error)\n".utf8))
        exit(1)
    }
}
