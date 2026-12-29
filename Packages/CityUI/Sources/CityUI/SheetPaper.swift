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
            content.parchmentListBackground().background(Parchment.paper).paperNavigationBar()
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

    /// The system draws a navigation bar's title and buttons by the bar's own scheme, which the
    /// environment's doesn't reach: a phone in dark mode would draw them white on the paper. The
    /// scheme only holds while the bar's background shows.
    func paperNavigationBar() -> some View {
        #if os(iOS)
        toolbarBackground(Parchment.paper, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.light, for: .navigationBar)
        #else
        self
        #endif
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
