import SwiftUI
#if os(macOS)
import AppKit
#endif

extension View {
    /// For an alert whose Cancel button is also the default. A Mac button holds one key, so with
    /// Return on it, Escape would reach nothing.
    @ViewBuilder
    func escapeDismisses(_ isPresented: Binding<Bool>) -> some View {
        #if os(macOS)
        modifier(EscapeDismisses(isPresented: isPresented))
        #else
        self
        #endif
    }
}

#if os(macOS)
struct EscapeDismisses: ViewModifier {
    @Binding var isPresented: Bool
    @State private var monitor: Any?

    func body(content: Content) -> some View {
        content
            .onChange(of: isPresented, initial: true) { watch() }
            .onDisappear(perform: stop)
    }

    /// Escape ends the question and goes no further. Every other key passes.
    static func handle(_ event: NSEvent, isPresented: Binding<Bool>) -> NSEvent? {
        guard event.keyCode == 53, isPresented.wrappedValue else { return event }
        isPresented.wrappedValue = false
        return nil
    }

    private func watch() {
        stop()
        guard isPresented else { return }
        let question = $isPresented
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            Self.handle(event, isPresented: question)
        }
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}
#endif
