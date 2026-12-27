import CityCore
import Foundation
import Testing
@testable import CityAudio

// Spec `audio-playback`: ship sounds as the app's stack wires them, with the shipped bindings and files.

private let audioDir = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("Resources/Audio")

@MainActor
private func dockedStack(with events: [WorldEvent]) throws -> AudioStack {
    let bundle = try #require(Bundle(url: audioDir))
    let defaults = try #require(UserDefaults(suiteName: "ships-\(UUID().uuidString)"))
    let stack = AudioStack(bundle: bundle, userDefaults: defaults)
    stack.setListenerPosition(Harbour.mooring)
    stack.consumeSnapshot(Harbour.snapshot([Harbour.ship(.sailing, x: 19)]))
    stack.consume(events: [])
    stack.consumeSnapshot(Harbour.snapshot([Harbour.ship(.docked)]))
    stack.consume(events: events)
    return stack
}

@MainActor
@Test("scenario: a docking ship rings the shipped bell")
func stackRingsTheShippedBell() throws {
    let stack = try dockedStack(with: [])
    #expect(stack.ships.sounding == ["sfx/ship-bell.caf"])
    stack.endSession()
}

@MainActor
@Test("scenario: a fire that breaks out as a ship docks silences its bell")
func stackHoldsTheBellForTheFireAlarm() throws {
    let stack = try dockedStack(with: [.buildingCaughtFire(building: EntityID(raw: 5), kind: .house)])
    #expect(stack.ships.sounding.isEmpty)
    stack.endSession()
}

@Test("each ship sound is bound, and the water loops on the ambient bus")
func shipSoundsAreBound() throws {
    let manifest = try Manifest.load(from: Data(contentsOf: audioDir.appendingPathComponent("manifest.json")))
    let bindings = try Bindings.load(from: Data(contentsOf: audioDir.appendingPathComponent("bindings.json")), manifest: manifest)
    for sound in ShipSound.allCases {
        #expect(bindings.bindings[sound.key]?.first != nil, "\(sound.key) is not bound")
    }
    let water = try #require(bindings.bindings[ShipSound.water.key]?.first)
    #expect(water.loop == true)
    #expect(water.bus == .ambient)
}
