#if canImport(AppKit)
import AppKit
import Synchronization
import Testing

/// Closes the windows a test got from `testWindow` when the test ends, also when it throws.
/// A window left open goes on working on the main thread and slows every test after it.
struct ClosesWindows: TestTrait, SuiteTrait, TestScoping {
    @TaskLocal static var opened: OpenedWindows?

    var isRecursive: Bool {
        true
    }

    func provideScope(
        for _: Test, testCase _: Test.Case?, performing function: @concurrent @Sendable () async throws -> Void
    ) async throws {
        let windows = OpenedWindows()
        do {
            try await Self.$opened.withValue(windows) { try await function() }
        } catch {
            await close(windows)
            throw error
        }
        await close(windows)
    }

    /// In a parallel run the main thread takes every waiting test before this hop, so the next
    /// `testWindow` call closes the windows first.
    private func close(_ windows: OpenedWindows) async {
        ended.withLock { $0.append(windows) }
        await closeEndedWindows()
    }
}

/// The windows of tests that have ended and are still to be closed.
private let ended = Mutex<[OpenedWindows]>([])

@MainActor
private func closeEndedWindows() {
    let all = ended.withLock { waiting in
        defer { waiting = [] }
        return waiting
    }
    for windows in all {
        windows.closeAll()
    }
}

extension Trait where Self == ClosesWindows {
    static var closesWindows: Self {
        Self()
    }
}

@MainActor
final class OpenedWindows {
    private var windows: [NSWindow] = []

    nonisolated init() {}

    func add(_ window: NSWindow) {
        windows.append(window)
    }

    func closeAll() {
        for window in windows {
            window.contentView = nil
            window.close()
        }
        windows = []
    }
}

/// A window to host a view in. The test or its suite needs `.closesWindows`.
@MainActor
func testWindow(
    contentRect: CGRect, styleMask: NSWindow.StyleMask = .borderless, sourceLocation: SourceLocation = #_sourceLocation
) -> NSWindow {
    closeEndedWindows()
    let window = NSWindow(contentRect: contentRect, styleMask: styleMask, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    if let opened = ClosesWindows.opened {
        opened.add(window)
    } else {
        Issue.record("add .closesWindows to this test or its suite", sourceLocation: sourceLocation)
    }
    return window
}

@MainActor
@Test("a test's windows are closed though the test throws", .closesWindows)
func windowsCloseWhenATestThrows() async throws {
    let test = try #require(Test.current)
    var window: NSWindow?
    await #expect(throws: CancellationError.self) {
        try await ClosesWindows().provideScope(for: test, testCase: nil) {
            await MainActor.run {
                window = testWindow(contentRect: .zero)
                window?.contentView = NSView()
            }
            throw CancellationError()
        }
    }
    #expect(try #require(window).contentView == nil)
}

/// A window made directly stays open after its test.
@Test func windowsComeFromTheHelper() throws {
    let tests = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    let names = try FileManager.default.contentsOfDirectory(atPath: tests.path).filter { $0.hasSuffix(".swift") }
    // A wrong path would find nothing and pass.
    try #require(names.count > 1)
    let makers = try names.filter { name in
        let source = try String(contentsOf: tests.appendingPathComponent(name), encoding: .utf8)
        return source.contains("NSWindow(") || source.contains("NSPanel(")
    }
    #expect(makers == ["TestWindow.swift"], "use testWindow")
}
#endif
