import CityCore
import Foundation
import Testing
@testable import CityUI

// Scenarios from openspec/changes/redesign-hud-map-first/specs/platform-shells/spec.md.

@MainActor
@Test("scenario: tool strip chips without hover")
func scenarioToolStripChipsWithoutHover() throws {
    let session = GameSession()
    session.selectTool(.place(.sawmill))
    #expect(session.hoveredTile == nil)
    let breakdown = try #require(session.armedCostBreakdown)
    #expect(breakdown[.wood] == GhostCost(need: 4, have: 6, status: .ok))
    // The town's first sawmill needs no plank.
    #expect(breakdown[.planks] == nil)
}

@Test("scenario: the phone's hint is short beside the costs")
func scenarioThePhonesHintIsShortBesideTheCosts() {
    #expect(ToolStripText.hint(for: .place(.house), idiom: .phone) == "Tap, then ✓")
    #expect(ToolStripText.hint(for: .place(.house), idiom: .pad) == "Tap to position, then tap ✓ to place")
}

@Test("scenario: the guide's warning wraps on a phone")
func scenarioTheGuidesWarningWrapsOnAPhone() {
    #expect(ToolStripView.captionLines(idiom: .phone) == 2)
    for idiom in [HUDIdiom.pad, .mac, .tv] {
        #expect(ToolStripView.captionLines(idiom: idiom) == 1)
    }
}

@Test("scenario: tool strip hint")
func scenarioToolStripHint() {
    #expect(ToolStripText.hint(for: .demolish, idiom: .mac) == "Click what you want to remove")
    #expect(ToolStripText.hint(for: .place(.house), idiom: .mac) == "Click or drag to place house")
}

@Test("scenario: Apple TV tool strip hints")
func scenarioAppleTVToolStripHints() {
    #expect(ToolStripText.hint(for: .place(.house), idiom: .tv) == "Move, then click to place house. Back to cancel.")
    #expect(ToolStripText.hint(for: .place(.road), idiom: .tv, paintingRoad: false) == "Click to start painting road")
}

@Test("Apple TV tool strip hints for painting and demolish")
func appleTVToolStripHintsForPaintingAndDemolish() {
    #expect(ToolStripText.hint(for: .place(.road), idiom: .tv, paintingRoad: true) == "Click to stop painting road")
    #expect(ToolStripText.hint(for: .demolish, idiom: .tv) == "Click what you want to remove")
    #expect(ToolStripText.hint(for: .place(.road), idiom: .pad) == "Tap or drag to place road")
}

@Test("scenario: a road hint keeps tap or drag on touch")
func roadHintKeepsTapOrDragOnPhone() {
    #expect(ToolStripText.hint(for: .place(.road), idiom: .phone) == "Tap or drag to place road")
}
