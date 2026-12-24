import Foundation

/// Abstracts atomic file writes so tests can inject failures (the
/// "Crash mid-save preserves previous save" scenario uses a faulting
/// writer).
public protocol FileWriter: Sendable {
    func write(_ data: Data, to url: URL) throws
    func read(from url: URL) throws -> Data
    func remove(at url: URL) throws
    func exists(at url: URL) -> Bool
    /// Makes `copy` hold what `url` holds, without reading it into memory
    /// where the file system can do that.
    func copy(_ url: URL, to copy: URL) throws
}

public extension FileWriter {
    func copy(_ url: URL, to copy: URL) throws {
        try write(read(from: url), to: copy)
    }
}

public struct AtomicDiskWriter: FileWriter, Sendable {
    public init() {}

    public func write(_ data: Data, to url: URL) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        // Foundation writes a temporary file of a unique name and renames it
        // over `url`, so a failed or killed write leaves the old file.
        try data.write(to: url, options: [.atomic])
    }

    public func read(from url: URL) throws -> Data {
        try Data(contentsOf: url)
    }

    public func remove(at url: URL) throws {
        try FileManager.default.removeItem(at: url)
    }

    public func exists(at url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path)
    }

    public func copy(_ url: URL, to copy: URL) throws {
        let folder = copy.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // A clone on APFS, so no bytes are written. Renamed into place, so a
        // half-made copy never has the name of a whole one.
        let temporary = folder.appendingPathComponent("\(UUID().uuidString).tmp")
        try FileManager.default.copyItem(at: url, to: temporary)
        guard rename(temporary.path, copy.path) == 0 else {
            let failure = POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
            try? FileManager.default.removeItem(at: temporary)
            throw failure
        }
    }
}
