import CoreGraphics
import Foundation
import SwiftUI
import Testing
@testable import CityUI

// The event chip sits under the top row, in the HUD's left column, and draws
// over the inspector callout. A tall callout, such as the expanded town
// center, must start below it.

// iPhone 17 in portrait: 402 x 874 points.
private let phoneSize = CGSize(width: 402, height: 874)
private let phoneInsets = EdgeInsets(top: 62, leading: 0, bottom: 34, trailing: 0)

@Test("iPhone: an expanded callout near the top stays clear of the event chip")
func iPhoneAnExpandedCalloutNearTheTopStaysClearOfTheEventChip() {
    let phone = HUDLayout.make(size: phoneSize, idiom: .phone)
    let chipHeight = EventChipLayout.height(layout: phone)
    let bounds = InspectorCalloutLayout.freeArea(
        size: phoneSize, insets: phoneInsets, layout: phone, showsMinimap: false, leadingChipsHeight: chipHeight
    )
    let barBottom = InspectorCalloutLayout.topBarBottom(topInset: phoneInsets.top, layout: phone)
    #expect(barBottom == phoneInsets.top + 8 + 44 + 8)
    let chip = CGRect(x: phoneInsets.leading + phone.margin, y: barBottom, width: 160, height: chipHeight)
    // The playtest's shot 09: the market callout, expanded, over a town
    // center under the top bar.
    let calloutSize = CGSize(width: InspectorCalloutLayout.width(for: .phone), height: 400)
    let placed = InspectorCalloutLayout.place(
        anchor: CGPoint(x: 230, y: 330), buildingHalfSize: CGSize(width: 48, height: 40),
        calloutSize: calloutSize, bounds: bounds, placement: phone.placement
    )
    #expect(!CGRect(origin: placed.origin, size: calloutSize).intersects(chip))
}

@Test("the chip lowers the free area's top and changes nothing else")
func theChipLowersTheFreeAreasTopAndChangesNothingElse() {
    let phone = HUDLayout.make(size: phoneSize, idiom: .phone)
    let without = InspectorCalloutLayout.freeArea(size: phoneSize, insets: phoneInsets, layout: phone, showsMinimap: false)
    let with = InspectorCalloutLayout.freeArea(
        size: phoneSize, insets: phoneInsets, layout: phone, showsMinimap: false, leadingChipsHeight: 30
    )
    #expect(with.minY == without.minY + 30 + MinimapLayout.gap)
    #expect(with.maxY == without.maxY)
    #expect(with.minX == without.minX && with.maxX == without.maxX)
}

@Test("a lower band, such as the minimap's, still wins over the chip")
func aLowerBandStillWinsOverTheChip() {
    let phone = HUDLayout.make(size: phoneSize, idiom: .phone)
    let minimap = InspectorCalloutLayout.freeArea(size: phoneSize, insets: phoneInsets, layout: phone, showsMinimap: true)
    let both = InspectorCalloutLayout.freeArea(
        size: phoneSize, insets: phoneInsets, layout: phone, showsMinimap: true, leadingChipsHeight: 30
    )
    #expect(both.minY == max(minimap.minY, InspectorCalloutLayout.topBarBottom(topInset: phoneInsets.top, layout: phone) + 30 + 8))
}
