#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityUI

// Spec: `platform-shells` / Standings panel.

private func row(_ id: Int, _ name: String, _ population: String, _ age: String, _ wealth: String) -> StandingsPanelModel.Row {
    StandingsPanelModel.Row(
        id: id, name: name, colourHex: "#000000", population: population, age: age, wealth: wealth, isPlayer: id == 0
    )
}

/// The longest names and figures beside the shortest.
@MainActor private let towns = [
    row(0, "You", "84", "Medieval", "$1,250"),
    row(1, "Ravenshore", "480", "Industriezeitalter", "$30,775"),
    row(2, "Tidemoor", "8", "Antike", "$5")
]

/// A phone's body and caption sizes at a text size. macOS does not grow its fonts with it, so they are set here.
private struct PhoneText: CustomTestStringConvertible {
    let body: CGFloat
    let caption: CGFloat
    var testDescription: String {
        "\(Int(body))/\(Int(caption))"
    }

    static let standard = PhoneText(body: 17, caption: 12)
}

private extension View {
    func phoneText(_ text: PhoneText) -> some View {
        font(.system(size: text.body)).environment(\.standingsCaption, .system(size: text.caption))
    }
}

/// The width of `view` with nothing shrunk or cut.
@MainActor
private func idealWidth(_ view: some View) -> CGFloat {
    NSHostingView(rootView: view.fixedSize()).fittingSize.width
}

private final class Record {
    var cells: [StandingsColumn: [CGRect]] = [:]
}

/// Where the cells of the headings and of each row are, in a panel `width` wide.
@MainActor
private func cells(width: CGFloat) -> [StandingsColumn: [CGRect]] {
    let record = Record()
    let view = VStack(alignment: .leading) {
        StandingsHeadingRow(rows: towns)
        ForEach(towns) { StandingsRowView(row: $0, rows: towns) }
    }
    .overlayPreferenceValue(StandingsCellFrames.self) { frames in
        GeometryReader { proxy in
            let laidOut = Dictionary(grouping: frames, by: \.column).mapValues { $0.map { proxy[$0.bounds] } }
            Color.clear.onChange(of: laidOut, initial: true) { record.cells = laidOut }
        }
    }
    .phoneText(.standard)
    .frame(width: width)
    let host = NSHostingView(rootView: AnyView(view))
    host.frame = CGRect(x: 0, y: 0, width: width, height: 400)
    let window = testWindow(contentRect: host.frame)
    window.contentView = host
    host.layoutSubtreeIfNeeded()
    RunLoop.current.run(until: Date().addingTimeInterval(0.1))
    keepShot(host, "standings-\(Int(width))-\(Language.current)")
    return record.cells
}

/// 311 points is a row of a 375 point phone.
@MainActor
@Test(
    "scenario: each column stands under its heading", .closesWindows,
    arguments: [CGFloat(311), 520], Language.shipped
)
func standingsColumnsLineUp(width: CGFloat, language: Language) throws {
    try Language.$scoped.withValue(language) {
        let columns = cells(width: width)
        for column in StandingsColumn.allCases {
            let frames = try #require(columns[column])
            #expect(frames.count == towns.count + 1, "\(column): \(frames)")
            let first = try #require(frames.first)
            for frame in frames {
                #expect(abs(frame.minX - first.minX) < 0.5 && abs(frame.maxX - first.maxX) < 0.5, "\(column): \(frames)")
            }
            #expect(first.maxX <= width + 0.5)
        }
    }
}

@MainActor
@Test("nothing shrinks in a row of a small phone at the default size", arguments: Language.shipped)
func standingsRowFits(language: Language) {
    Language.$scoped.withValue(language) {
        for town in towns {
            #expect(idealWidth(StandingsRowView(row: town, rows: towns).phoneText(.standard)) <= 311, "\(town.name)")
        }
        #expect(idealWidth(StandingsHeadingRow(rows: towns).phoneText(.standard)) <= 311)
    }
}

/// 0.65 of a 17 point name is the 11 points a phone can still read.
@MainActor
@Test(
    "the longest name shrinks no further than 0.65 above the default size", arguments: Language.shipped,
    [PhoneText(body: 19, caption: 14), PhoneText(body: 21, caption: 16)]
)
private func standingsLongNames(language: Language, text: PhoneText) {
    Language.$scoped.withValue(language) {
        let longest = row(0, "Mariner's Rest", "480", "Industriezeitalter", "$30,775")
        let name = idealWidth(Text(longest.name).bold().font(.system(size: text.body)))
        let whole = idealWidth(StandingsRowView(row: longest, rows: [longest]).phoneText(text))

        #expect(whole - name * 0.35 <= 311, "name \(name), row \(whole)")
    }
}

@Test("a phone held upright stacks above the two largest sizes, a wider panel at accessibility sizes")
func standingsStackRule() {
    #expect(!StandingsColumn.stacks(width: 375, typeSize: .large))
    #expect(!StandingsColumn.stacks(width: 375, typeSize: .xxLarge))
    #expect(StandingsColumn.stacks(width: 440, typeSize: .xxxLarge))
    #expect(!StandingsColumn.stacks(width: 667, typeSize: .xxxLarge))
    #expect(StandingsColumn.stacks(width: 667, typeSize: .accessibility1))
}

/// The small phone's rows in German: the default size, the largest with columns, and stacked.
@MainActor
@Test("the rows on a small phone, to look at", .closesWindows, arguments: [
    (false, PhoneText.standard), (false, PhoneText(body: 21, caption: 16)),
    (true, PhoneText(body: 23, caption: 18)), (true, PhoneText(body: 53, caption: 44))
])
private func standingsShots(stacks: Bool, text: PhoneText) {
    Language.$scoped.withValue(.de) {
        let view = VStack(alignment: .leading, spacing: 16) {
            if !stacks { StandingsHeadingRow(rows: towns) }
            ForEach(towns) { StandingsRowView(row: $0, rows: towns, stacks: stacks) }
        }
        .phoneText(text)
        .frame(width: 311)
        .padding(8)
        .background(Color.white)
        .environment(\.colorScheme, .light)
        let host = NSHostingView(rootView: AnyView(view))
        host.appearance = NSAppearance(named: .aqua)
        host.frame = CGRect(origin: .zero, size: host.fittingSize)
        host.layoutSubtreeIfNeeded()
        keepShot(host, "panel-\(Int(text.body))")
    }
}

@MainActor
@Test("the headings", arguments: [(Language.en, ["Residents", "Money"]), (.de, ["Einwohner", "Geld"])])
func standingsHeadings(language: Language, words: [String]) {
    Language.$scoped.withValue(language) {
        #expect(StandingsColumn.allCases.map(\.heading) == words)
    }
}
#endif
