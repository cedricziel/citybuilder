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
            HStack {
                if row.isPaused {
                    Button(GameText.string("routes.resume"), systemImage: "play.fill") { list.resume(row.id) }
                } else {
                    Button(GameText.string("routes.pause"), systemImage: "pause.fill") { list.pause(row.id) }
                }
                Button(canAssignShip ? GameText.string("routes.assignShip") : GameText.string("routes.noIdleShip"), systemImage: "ferry") {
                    list.assignIdleShip(to: row.id)
                }
                .disabled(!canAssignShip)
                Spacer()
                Button(GameText.string("common.delete"), systemImage: "trash", role: .destructive) { list.delete(row.id) }
                    .labelStyle(.iconOnly)
            }
            .buttonStyle(.borderless)
            .font(.callout)
        }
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
        .accessibilityLabel(GameText.string("routes.title"))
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
