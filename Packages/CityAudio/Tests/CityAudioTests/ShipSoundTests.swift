import CityCore
import Foundation
import Testing
@testable import CityAudio

// Spec `audio-playback`: ship sounds, their limits, alarms and pause.

/// A rig whose ship has docked and waited `seconds`, long past the bell.
@MainActor
private func docked(for seconds: Double) -> ShipRig {
    let rig = ShipRig()
    rig.see(Harbour.ship(.sailing, x: 19))
    rig.see(Harbour.ship(.docked))
    rig.wait(seconds)
    return rig
}

@MainActor
@Test("scenario: a docking ship rings its bell")
func dockingShipRingsItsBell() {
    let rig = ShipRig()
    rig.see(Harbour.ship(.sailing, x: 19))
    rig.see(Harbour.ship(.docked))
    rig.see(Harbour.ship(.docked))
    #expect(rig.played == ["bell"])
}

@MainActor
@Test("scenario: a quick call rings the bell only")
func quickCallRingsTheBellOnly() {
    let rig = docked(for: 2)
    rig.see(Harbour.ship(.docked, cargo: [.wood: 5]))
    rig.wait(0.5)
    rig.see(Harbour.ship(.sailing, x: 21, waypoint: 1, cargo: [.wood: 5]))
    rig.wait(5)
    #expect(rig.played == ["bell"])
}

@MainActor
@Test("scenario: a call made between two looks still rings")
func callBetweenTwoLooksRings() {
    let rig = ShipRig()
    rig.see(Harbour.ship(.sailing, x: 19))
    rig.see(Harbour.ship(.sailing, x: 21, waypoint: 1))
    #expect(rig.played == ["bell"])
}

@MainActor
@Test("a waypoint that changes away from its port rings nothing")
func editedRouteRingsNothing() {
    let rig = ShipRig()
    rig.see(Harbour.ship(.sailing, x: 28))
    rig.see(Harbour.ship(.sailing, x: 28, waypoint: 1))
    #expect(rig.played.isEmpty)
}

@MainActor
@Test("scenario: a ship coming home rings its bell")
func shipComingHomeRings() {
    let rig = ShipRig()
    rig.see(Harbour.ship(.returning, x: 19))
    rig.see(Harbour.ship(.idle))
    #expect(rig.played == ["bell"])
}

@MainActor
@Test("scenario: a long wait sounds its cargo and its departure")
func longWaitSoundsCargoAndDeparture() {
    let rig = docked(for: 10)
    rig.see(Harbour.ship(.docked, cargo: [.wood: 5]))
    rig.wait(10)
    rig.see(Harbour.ship(.sailing, x: 21, waypoint: 1, cargo: [.wood: 5]))
    #expect(rig.played == ["bell", "cargo", "sail"])
}

@MainActor
@Test("scenario: loading and leaving at once, the sail follows the winch")
func sailFollowsTheWinch() {
    let rig = docked(for: 10)
    rig.see(Harbour.ship(.sailing, x: 21, waypoint: 1, cargo: [.wood: 5]))
    #expect(rig.played == ["bell", "cargo"])
    rig.wait(ShipRig.cargoSeconds - 0.2)
    #expect(rig.played == ["bell", "cargo"])
    rig.wait(0.4)
    #expect(rig.played == ["bell", "cargo", "sail"])
}

@MainActor
@Test("time the app was away is no wait in port")
func timeAwayIsNoWait() {
    let rig = docked(for: 1)
    rig.away(60)
    rig.see(Harbour.ship(.docked, cargo: [.wood: 5]))
    #expect(rig.played == ["bell"])
}

@MainActor
@Test("scenario: a loaded game is quiet")
func loadedGameIsQuiet() {
    let rig = ShipRig()
    rig.see(Harbour.ship(.docked))
    rig.see(Harbour.ship(.docked))
    rig.see(Harbour.ship(.docked), Harbour.ship(.idle, id: 101))
    #expect(rig.played.isEmpty)
}

@MainActor
@Test("scenario: rivals' ships are silent")
func rivalShipsAreSilent() {
    let rig = ShipRig()
    let rival = Owner.rival(1)
    rig.see(Harbour.ship(.sailing, x: 19, owner: rival))
    rig.see(Harbour.ship(.docked, owner: rival))
    rig.wait(1)
    #expect(rig.played.isEmpty)
    #expect(rig.waterGain == nil)
}

@MainActor
@Test("scenario: two ships dock together, one bell rings")
func twoShipsOneBell() {
    let rig = ShipRig()
    let other = Harbour.ship(.sailing, id: 101, x: 19)
    rig.see(Harbour.ship(.sailing, x: 19), other)
    rig.see(Harbour.ship(.docked), other)
    rig.wait(1)
    rig.see(Harbour.ship(.docked), Harbour.ship(.docked, id: 101))
    #expect(rig.played == ["bell"])
}

@MainActor
@Test("one port rings at most every 45 seconds, any port every 12")
func bellLimits() {
    let rig = ShipRig()
    func call(_ ship: UInt32) {
        rig.see(Harbour.ship(.sailing, id: ship, x: 19))
        rig.see(Harbour.ship(.docked, id: ship))
    }
    call(100)
    rig.wait(20)
    call(101)
    #expect(rig.played.count == 1)
    rig.wait(26)
    call(102)
    #expect(rig.played.count == 2)
}

@Test("cargo and sail each wait 8 seconds, and any two ship sounds 3")
func gateLimits() {
    var gate = ShipSoundGate()
    func admits(_ sound: ShipSound, at time: TimeInterval) -> Bool {
        gate.admits(sound, port: Harbour.here, at: time)
    }
    let starts: [(ShipSound, TimeInterval)] = [
        (.cargo, 0), (.sail, 2.9), (.sail, 3), (.cargo, 7.9), (.cargo, 8), (.sail, 10.9), (.sail, 11)
    ]
    let admitted = starts.map(admits)
    #expect(admitted == [true, false, true, false, true, false, true])
}

@MainActor
@Test("scenario: a far ship does not use up the limit")
func farShipDoesNotUseUpTheLimit() {
    let rig = ShipRig(tilesAway: 30)
    rig.see(Harbour.ship(.sailing, x: 19))
    rig.see(Harbour.ship(.docked))
    #expect(rig.played.isEmpty)
    rig.sounds.setListener(Harbour.mooring)
    rig.wait(1)
    rig.see(Harbour.ship(.docked), Harbour.ship(.sailing, id: 101, x: 19))
    rig.see(Harbour.ship(.docked), Harbour.ship(.docked, id: 101))
    #expect(rig.played == ["bell"])
}

@MainActor
@Test("a ship sound is full within 8 tiles and half as loud at 16", arguments: [(8, Float(0.4)), (16, 0.2)])
func shipSoundsFadeWithDistance(tiles: Int, volume: Float) throws {
    let rig = ShipRig(tilesAway: tiles)
    rig.see(Harbour.ship(.sailing, x: 19))
    rig.see(Harbour.ship(.docked))
    let bell = try #require(rig.voices.first)
    #expect(abs(bell.volume - volume) < 0.001)
}

@MainActor
@Test("scenario: a bell does not land on the fire alarm")
func noBellOnTheFireAlarm() {
    let rig = ShipRig()
    rig.see(Harbour.ship(.sailing, x: 19))
    rig.sounds.alarm(lasting: 2)
    rig.see(Harbour.ship(.docked))
    #expect(rig.played.isEmpty)
}

@MainActor
@Test("an alarm fades a ship sound that plays, and drops the sail to follow")
func alarmFadesAShipSound() {
    let rig = docked(for: 10)
    rig.see(Harbour.ship(.sailing, x: 21, waypoint: 1, cargo: [.wood: 5]))
    rig.sounds.alarm(lasting: 1)
    #expect(rig.voices.last?.isStopped == true)
    rig.wait(3)
    #expect(rig.played == ["bell", "cargo"])
}

@MainActor
@Test("scenario: pausing quiets the fleet")
func pausingQuietsTheFleet() {
    let rig = docked(for: 10)
    let other = Harbour.ship(.sailing, id: 101, x: 22)
    rig.see(Harbour.ship(.sailing, x: 21, waypoint: 1, cargo: [.wood: 5]), other)
    rig.wait(1)
    #expect(rig.waterGain ?? 0 > 0)
    rig.wait(5, still: true)
    #expect(rig.waterGain == nil)
    #expect(rig.played == ["bell", "cargo"])
}

@MainActor
@Test("one water loop plays while a ship sails near the camera")
func oneWaterLoopForTheFleet() {
    let rig = ShipRig()
    rig.see(Harbour.ship(.sailing, x: 22), Harbour.ship(.returning, id: 101, x: 23))
    rig.wait(0.4)
    #expect(abs((rig.waterGain ?? 0) - 0.1) < 0.001)
    rig.wait(3)
    #expect(rig.waterGain == 0.5)
    rig.see(Harbour.ship(.docked), Harbour.ship(.idle, id: 101))
    rig.wait(3)
    #expect(rig.waterGain == nil)
}

@MainActor
@Test("a ship held on a paused route makes no water sound")
func heldShipMakesNoWaterSound() {
    let rig = ShipRig()
    rig.see(Harbour.ship(.sailing, x: 22), routeState: .paused)
    rig.wait(1)
    #expect(rig.waterGain == nil)
}

@MainActor
@Test("leaving the game stops every ship sound and forgets the ships")
func endingTheSessionStopsShipSounds() {
    let rig = ShipRig()
    rig.see(Harbour.ship(.sailing, x: 19), Harbour.ship(.sailing, id: 101, x: 22))
    rig.see(Harbour.ship(.docked), Harbour.ship(.sailing, id: 101, x: 22))
    rig.wait(1)
    rig.sounds.endSession()
    #expect(rig.voices.count { !$0.isStopped } == 0)
    #expect(rig.waterGain == nil)
    rig.sounds.setListener(Harbour.mooring)
    rig.see(Harbour.ship(.docked))
    #expect(rig.played == ["bell"])
}

@Test("the game stands still once snapshots stop, but not for one late firing")
func simulationPulse() {
    var pulse = SimulationPulse()
    #expect(pulse.isStill)
    pulse.beat()
    pulse.pass(2)
    #expect(!pulse.isStill)
    for _ in 0 ..< 3 {
        pulse.pass(0.1)
    }
    #expect(pulse.isStill)
}
