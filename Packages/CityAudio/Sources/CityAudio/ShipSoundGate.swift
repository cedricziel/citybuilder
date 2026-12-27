import CityCore
import Foundation

/// Keeps a busy harbour calm: how often each ship sound may start, in real time, so game speed
/// does not change it. A sound held back is dropped. Spec: `audio-playback` / A busy harbour
/// stays calm.
struct ShipSoundGate {
    static let gaps: [ShipSound: TimeInterval] = [.bell: 12, .cargo: 8, .sail: 8]
    /// One port's bell.
    static let portGap: TimeInterval = 45
    /// Any two ship one-shots.
    static let anyGap: TimeInterval = 3

    private var last: [ShipSound: TimeInterval] = [:]
    private var lastAtPort: [EntityID: TimeInterval] = [:]
    private var lastOfAny: TimeInterval?

    /// Records a start of `sound` at `now` and returns true, or returns false when it would come too
    /// soon. A sail `followingCargo` of its own ship need not keep its distance from that cargo.
    mutating func admits(_ sound: ShipSound, port: EntityID?, at now: TimeInterval, followingCargo: Bool = false) -> Bool {
        func isSoon(_ then: TimeInterval?, _ gap: TimeInterval) -> Bool {
            then.map { now - $0 < gap } ?? false
        }
        if !followingCargo, isSoon(lastOfAny, Self.anyGap) { return false }
        if isSoon(last[sound], Self.gaps[sound] ?? 0) { return false }
        if sound == .bell, let port {
            if isSoon(lastAtPort[port], Self.portGap) { return false }
            lastAtPort[port] = now
        }
        last[sound] = now
        lastOfAny = now
        return true
    }
}
