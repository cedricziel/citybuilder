import CityCore
import SwiftUI

/// A route's row in "Ships & islands". Spec: `platform-shells` / Routes button
/// and route list, Assigning a ship to a route.
struct RouteRowView: View {
    let row: RouteListRow
    let list: RouteListViewModel
    let isSelected: Bool
    let canAssignShip: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button {
                list.select(isSelected ? nil : row.id)
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.title).font(.headline)
                        Text(row.stops).font(.caption)
                        Text(row.status).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: isSelected ? "eye.fill" : "eye")
                        .accessibilityLabel(isSelected ? GameText.string("routes.shownOnMap") : GameText.string("routes.showOnMap"))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // At large text one line would break the words, so the buttons stand under one another.
            ViewThatFits(in: .horizontal) {
                HStack {
                    pauseButton
                    assignButton
                    Spacer()
                    deleteButton
                }
                VStack(alignment: .leading, spacing: 10) {
                    pauseButton
                    assignButton
                    deleteButton
                }
            }
            .buttonStyle(.borderless)
            .font(.callout)
        }
    }

    private var pauseButton: some View {
        Group {
            if row.isPaused {
                Button(GameText.string("routes.resume"), systemImage: "play.fill") { list.resume(row.id) }
            } else {
                Button(GameText.string("routes.pause"), systemImage: "pause.fill") { list.pause(row.id) }
            }
        }
        .routeRowPart(.pause)
    }

    private var assignButton: some View {
        Button(canAssignShip ? GameText.string("routes.assignShip") : GameText.string("routes.noIdleShip"), systemImage: "ferry") {
            list.assignIdleShip(to: row.id)
        }
        .disabled(!canAssignShip)
        .routeRowPart(.assign)
    }

    private var deleteButton: some View {
        Button(GameText.string("common.delete"), systemImage: "trash", role: .destructive) { list.delete(row.id) }
            .labelStyle(.iconOnly)
            .routeRowPart(.delete)
    }
}

/// The parts of a route's row a layout test measures.
enum RouteRowPart: Hashable {
    case pause, assign, delete
}

struct RouteRowParts: PreferenceKey {
    static var defaultValue: [RouteRowPart: Anchor<CGRect>] {
        [:]
    }

    static func reduce(value: inout [RouteRowPart: Anchor<CGRect>], nextValue: () -> [RouteRowPart: Anchor<CGRect>]) {
        value.merge(nextValue()) { first, _ in first }
    }
}

private extension View {
    func routeRowPart(_ part: RouteRowPart) -> some View {
        anchorPreference(key: RouteRowParts.self, value: .bounds) { [part: $0] }
    }
}

extension CityRootView {
    var routesBinding: Binding<Bool> {
        Binding(get: { session.isRoutesPresented }, set: { session.isRoutesPresented = $0 })
    }

    var routesButton: some View {
        Button {
            session.isRoutesPresented = true
        } label: {
            Image(systemName: "ferry.fill")
                .hudIconFont()
                .hudRoundButtonFace()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(GameText.string("ships.title"))
    }
}

extension View {
    func routesSheet(session: GameSession, isPresented: Binding<Bool>) -> some View {
        sheet(isPresented: isPresented) {
            ShipsListView(session: session) { isPresented.wrappedValue = false }
                .tvSheetWidth()
        }
    }
}
