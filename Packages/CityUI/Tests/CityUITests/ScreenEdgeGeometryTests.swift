import CityCore
import CoreGraphics
import Foundation
import SwiftUI
import Testing
@testable import CityUI

// Issue #388: the nudge arrows stay inside the safe area, and the inspector
// callout stays clear of the stocks tray and the banners.

private struct Screen: CustomTestStringConvertible {
    let name: String
    let size: CGSize
    let insets: EdgeInsets
    let idiom: HUDIdiom

    var testDescription: String {
        name
    }

    var safeArea: CGRect {
        CGRect(
            x: insets.leading, y: insets.top,
            width: size.width - insets.leading - insets.trailing,
            height: size.height - insets.top - insets.bottom
        )
    }

    var layout: HUDLayout {
        HUDLayout.make(size: size, idiom: idiom)
    }

    init(_ name: String, _ width: CGFloat, _ height: CGFloat, _ idiom: HUDIdiom, top: CGFloat = 0, side: CGFloat = 0, bottom: CGFloat = 0) {
        self.name = name
        size = CGSize(width: width, height: height)
        insets = EdgeInsets(top: top, leading: side, bottom: bottom, trailing: side)
        self.idiom = idiom
    }
}

private let phones = [
    Screen("SE portrait", 375, 667, .phone, top: 20),
    Screen("SE landscape", 667, 375, .phone),
    Screen("iPhone portrait", 402, 874, .phone, top: 62, bottom: 34),
    Screen("iPhone landscape", 874, 402, .phone, side: 62, bottom: 21),
    Screen("Pro Max portrait", 440, 956, .phone, top: 62, bottom: 34),
    Screen("Pro Max landscape", 956, 440, .phone, side: 62, bottom: 21)
]

private let pads = [
    Screen("iPad portrait", 820, 1180, .pad, top: 24, bottom: 20),
    Screen("iPad landscape", 1180, 820, .pad, top: 24, bottom: 20)
]

private let desktopAndTV = [
    Screen("Mac", 1280, 800, .mac),
    Screen("Apple TV", 1920, 1080, .tv, top: 60, side: 80, bottom: 60)
]

private func square(_ center: CGPoint) -> CGRect {
    let side = PlacementHUDLayout.buttonSize
    return CGRect(x: center.x - side / 2, y: center.y - side / 2, width: side, height: side)
}

/// Ghost positions across the screen: every edge and corner, on and just off it.
private func ghosts(on screen: Screen) -> [CGPoint] {
    func along(_ length: CGFloat) -> [CGFloat] {
        [-40, 0, 30, 80, length / 2, length - 80, length - 30, length, length + 40]
    }
    return along(screen.size.width).flatMap { x in along(screen.size.height).map { CGPoint(x: x, y: $0) } }
}

/// The build rail or dock, and the tool strip over it, as the HUD measures
/// them: a phone hides the strip while a placement is pending.
private func controlsHeight(on screen: Screen) -> CGFloat {
    switch screen.layout.placement {
    case .bottomDock: screen.layout.isPhone ? 66 : 126
    case .leftRail: screen.layout.isPhone ? 0 : 52
    }
}

/// The screen between the top bar, the build rail or dock and the minimap.
private func betweenBars(_ screen: Screen, showsMinimap: Bool) -> CGRect {
    let layout = screen.layout
    var area = screen.safeArea
    var top = InspectorCalloutLayout.topBarBottom(topInset: screen.insets.top, layout: layout)
    var right = area.maxX - PlacementHUDLayout.edgeMargin
    if showsMinimap {
        let minimap = MinimapLayout.frame(in: screen.size, insets: screen.insets, layout: layout)
        switch MinimapLayout.corner(for: layout) {
        case .topTrailing: top = minimap.maxY
        case .bottomTrailing: right = minimap.minX
        }
    }
    let left = area.minX + layout.margin + layout.railInset
    let bottom = area.maxY - layout.margin - controlsHeight(on: screen)
    area = CGRect(x: left, y: top, width: right - left, height: bottom - top)
    return area
}

private func controls(
    _ ghost: CGPoint, on screen: Screen, showsMinimap: Bool = false, reason: CGSize? = nil
) -> PlacementHUDLayout.Controls {
    let insets = PlacementHUDLayout.clearInsets(
        size: screen.size, insets: screen.insets, layout: screen.layout, showsMinimap: showsMinimap,
        bottomControlsHeight: controlsHeight(on: screen)
    )
    return PlacementHUDLayout.controls(center: ghost, viewSize: screen.size, insets: insets, reasonSize: reason)
}

@Test(
    "every placement control stays clear of the edges, the build controls and the others, wherever the ghost is",
    arguments: phones + pads, [false, true]
)
private func everyPlacementControlStaysClear(screen: Screen, showsMinimap: Bool) {
    let area = betweenBars(screen, showsMinimap: showsMinimap)
    let reasons: [CGSize?] = [nil, CGSize(width: PlacementHUDLayout.reasonMaxWidth, height: 40)]
    for ghost in ghosts(on: screen) {
        for reason in reasons {
            let controls = controls(ghost, on: screen, showsMinimap: showsMinimap, reason: reason)
            var frames = NudgeDirection.allCases.compactMap { controls.arrows[$0].map(square) }
            #expect(frames.count == 4)
            frames += [square(controls.row.cancel), square(controls.row.confirm)]
            if let reason {
                let center = controls.row.reason
                let origin = CGPoint(x: center.x - reason.width / 2, y: center.y - reason.height / 2)
                frames.append(CGRect(origin: origin, size: reason))
            }
            let outside = frames.filter { !area.contains($0) }
            #expect(outside.isEmpty, "ghost \(ghost): \(outside) leaves \(area)")
            let overlapping = frames.indices.contains { first in
                frames.indices.contains { $0 > first && frames[first].intersects(frames[$0]) }
            }
            #expect(!overlapping, "ghost \(ghost): \(frames)")
        }
    }
}

@Test("a ghost mid-screen keeps the controls where they are today", arguments: phones + pads)
private func aGhostMidScreenKeepsTheControlsAroundIt(screen: Screen) {
    let area = betweenBars(screen, showsMinimap: false)
    let ghost = CGPoint(x: area.midX, y: area.minY + 70)
    let controls = controls(ghost, on: screen)
    for direction in NudgeDirection.allCases {
        let offset = PlacementHUDLayout.arrowOffset(for: direction)
        #expect(controls.arrows[direction] == CGPoint(x: ghost.x + offset.width, y: ghost.y + offset.height))
    }
    #expect(controls.row == PlacementHUDLayout.actionRow(center: ghost, viewSize: screen.size, insets: screen.insets, reasonSize: nil))
}

/// A phone this short has no room for the callout under or beside the tray
/// and the banner together.
private let shortPhones = [phones[1], phones[3]]

/// The tray and the column banner where the HUD puts them: centered in the
/// left column, under the bar and the event chip.
private func columnPanels(on screen: Screen, chips: CGFloat) -> (tray: CGRect, banner: CGRect) {
    let layout = screen.layout
    let hudWidth = screen.safeArea.width - layout.margin * 2
    let width = MinimapLayout.trayColumnWidth(hudWidth: hudWidth, layout: layout, showsMinimap: false)
    let midX = screen.insets.leading + layout.margin + layout.railInset + width / 2
    let columns = StocksTrayLayout.columns(fitting: width, isPhone: layout.isPhone, chips: 12)
    let trayWidth = StocksTrayLayout.width(columns: columns)
    let top = screen.insets.top + layout.margin + layout.controlHeight + 8 + chips
    let tray = CGRect(x: midX - trayWidth / 2, y: top, width: trayWidth, height: layout.isPhone ? 130 : 80)
    let bannerWidth = min(width - 48, 360)
    let banner = CGRect(x: midX - bannerWidth / 2, y: tray.maxY + 12, width: bannerWidth, height: 56)
    return (tray, banner)
}

private func freeArea(on screen: Screen, chips: CGFloat, panels: [CGRect]) -> CGRect {
    InspectorCalloutLayout.freeArea(
        size: screen.size, insets: screen.insets, layout: screen.layout, showsMinimap: false,
        leadingChipsHeight: chips, panels: panels
    )
}

private func expectUsable(_ area: CGRect, on screen: Screen, clearOf panels: [CGRect]) {
    let open = freeArea(on: screen, chips: 30, panels: [])
    #expect(open.contains(area), "\(area) leaves \(open)")
    #expect(area.width >= InspectorCalloutLayout.width(for: screen.idiom))
    #expect(area.height >= InspectorCalloutLayout.minHeight)
    for panel in panels {
        #expect(!area.intersects(panel), "\(area) overlaps \(panel)")
    }
}

@Test("the callout's area clears the open stocks tray", arguments: phones + pads + desktopAndTV)
private func theCalloutsAreaClearsTheOpenStocksTray(screen: Screen) {
    let tray = columnPanels(on: screen, chips: 30).tray
    expectUsable(freeArea(on: screen, chips: 30, panels: [tray]), on: screen, clearOf: [tray])
}

@Test(
    "the callout's area clears the tray and the banner under it",
    arguments: phones.filter { !["SE landscape", "iPhone landscape"].contains($0.name) } + pads + desktopAndTV
)
private func theCalloutsAreaClearsTheTrayAndTheBannerUnderIt(screen: Screen) {
    let panels = columnPanels(on: screen, chips: 30)
    expectUsable(
        freeArea(on: screen, chips: 30, panels: [panels.tray, panels.banner]), on: screen, clearOf: [panels.tray, panels.banner]
    )
}

@Test("the callout's area clears a wide banner above the build controls", arguments: phones)
private func theCalloutsAreaClearsAWideBanner(screen: Screen) {
    let banner = CGRect(x: screen.size.width / 2 - 150, y: screen.safeArea.maxY - 140, width: 300, height: 56)
    expectUsable(freeArea(on: screen, chips: 30, panels: [banner]), on: screen, clearOf: [banner])
}

@Test("a short phone with the tray open: a banner that would leave no room is left over the callout", arguments: shortPhones)
private func aBannerThatWouldLeaveNoRoomIsLeftOverTheCallout(screen: Screen) {
    let panels = columnPanels(on: screen, chips: 30)
    let area = freeArea(on: screen, chips: 30, panels: [panels.tray, panels.banner])
    #expect(area == freeArea(on: screen, chips: 30, panels: [panels.tray]))
    expectUsable(area, on: screen, clearOf: [panels.tray])
}

@Test("no panels leave the callout's area as it was", arguments: phones + pads + desktopAndTV)
private func noPanelsLeaveTheCalloutsAreaAsItWas(screen: Screen) {
    #expect(freeArea(on: screen, chips: 30, panels: []) == InspectorCalloutLayout.freeArea(
        size: screen.size, insets: screen.insets, layout: screen.layout, showsMinimap: false, leadingChipsHeight: 30
    ))
}
