import AVFoundation
import Foundation
@testable import CityAudio

/// A bundle holding `file`, `seconds` of 44.1 kHz mono silence, in a temporary folder named
/// `folder`, laid out as the cue player looks files up.
func silentBundle(folder: String, file: String, seconds: Double) -> Bundle? {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(folder)
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    let frames = AVAudioFrameCount(44100 * seconds)
    guard let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1),
          let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
          let audio = try? AVAudioFile(forWriting: url.appendingPathComponent(file), settings: format.settings)
    else { return nil }
    buffer.frameLength = frames
    try? audio.write(from: buffer)
    return Bundle(url: url)
}

/// Stops the engine behind `engine`'s back and posts the change, as the system does when the output
/// hardware changes, then lets the main actor handle it.
@MainActor
func changeConfiguration(of engine: AudioEngine) async {
    engine.underlyingEngine.stop()
    NotificationCenter.default.post(name: .AVAudioEngineConfigurationChange, object: engine.underlyingEngine)
    await mainActorTurn()
}

/// Waits for what was queued on the main actor before this call.
@MainActor
func mainActorTurn() async {
    await Task { @MainActor in }.value
}

/// Posts the change from a background queue, as the engine does, while the main thread is held, as it
/// is inside an engine call. False when the post still waits for the main thread after two seconds.
@MainActor
func postChangeWhileMainIsBusy(_ engine: AudioEngine) -> Bool {
    let underlying = AudioNodeQueue.Box(engine.underlyingEngine)
    let returned = DispatchSemaphore(value: 0)
    DispatchQueue.global().async {
        NotificationCenter.default.post(name: .AVAudioEngineConfigurationChange, object: underlying.value)
        returned.signal()
    }
    return returned.wait(timeout: .now() + 2) == .success
}

/// The steps taken on player nodes, with the node and the thread each ran on.
final class NodeTrace: @unchecked Sendable {
    private let lock = NSLock()
    private struct Entry {
        let node: ObjectIdentifier
        let step: AudioNodeQueue.Step
        let onMain: Bool
    }

    private var entries: [Entry] = []

    func record(_ node: ObjectIdentifier, _ step: AudioNodeQueue.Step) {
        lock.withLock { entries.append(Entry(node: node, step: step, onMain: Thread.isMainThread)) }
    }

    var steps: [AudioNodeQueue.Step] {
        lock.withLock { entries.map(\.step) }
    }

    var nodes: [ObjectIdentifier] {
        lock.withLock { entries.map(\.node) }
    }

    var anyOnMain: Bool {
        lock.withLock { entries.contains(where: \.onMain) }
    }
}

extension AudioNodeQueue {
    /// Holds the queue until the returned gate is signalled.
    func hold() -> DispatchSemaphore {
        let gate = DispatchSemaphore(value: 0)
        queue.async { gate.wait() }
        return gate
    }

    /// Waits until the queue has handled every call so far.
    func settle() {
        queue.sync {}
    }
}
