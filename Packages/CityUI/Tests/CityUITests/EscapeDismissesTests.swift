#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import CityUI

@Suite("Escape on a question whose Cancel is the default")
@MainActor
struct EscapeDismissesTests {
    private final class Question {
        var isUp = true

        var binding: Binding<Bool> {
            Binding(get: { self.isUp }, set: { self.isUp = $0 })
        }
    }

    private func press(_ keyCode: UInt16, _ characters: String) -> NSEvent {
        NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil,
            characters: characters, charactersIgnoringModifiers: characters, isARepeat: false, keyCode: keyCode
        )!
    }

    @Test("Escape closes the question and goes no further")
    func escapeCloses() {
        let question = Question()
        let passed = EscapeDismisses.handle(press(53, "\u{1b}"), isPresented: question.binding)
        #expect(passed == nil)
        #expect(!question.isUp)
    }

    @Test("Return is left to the default button")
    func returnPasses() {
        let question = Question()
        let event = press(36, "\r")
        #expect(EscapeDismisses.handle(event, isPresented: question.binding) === event)
        #expect(question.isUp)
    }

    @Test("Escape with no question up is left alone")
    func nothingToClose() {
        let question = Question()
        question.isUp = false
        let event = press(53, "\u{1b}")
        #expect(EscapeDismisses.handle(event, isPresented: question.binding) === event)
    }
}
#endif
