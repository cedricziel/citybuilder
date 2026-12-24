import Foundation
import Testing

/// Throwaway, to be reverted: hangs the first run of a CI job, so that the
/// freeze path of `swift-test-with-limit.sh` runs once for real (#549).
@MainActor
@Test func deliberateHang() async {
    let directory = ProcessInfo.processInfo.environment["RUNNER_TEMP"] ?? NSTemporaryDirectory()
    let marker = directory + "/citybuilder-deliberate-hang"
    guard !FileManager.default.fileExists(atPath: marker) else { return }
    FileManager.default.createFile(atPath: marker, contents: nil)
    await withUnsafeContinuation { (_: UnsafeContinuation<Void, Never>) in }
}
