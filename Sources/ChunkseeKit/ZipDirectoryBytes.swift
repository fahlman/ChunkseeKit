import Foundation

/// Parsing alternates between the central directory and local headers. Two small windows
/// avoid a system call per integer without retaining the archive or a second parsed directory.
/// This mutable cache is confined to synchronous initialization and never enters ZipResources.
final class ZipDirectoryBytes {
    private struct Window {
        let start: Int
        let data: Data
        func contains(_ range: Range<Int>) -> Bool {
            start <= range.lowerBound && range.upperBound - start <= data.count
        }
    }
    private let source: SourceBytes
    private var windows: [Window] = []
    var count: Int { source.count }

    init(_ source: SourceBytes) { self.source = source }

    func data(in range: Range<Int>) throws -> Data {
        let window = try window(for: range)
        let local = range.lowerBound - window.start..<range.upperBound - window.start
        // Copy names rather than retaining their entire directory window in each entry.
        return window.data.withUnsafeBytes { Data(UnsafeRawBufferPointer(rebasing: $0[local])) }
    }

    func integer<T: FixedWidthInteger>(at offset: Int, as type: T.Type) throws -> T {
        let window = try window(for: offset..<offset + MemoryLayout<T>.size)
        return window.data.withUnsafeBytes {
            T(littleEndian: $0.loadUnaligned(fromByteOffset: offset - window.start, as: type))
        }
    }

    private func window(for range: Range<Int>) throws -> Window {
        guard range.lowerBound >= 0, range.upperBound <= count else { throw POSIXError(.EIO) }
        if let index = windows.firstIndex(where: { $0.contains(range) }) {
            // Keep the repeatedly visited central directory while local headers advance.
            let newest = windows.count - 1
            if index != newest { windows.swapAt(index, newest) }
            return windows[newest]
        }
        let pageSize = 64 * 1024
        let start = range.lowerBound / pageSize * pageSize
        let length = min(count - start, max(pageSize, range.upperBound - start))
        let window = Window(start: start, data: try source.read(start..<start + length))
        if windows.count == 2 { windows.removeFirst() }
        windows.append(window)
        return window
    }
}
