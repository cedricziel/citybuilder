import CityCore
import SwiftUI

/// The bottom panel while the player authors a route: ports by name,
/// message, stops, Undo, Cancel and Commit. Port stops open the manifest editor.
/// Spec: `platform-shells` / Route mode, Manifest editor sheet.
struct RouteAuthoringOverlay: View {
    let session: GameSession
    let authoring: RouteAuthoringViewModel
    @State private var editing: ManifestEditTarget?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(l10n: "routes.newRouteTitle").font(.headline)
                Spacer()
                portsMenu
            }
            Label(authoring.message, systemImage: authoring.isWarning ? "exclamationmark.triangle.fill" : "hand.tap")
                .font(.callout)
                .foregroundStyle(authoring.isWarning ? .red : .primary)
            if !authoring.inProgressWaypoints.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(Array(authoring.inProgressWaypoints.enumerated()), id: \.offset) { index, waypoint in
                            stopChip(index: index, waypoint: waypoint)
                        }
                    }
                }
            }
            // Undo gives up its word before the row breaks in two.
            ViewThatFits(in: .horizontal) {
                HStack {
                    undoButton(undoLabel)
                    Spacer(minLength: 0)
                    endButtons
                }
                SplitButtonRow { undoButton(undoLabel.labelStyle(.iconOnly)) } trailing: { endButtons }
            }
            .buttonStyle(.bordered)
        }
        .padding(12)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .sheet(item: $editing) { target in
            ManifestEditorSheet(title: target.title, model: target.model, actions: authoring.manifest[target.id] ?? []) { actions in
                authoring.setManifest(actions, forPort: target.id)
            }
            .tvSheetWidth()
            .coversTheGame(of: session)
        }
    }

    /// Every port but the last stop, yours first.
    private var portsMenu: some View {
        let ports = authoring.portsToPick
        return Menu {
            portSection("routes.yourPorts", ports.filter(\.isYours))
            portSection("routes.neighbourPorts", ports.filter { !$0.isYours })
        } label: {
            Label(GameText.string("routes.ports"), systemImage: "ferry.fill").tallLabel()
        }
        .menuStyle(.button)
        .buttonStyle(.bordered)
        .disabled(ports.isEmpty)
    }

    @ViewBuilder
    private func portSection(_ title: String, _ ports: [RoutePort]) -> some View {
        if !ports.isEmpty {
            Section(GameText.string(title)) {
                ForEach(ports) { port in
                    Button { session.addRouteStop(at: port.id, animated: !reduceMotion) } label: {
                        Label { Text(verbatim: port.name) } icon: { dot(port.colourHex) }
                    }
                }
            }
        }
    }

    /// Drawn as a picture, because a menu tints symbols in its own colour.
    private func dot(_ hex: String) -> Image {
        Image(size: CGSize(width: 14, height: 14)) { context in
            context.fill(Path(ellipseIn: CGRect(x: 1, y: 1, width: 12, height: 12)), with: .color(Color(hex: hex)))
        }
    }

    private var undoLabel: some View {
        Label(GameText.string("common.undo"), systemImage: "arrow.uturn.backward")
    }

    private func undoButton(_ label: some View) -> some View {
        Button(action: authoring.removeLastWaypoint) { label.tallLabel() }
            .disabled(authoring.inProgressWaypoints.isEmpty)
    }

    @ViewBuilder
    private var endButtons: some View {
        Button(role: .cancel, action: session.cancelRouteAuthoring) { Text(l10n: "common.cancel").tallLabel() }
        Button(action: session.commitRouteAuthoring) { Text(l10n: "routes.commit").tallLabel() }
            .buttonStyle(.borderedProminent)
    }

    @ViewBuilder
    private func stopChip(index: Int, waypoint: Waypoint) -> some View {
        let snapshot = authoring.snapshot
        let label = snapshot.map { RouteStopLabel.text(for: waypoint, in: $0) } ?? GameText.string("routes.stop")
        if case let .port(id) = waypoint, let snapshot {
            Button {
                editing = ManifestEditTarget(id: id, title: label, model: ManifestEditorModel(snapshot: snapshot, port: id))
            } label: {
                let actions = authoring.manifest[id]?.count ?? 0
                Label(String("\(index + 1). \(label)\(actions > 0 ? " · \(actions)" : "")"), systemImage: "shippingbox")
            }
            .buttonStyle(.bordered)
            .accessibilityHint(GameText.string("routes.editStopHint"))
        } else {
            Text(verbatim: "\(index + 1). \(label)")
                .font(.callout)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(.quaternary, in: Capsule())
        }
    }
}

private extension View {
    /// With the padding of a bordered button, a target at least 44 points tall.
    func tallLabel() -> some View {
        font(.subheadline.weight(.medium)).lineLimit(1).frame(minWidth: 20, minHeight: 30)
    }
}
