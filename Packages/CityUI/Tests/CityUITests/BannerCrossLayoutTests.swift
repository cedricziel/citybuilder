#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// Spec `platform-shells` / The game says why a family moved back down: a cross closes the banner.

private final class Recorder {
    var frames: [BannerPart: CGRect] = [:]
}

/// The notes with a cross: a family that fell back, the idle building with the longest name, and a
/// good run out whose maker can't be built.
@MainActor
private func notes() -> [SailingNote] {
    let longest = BuildingKind.allCases
        .map { BuildTool.place($0).displayName }
        .max { $0.count < $1.count } ?? ""
    return [
        SailingNote(
            kind: .lostLuxury(.show(1, name: "Aschenhafen")),
            title: GameText.string("lostLuxury.title"),
            text: GameText.string("lostLuxury.ship.hop-garden", "Aschenhafen")
        ),
        SailingNote(
            kind: .idleBuilding(EntityID(raw: 1), .farm),
            title: GameText.string("note.idle.title", longest),
            text: GameText.string("note.idle.cutOff")
        ),
        // A building not yet open: the cross is all it has.
        SailingNote(
            kind: .lostGood(house: EntityID(raw: 1), build: nil),
            title: GameText.string("lostLuxury.title"),
            text: GameText.string("lostGood.text.coffee")
        )
    ]
}

@MainActor
private func parts(of note: SailingNote, width: CGFloat, typeSize: DynamicTypeSize) -> [BannerPart: CGRect] {
    let record = Recorder()
    let view = SailingNoteView(note: note, onAccept: {}, onDismiss: {})
        .dynamicTypeSize(typeSize)
        .overlayPreferenceValue(BannerParts.self) { anchors in
            GeometryReader { proxy in
                let frames = anchors.mapValues { proxy[$0] }
                Color.clear.onChange(of: frames, initial: true) { record.frames = frames }
            }
        }
    let host = NSHostingView(rootView: view.frame(width: width, height: 600))
    host.frame = CGRect(x: 0, y: 0, width: width, height: 600)
    host.layoutSubtreeIfNeeded()
    return record.frames
}

@MainActor
@Suite("The banner's cross")
struct BannerCrossLayoutTests {
    @Test(
        "the cross stands in the top right corner, clear of the words",
        arguments: Language.shipped, [DynamicTypeSize.large, .accessibility5]
    )
    func corner(language: Language, typeSize: DynamicTypeSize) throws {
        try Language.$scoped.withValue(language) {
            for note in notes() {
                for width: CGFloat in [320, 351, 375, 420] {
                    let frames = parts(of: note, width: width, typeSize: typeSize)
                    let card = try #require(frames[.card])
                    let title = try #require(frames[.title])
                    let cross = try #require(frames[.cross])
                    #expect(cross.width >= 44)
                    #expect(cross.height >= 44)
                    #expect(
                        (0 ... 8).contains(card.maxX - cross.maxX),
                        "\(width) pt: the cross is \(card.maxX - cross.maxX) pt from the edge"
                    )
                    #expect((0 ... 8).contains(cross.minY - card.minY))
                    #expect(!cross.intersects(title))
                    let text = try #require(frames[.text])
                    #expect(!cross.intersects(text))
                    #expect(text.maxX > cross.minX, "only the title makes room for the cross")
                    #expect(card.contains(title) && card.contains(text), "\(width) pt: \(note.title) stays on its card")
                }
            }
        }
    }
}
#endif
