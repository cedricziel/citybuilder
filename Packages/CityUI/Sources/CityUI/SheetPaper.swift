import SwiftUI

// Market's parchment for Research and Orders, which a phone holds at half height: the map showed
// through the system's glass and made their grey text hard to read. Other screens keep the
// system's look. Spec: `platform-shells` / Parchment panels.

/// On the sheet's root: the paper behind it, and what reads on it.
private struct SheetPaper: ViewModifier {
    @Environment(\.hudSheetIdiom) private var idiom

    func body(content: Content) -> some View {
        if (idiom ?? HUDMetrics.idiom) == .phone {
            content
                .foregroundStyle(Parchment.ink)
                .environment(\.isOnSheetPaper, true)
                .tint(Parchment.edge)
                .environment(\.colorScheme, .light)
                .presentationBackground(Parchment.paper)
        } else {
            content
        }
    }
}

/// Inside the navigation stack, which covers the sheet's own background.
private struct SheetPaperGround: ViewModifier {
    @Environment(\.hudSheetIdiom) private var idiom

    func body(content: Content) -> some View {
        if (idiom ?? HUDMetrics.idiom) == .phone {
            content.parchmentListBackground().background(Parchment.paper)
        } else {
            content
        }
    }
}

extension View {
    func sheetPaper() -> some View {
        modifier(SheetPaper())
    }

    func sheetPaperGround() -> some View {
        modifier(SheetPaperGround())
    }
}

extension EnvironmentValues {
    @Entry var isOnSheetPaper = false
}

/// A second line under a title: the system's grey, and on a sheet's paper the parchment's own
/// darker ink, where that grey is faint.
struct SecondLine: ShapeStyle {
    func resolve(in environment: EnvironmentValues) -> AnyShapeStyle {
        environment.isOnSheetPaper ? AnyShapeStyle(Parchment.soft) : AnyShapeStyle(.secondary)
    }
}
