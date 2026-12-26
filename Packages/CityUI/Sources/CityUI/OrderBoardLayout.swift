import CoreGraphics
import SwiftUI

/// Where the order board sits and how wide it is. Spec: `platform-shells`
/// / Order board layout.
public enum OrderBoardLayout {
    /// Shorter than this, the board is not worth a column.
    public static let minHeight: CGFloat = 160
    /// The tool strip's band above the bottom edge when no minimap shares
    /// that row.
    static let toolStripBand: CGFloat = 64

    public enum Presentation: Equatable, Sendable {
        case column
        case sheet
    }

    public static func width(for idiom: HUDIdiom) -> CGFloat {
        switch idiom {
        case .phone: 300
        case .pad, .mac: 340
        case .tv: 520
        }
    }

    /// A sheet where the column has no room: a phone in portrait or a
    /// window narrower than 600 points with the dock.
    public static func presentation(for layout: HUDLayout) -> Presentation {
        layout.placement == .bottomDock && (layout.isPhone || layout.isCompactWidth) ? .sheet : .column
    }

    /// A phone in landscape, too short for the board's usual card: `ShortOrderCardView` keeps the
    /// first offer's buttons in view.
    static func isShort(_ layout: HUDLayout) -> Bool {
        layout.isPhone && layout.placement == .leftRail
    }

    /// What the board shows as: the column when its frame fits, else the
    /// sheet, so the chip always opens something.
    public static func presentation(
        in size: CGSize, insets: EdgeInsets, layout: HUDLayout, showsMinimap: Bool, showsFirstSteps: Bool
    ) -> Presentation {
        frame(in: size, insets: insets, layout: layout, showsMinimap: showsMinimap, showsFirstSteps: showsFirstSteps) == nil
            ? .sheet : .column
    }

    /// One replaces the other where the callout, the board and the rail
    /// cannot fit together.
    public static func replacesInspector(layout: HUDLayout) -> Bool {
        layout.isPhone || layout.isCompactWidth || layout.isCompactHeight
    }

    /// The board's frame in full-screen coordinates, or nil when it is a
    /// sheet or there is no room. It uses the callout's free area, so it
    /// clears the top bar, the minimap, the first-steps capsule, the rail
    /// and the dock, and the tool strip's row. A short screen's board takes that row too while
    /// no tool is armed and the minimap is off; whether it is a column does not depend on that.
    public static func frame(
        in size: CGSize, insets: EdgeInsets, layout: HUDLayout, showsMinimap: Bool, showsFirstSteps: Bool,
        holdsToolStripRow: Bool = true
    ) -> CGRect? {
        guard presentation(for: layout) == .column else { return nil }
        let free = InspectorCalloutLayout.freeArea(
            size: size, insets: insets, layout: layout.withFirstStepsCollapsed, showsMinimap: showsMinimap,
            showsFirstSteps: showsFirstSteps
        )
        var bottom = free.maxY
        if layout.placement == .leftRail {
            // The board's column is the minimap's: it ends above it, else above the tool strip.
            let limit = showsMinimap
                ? MinimapLayout.frame(in: size, insets: insets, layout: layout).minY - MinimapLayout.gap
                : size.height - insets.bottom - layout.margin - toolStripBand
            bottom = min(bottom, limit)
        }
        let width = width(for: layout.idiom)
        var frame = CGRect(
            x: size.width - insets.trailing - layout.margin - width, y: free.minY, width: width, height: bottom - free.minY
        )
        guard frame.height >= minHeight else { return nil }
        if isShort(layout), !holdsToolStripRow, !showsMinimap {
            frame.size.height = free.maxY - frame.minY
        }
        return frame
    }
}
