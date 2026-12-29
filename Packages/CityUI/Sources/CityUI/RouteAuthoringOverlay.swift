import CityCore
import SwiftUI

/// The bottom panel while the player authors a route: ports by name,
/// message, a row for each port, Undo, Cancel and Commit.
/// Spec: `platform-shells` / Route mode, Manifest editor sheet.
struct RouteAuthoringOverlay: View {
    let session: GameSession
    let authoring: RouteAuthoringViewModel
    /// A short screen shows two rows before they scroll, a tall one three.
    var isCompactHeight = false
    /// The screen the panel stands on, where a picked port is to show clear of it.
    var screen: HUDScreen?
    /// The panel's card as laid out, in full-screen coordinates.
    @State private var panel = CGRect.zero
    @State private var editing: ManifestEditTarget?
    /// The mean height of the rows as they are laid out.
    @State private var rowHeight: CGFloat = 57
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let rows = authoring.stopRows
        ScrollViewReader { proxy in
            VStack(alignment: .leading, spacing: 8) {
                // Only the rows scroll, so that the message stays; where even that is
                // too tall, as at the largest text sizes, all but the buttons does.
                ViewThatFits(in: .vertical) {
                    VStack(alignment: .leading, spacing: 8) {
                        header
                        message
                        if !rows.isEmpty {
                            RowsHeightLayout(row: rowHeight, most: isCompactHeight ? 2 : 3) {
                                ScrollView {
                                    list(rows).onGeometryChange(for: CGFloat.self, of: \.size.height) { height in
                                        rowHeight = height / CGFloat(rows.count)
                                    }
                                }
                            }
                        }
                    }
                    ScrollView {
                        VStack(alignment: .leading, spacing: 8) {
                            header
                            message.id(Self.messageID)
                            list(rows)
                        }
                    }
                }
                footer
            }
            // Brings the row of a port just added into view, also after the phone is turned.
            .onChange(of: [rows.count, isCompactHeight ? 1 : 0], initial: true) {
                if rows.count > 1 { proxy.scrollTo(rows.count, anchor: .bottom) }
            }
            .onChange(of: authoring.refusals) {
                proxy.scrollTo(Self.messageID, anchor: .top)
            }
        }
        .padding(12)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .background(Color.clear.routeTarget(.panel))
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { panel = $0 }
        // The pick comes before the layout with its row, which then moves the map again.
        .onChange(of: panel) { showPickedPort() }
        .onChange(of: authoring.pickedPort?.port) { showPickedPort() }
        // A short screen is wide: the panel stands to one side, and the map beside it takes the next tap.
        .frame(maxWidth: isCompactHeight ? 320 : nil)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .sheet(item: $editing) { target in
            ManifestEditorSheet(title: target.title, model: target.model, actions: authoring.manifest[target.id] ?? []) { actions in
                authoring.setManifest(actions, forPort: target.id)
            }
            .tvSheetWidth()
            .coversTheGame(of: session)
        }
    }

    private static let messageID = "message"

    private func showPickedPort() {
        guard let screen, panel.height > 0 else { return }
        session.showPickedPort(clearOf: panel, on: screen, animated: !reduceMotion)
    }

    private func list(_ rows: [RouteStopRow]) -> some View {
        RouteStopList(rows: rows) { row in
            guard let snapshot = authoring.snapshot else { return }
            editing = ManifestEditTarget(id: row.port, title: row.name, model: ManifestEditorModel(snapshot: snapshot, port: row.port))
        }
    }

    private var header: some View {
        let title = Text(l10n: "routes.newRouteTitle").font(.headline)
        return ViewThatFits(in: .horizontal) {
            HStack {
                title
                Spacer()
                portsMenu
            }
            VStack(alignment: .leading, spacing: 4) {
                title
                portsMenu
            }
        }
    }

    private var message: some View {
        RouteMessage(text: authoring.message, isWarning: authoring.isWarning).routeTarget(.message)
    }

    /// Undo gives up its word before the row breaks in two. The buttons stop
    /// growing where the HUD's do, so that what scrolls above them keeps room.
    private var footer: some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                undoButton(undoLabel)
                Spacer(minLength: 0)
                endButtons
            }
            SplitButtonRow { undoButton(undoLabel.labelStyle(.iconOnly)) } trailing: { endButtons }
        }
        .buttonStyle(.bordered)
        .hudChromeTypeSize()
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
            .largeContent()
            .disabled(authoring.inProgressWaypoints.isEmpty)
    }

    @ViewBuilder
    private var endButtons: some View {
        Button(role: .cancel, action: session.cancelRouteAuthoring) { Text(l10n: "common.cancel").tallLabel() }
            .largeContent()
        Button(action: session.commitRouteAuthoring) { Text(l10n: "routes.commit").tallLabel() }
            .largeContent()
            .buttonStyle(.borderedProminent)
            .routeTarget(.commit)
    }
}

private extension View {
    /// A long press shows the button large, where its text stops growing.
    func largeContent() -> some View {
        #if os(iOS)
        accessibilityShowsLargeContentViewer()
        #else
        self
        #endif
    }
}

/// What the planner says. A warning's sign is red and its words stay in the text colour.
struct RouteMessage: View {
    let text: String
    let isWarning: Bool

    var body: some View {
        Label {
            Text(text)
        } icon: {
            Image(systemName: isWarning ? "exclamationmark.triangle.fill" : "hand.tap")
                .foregroundStyle(isWarning ? .red : .primary)
        }
        .font(.callout.weight(.medium))
        .foregroundStyle(.primary)
        .fixedSize(horizontal: false, vertical: true)
    }
}

extension View {
    /// With the padding of a bordered button, a target at least 44 points tall.
    func tallLabel() -> some View {
        font(.subheadline.weight(.medium)).fixedSize(horizontal: false, vertical: true).frame(minWidth: 30, minHeight: 30)
    }
}
