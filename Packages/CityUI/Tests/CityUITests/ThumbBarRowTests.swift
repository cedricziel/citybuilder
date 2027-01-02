import CoreGraphics
import Testing
@testable import CityUI

// Spec: `platform-shells` / Room for Decor in the iPhone's bar.

@Test("five words that fit an equal share get one")
func shortWordsShareEqually() {
    #expect(ThumbBarRow.shares(wanted: [30, 28, 34, 29, 27], available: 220) == [44, 44, 44, 44, 44])
}

@Test("scenario: a long word takes what it needs, the others share the rest and stay 40 wide")
func aLongWordTakesItsNeed() {
    let shares = ThumbBarRow.shares(wanted: [30, 28, 46, 52, 27], available: 220)

    #expect(shares[2] >= 46 && shares[3] >= 52)
    #expect(shares.allSatisfy { $0 >= 40 })
    #expect(abs(shares.reduce(0, +) - 220) < 0.01)
}

@Test("words that don't fit at all shrink together rather than run out of the bar")
func wordsThatDoNotFitShrink() {
    let shares = ThumbBarRow.shares(wanted: [50, 50, 100], available: 100)
    #expect(shares == [25, 25, 50])
}

@Test("words over the room give up only what is past 40 points, while every button can keep 40")
func theShortWordsKeepTheirMinimum() {
    // The German bar with an open tray on a screen 375 points wide.
    let shares = ThumbBarRow.shares(wanted: [31, 28, 48, 53, 27], available: 215)

    #expect(shares[0] == 40 && shares[1] == 40 && shares[4] == 40)
    #expect(shares[2] > 40 && shares[3] > shares[2])
    #expect(abs(shares.reduce(0, +) - 215) < 0.01)
}
