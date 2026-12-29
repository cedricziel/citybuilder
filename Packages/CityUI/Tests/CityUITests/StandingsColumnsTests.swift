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
    // A phone's body size; a Mac's is smaller.
    .font(.system(size: 17))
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

@Test("a phone held upright stacks above the default size, a wider panel at accessibility sizes")
func standingsStackRule() {
    #expect(!StandingsColumn.stacks(width: 375, typeSize: .large))
    #expect(StandingsColumn.stacks(width: 375, typeSize: .xLarge))
    #expect(StandingsColumn.stacks(width: 440, typeSize: .xxxLarge))
    #expect(!StandingsColumn.stacks(width: 667, typeSize: .xxxLarge))
    #expect(StandingsColumn.stacks(width: 667, typeSize: .accessibility1))
}

/// The small phone's rows in German, with an iPhone's body sizes: the default and the largest.
/// macOS does not grow its fonts with the text size, so the size is set here.
@MainActor
@Test("the rows on a small phone, to look at", .closesWindows, arguments: [(false, CGFloat(17)), (true, 23), (true, 53)])
func standingsShots(stacks: Bool, body: CGFloat) {
    Language.$scoped.withValue(.de) {
        let view = VStack(alignment: .leading, spacing: 16) {
            if !stacks { StandingsHeadingRow(rows: towns) }
            ForEach(towns) { StandingsRowView(row: $0, rows: towns, stacks: stacks) }
        }
        .font(.system(size: body))
        .frame(width: 311)
        .padding(8)
        .background(Color.white)
        let host = NSHostingView(rootView: AnyView(view))
        host.frame = CGRect(origin: .zero, size: host.fittingSize)
        host.layoutSubtreeIfNeeded()
        keepShot(host, "panel-\(Int(body))")
    }
}

@MainActor
@Test("the headings", arguments: [(Language.en, ["Residents", "Age", "Money"]), (.de, ["Einwohner", "Zeitalter", "Geld"])])
func standingsHeadings(language: Language, words: [String]) {
    Language.$scoped.withValue(language) {
        #expect(StandingsColumn.allCases.map(\.heading) == words)
    }
}
#endif
