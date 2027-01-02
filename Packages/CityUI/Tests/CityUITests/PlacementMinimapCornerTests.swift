import CoreGraphics
import SwiftUI
import Testing
@testable import CityUI

// Spec: `rendering-2_5d` / Placement HUD: the minimap only takes its corner (#816).

private struct Pad: CustomTestStringConvertible, Sendable {
    let size: CGSize

    var testDescription: String {
        "\(Int(size.width)) x \(Int(size.height))"
    }

    var screen: HUDScreen {
        HUDScreen(
            size: size, insets: EdgeInsets(top: 24, leading: 0, bottom: 20, trailing: 0),
            layout: HUDLayout.make(size: size, idiom: .pad)
        )
    }

    var minimap: CGRect {
        MinimapLayout.frame(in: size, insets: screen.insets, layout: screen.layout)
    }

    func controls(at ghost: CGPoint, minimap: Bool, reason: CGSize? = nil) -> PlacementHUDLayout.Controls {
        let phone = screen.layout.isPhone
        let chrome = PlacementChrome(
            showsArrows: true, showsMinimap: minimap, barHeight: phone ? 80 : 0, controlsHeight: phone ? 0 : 90
        )
        return PlacementHUDLayout.controls(center: ghost, on: screen, chrome: chrome, reasonSize: reason)
    }

    /// Every button's frame: the arrows and, where they hang under them, confirm and cancel.
    func buttons(_ controls: PlacementHUDLayout.Controls) -> [CGRect] {
        let row = screen.layout.isPhone ? [] : [controls.row.cancel, controls.row.confirm]
        let size = PlacementHUDLayout.buttonSize
        return (Array(controls.arrows.values) + row).map {
            CGRect(x: $0.x - size / 2, y: $0.y - size / 2, width: size, height: size)
        }
    }
}

private let pads = [
    CGSize(width: 834, height: 1210), CGSize(width: 1210, height: 834), CGSize(width: 507, height: 1210),
    CGSize(width: 320, height: 1210)
].map(Pad.init)

/// Ghosts under the top bar, away from the minimap: at the left, in the middle of a wide screen and,
/// where the minimap sits in the bottom corner, at the right edge.
private func clearGhosts(on pad: Pad) -> [CGPoint] {
    var ghosts = [CGPoint(x: 90, y: 150)]
    if pad.size.width > 800 {
        ghosts.append(CGPoint(x: pad.size.width / 2 - 100, y: 150))
    }
    if MinimapLayout.corner(for: pad.screen.layout) == .bottomTrailing {
        ghosts.append(CGPoint(x: pad.size.width - 90, y: 150))
    }
    return ghosts
}

/// A 320 pt window has no room for the buttons beside the minimap.
@Test("scenario: the buttons stay with a building beside the minimap", arguments: pads.filter { $0.size.width > 400 })
private func buttonsStayBesideTheMinimap(pad: Pad) {
    for ghost in clearGhosts(on: pad) {
        let shown = pad.controls(at: ghost, minimap: true)
        let hidden = pad.controls(at: ghost, minimap: false)
        #expect(shown.arrows == hidden.arrows, "ghost \(ghost)")
        #expect(shown.row.confirm == hidden.row.confirm, "ghost \(ghost)")
    }
}

@Test("scenario: no button sits on the minimap", arguments: pads)
private func noButtonSitsOnTheMinimap(pad: Pad) {
    let ghost = CGPoint(x: pad.minimap.midX, y: pad.minimap.midY)
    for button in pad.buttons(pad.controls(at: ghost, minimap: true)) {
        #expect(!button.intersects(pad.minimap), "\(button) on \(pad.minimap)")
    }
}

/// The reason is wider than the buttons and may reach the minimap when they don't.
@Test("scenario: the reason keeps off the minimap")
private func theReasonKeepsOffTheMinimap() {
    let pad = pads[0]
    let reason = CGSize(width: 260, height: 40)
    let free = pad.controls(at: CGPoint(x: 90, y: 150), minimap: false, reason: reason)
    let reach = pad.buttons(free).map(\.maxX).max().map { $0 - 90 } ?? 0
    // The buttons end just short of the minimap, and the reason would not.
    let ghost = CGPoint(x: pad.minimap.minX - reach - PlacementHUDLayout.edgeMargin - 1, y: 150)
    let shown = pad.controls(at: ghost, minimap: true, reason: reason)
    #expect(shown.arrows == pad.controls(at: ghost, minimap: false, reason: reason).arrows)
    let frame = CGRect(
        x: shown.row.reason.x - reason.width / 2, y: shown.row.reason.y - reason.height / 2,
        width: reason.width, height: reason.height
    )
    #expect(!frame.intersects(pad.minimap), "\(frame) on \(pad.minimap)")
}
