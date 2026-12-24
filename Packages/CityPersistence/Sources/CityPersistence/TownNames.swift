import Foundation

/// The invented names of free-play towns, the same in every language. None is
/// an island's name. Spec: `saved-towns` / Towns have names.
enum TownNames {
    /// Changing this list renames towns whose details are lost.
    static let all = [
        "Amberquay", "Amblemere", "Barleymoot", "Bellstaithe", "Berryholm", "Birchmoot", "Bramblequay", "Cairnsedge",
        "Candlemoor", "Chalkgarth", "Cinderhythe", "Cloverstaithe", "Copperquay", "Cranegarth", "Cressgarth", "Dapplecombe",
        "Dovemarket", "Driftholm", "Duskorchard", "Eelgarth", "Fennelby", "Ferrowick", "Flaxmere", "Gorsehythe",
        "Greenhold", "Hazelstaithe", "Heronmoot", "Honeygarth", "Ivybarrow", "Kestrelby", "Lambquay", "Larkmoot",
        "Linseedholm", "Mallowick", "Marlstaithe", "Meadowmoot", "Mistlecombe", "Mossgarth", "Nettlequay", "Orchardsend",
        "Osierholt", "Otterhythe", "Pebblemarket", "Plovergarth", "Quillgarth", "Reedquay", "Rosehythe", "Rushmoot",
        "Ryecombe", "Saltmere", "Sedgeholm", "Shellgarth", "Slatecombe", "Sorrelby", "Tansyholt", "Teaselby",
        "Thistlequay", "Thymecombe", "Tinderholt", "Walnutby", "Wheatholm", "Willowmoot", "Woolstaithe", "Yarrowgate"
    ]

    /// The name an ID points at.
    static func preferred(for gameID: UUID) -> String {
        all[index(for: gameID)]
    }

    /// FNV-1a over the ID's bytes: `hashValue` changes with every launch.
    static func index(for gameID: UUID) -> Int {
        let hash = withUnsafeBytes(of: gameID.uuid) { bytes in
            bytes.reduce(UInt64(0xCBF2_9CE4_8422_2325)) { ($0 ^ UInt64($1)) &* 0x100_0000_01B3 }
        }
        return Int(hash % UInt64(all.count))
    }

    /// Names for `gameIDs` that are neither in `taken` nor shared. A town gets
    /// its preferred name when free, the lowest ID first; the others then take
    /// the next free one, and a number once the list is used up.
    static func assign(to gameIDs: [UUID], avoiding taken: Set<String>) -> [UUID: String] {
        var taken = taken
        var names: [UUID: String] = [:]
        var waiting: [UUID] = []
        for gameID in gameIDs.sorted(by: { $0.uuidString < $1.uuidString }) {
            let name = preferred(for: gameID)
            if taken.insert(name).inserted {
                names[gameID] = name
            } else {
                waiting.append(gameID)
            }
        }
        for gameID in waiting {
            let name = nextFree(from: index(for: gameID), taken: taken)
            taken.insert(name)
            names[gameID] = name
        }
        return names
    }

    private static func nextFree(from start: Int, taken: Set<String>) -> String {
        let ordered = all.indices.lazy.map { all[(start + $0) % all.count] }
        var number = 1
        while true {
            let suffix = number == 1 ? "" : " \(number)"
            if let name = ordered.map({ $0 + suffix }).first(where: { !taken.contains($0) }) { return name }
            number += 1
        }
    }
}
