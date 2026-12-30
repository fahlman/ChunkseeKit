import CryptoKit
import Foundation

/// An installed client, checked against the launcher's record of its download before anything is
/// read from it. The game's files are only ever read.
package struct InstalledRelease {
    package let clientSHA1: String
    /// The jar's own `version.json`.
    package let version: JSON
    /// The libraries this client lists that are on disk.
    package let libraries: [URL]
    /// The jar and its libraries, as Java's tools take them.
    package let classpath: String

    package init(_ id: String, in minecraft: URL) throws {
        let folder = minecraft.appending(path: "versions").appending(path: id)
        let metadata = try JSON(contentsOf: folder.appending(path: id + ".json"))
        let jar = folder.appending(path: id + ".jar").resolvingSymlinksInPath()
        let sha1 = try hexadecimal(Insecure.SHA1.hash(data: Data(contentsOf: jar)))
        guard try sha1 == metadata["downloads"]["client"]["sha1"].string else {
            throw ToolError("\(id): the client jar isn't the one the launcher downloaded.")
        }
        let paths = try metadata["libraries"].array.compactMap {
            try $0.optional("downloads")?.optional("artifact")?["path"].string
        }
        let installed = paths.map { minecraft.appending(path: "libraries").appending(path: $0).resolvingSymlinksInPath() }
            .filter { FileManager.default.fileExists(atPath: $0.path(percentEncoded: false)) }
        clientSHA1 = sha1
        version = try Self.version(in: jar)
        libraries = installed
        classpath = ([jar] + installed).map { $0.path(percentEncoded: false) }.joined(separator: ":")
    }

    /// Foundation can't read a zip file, and these tools don't use the library whose source they write.
    private static func version(in jar: URL) throws -> JSON {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(filePath: "/usr/bin/unzip")
        process.arguments = ["-p", jar.path(percentEncoded: false), "version.json"]
        process.standardOutput = output
        try process.run()
        let data = try output.fileHandleForReading.readToEnd() ?? Data()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw ToolError("Couldn't read version.json in \(jar.lastPathComponent).") }
        return try JSON(parsing: data)
    }
}

package func sha256(_ data: Data) -> String {
    hexadecimal(SHA256.hash(data: data))
}

private func hexadecimal(_ digest: some Digest) -> String {
    digest.map { String(format: "%02x", $0) }.joined()
}
