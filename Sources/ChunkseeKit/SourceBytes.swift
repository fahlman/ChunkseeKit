import Darwin
import Foundation

/// One byte source for archives and region files. A file stays on its opened inode; pread never
/// shares a seek position, and every read owns its buffer. No file bytes are memory-mapped.
struct SourceBytes: Sendable {
    private enum Storage: Sendable { case data(Data), file(File) }
    private let storage: Storage
    let count: Int

    init(data: Data) {
        storage = .data(data)
        count = data.count
    }

    init(contentsOf url: URL) throws {
        let file = try File(url)
        storage = .file(file)
        count = file.identity.byteCount
    }

    var sourceIdentity: GameAssets.SourceIdentity? {
        switch storage {
        case .data: nil
        case .file(let file): file.identity
        }
    }

    var isUnchanged: Bool {
        switch storage {
        case .data: true
        case .file(let file): file.isUnchanged
        }
    }

    func read(_ range: Range<Int>) throws -> Data {
        guard range.lowerBound >= 0, range.upperBound <= count else { throw POSIXError(.EIO) }
        switch storage {
        case .data(let data):
            return data.withUnsafeBytes { Data(UnsafeRawBufferPointer(rebasing: $0[range])) }
        case .file(let file):
            return try file.read(range)
        }
    }

    /// Immutable Swift state owns the descriptor until the last SourceBytes copy is released.
    /// External writes are detected through size and nanosecond modification/change times;
    /// an archive's payload CRCs independently verify its bytes against the validated directory.
    private final class File: Sendable {
        let descriptor: Int32
        let identity: GameAssets.SourceIdentity

        init(_ url: URL) throws {
            guard url.isFileURL else { throw URLError(.unsupportedURL) }
            guard !url.path.contains("\0") else { throw URLError(.badURL) }
            let descriptor = url.withUnsafeFileSystemRepresentation { path in
                path.map { Darwin.open($0, O_RDONLY | O_CLOEXEC | O_NONBLOCK) } ?? -1
            }
            guard descriptor >= 0 else { throw Self.error() }
            do {
                identity = try GameAssets.SourceIdentity(descriptor: descriptor)
                self.descriptor = descriptor
            } catch {
                Darwin.close(descriptor)
                throw error
            }
        }

        deinit { Darwin.close(descriptor) }

        var isUnchanged: Bool {
            withExtendedLifetime(self) { (try? GameAssets.SourceIdentity(descriptor: descriptor)) == identity }
        }

        func read(_ range: Range<Int>) throws -> Data {
            defer { withExtendedLifetime(self) {} }
            var result = Data(count: range.count)
            try result.withUnsafeMutableBytes { bytes in
                var completed = 0
                while completed < bytes.count {
                    let amount = pread(descriptor, bytes.baseAddress!.advanced(by: completed),
                                       bytes.count - completed, off_t(range.lowerBound + completed))
                    if amount < 0, errno == EINTR { continue }
                    guard amount > 0 else { throw amount == 0 ? POSIXError(.EIO) : Self.error() }
                    completed += amount
                }
            }
            return result
        }

        private static func error() -> POSIXError { POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
    }
}
