import SwiftUI

/// Parchment-coloured card announcing a history event or a new age. With
/// `onResume` it holds the game and offers Resume (`deficit-hint` D1).
struct SessionBannerView: View {
    let banner: SessionBanner?
    var onResume: (() -> Void)?
    /// What the button says, "Resume" when nil.
    var buttonTitle: String?
    /// For a screen read from across the room with no game under it.
    var isLarge = false
    @FocusState private var resumeFocused: Bool
    #if os(macOS)
    @Environment(\.appearsActive) private var appearsActive
    #endif

    /// White on the leather fill, where the panel's own ink can't be read. The focused button
    /// on Apple TV, and any button of a Mac window in the background, has a light fill instead.
    private var resumeInk: Color {
        #if os(tvOS)
        Parchment.ink
        #elseif os(macOS)
        appearsActive ? .white : Parchment.ink
        #else
        .white
        #endif
    }

    /// More below than above under a large banner's button: focused, it
    /// grows, and then looks as far from the edge as the title does.
    var padding: (top: CGFloat, bottom: CGFloat) {
        guard isLarge else { return (8, 8) }
        return (24, onResume == nil ? 24 : 40)
    }

    var body: some View {
        if let banner {
            VStack(spacing: isLarge ? 8 : 2) {
                Text(banner.title)
                    .font(isLarge ? .title3.bold() : .headline)
                Text(banner.description)
                    .font(isLarge ? .body : .caption)
                    .multilineTextAlignment(.center)
                if let onResume {
                    Button(action: onResume) {
                        Text(buttonTitle ?? GameText.string("pause.resume")).foregroundStyle(resumeInk)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Parchment.edge)
                    // A focused button grows: a large banner leaves it room.
                    .padding(.top, isLarge ? 20 : 4)
                    .focused($resumeFocused)
                    .onAppear { resumeFocused = true }
                }
            }
            .padding(.horizontal, isLarge ? 40 : 14)
            .padding(.top, padding.top)
            .padding(.bottom, padding.bottom)
            .parchmentPanel(shadowsText: !isLarge)
            .hudChromeTypeSize()
            .measuringHUDPanel()
            .padding(.horizontal, 24)
            .panelTransition(.slide(.top))
            .accessibilityElement(children: onResume == nil ? .combine : .contain)
        }
    }
}

extension View {
    /// VoiceOver reads each banner as it shows.
    func announcingBanners(_ banner: SessionBanner?) -> some View {
        onChange(of: banner, initial: true) { _, banner in
            guard let banner else { return }
            AccessibilityNotification.Announcement("\(banner.title). \(banner.description)").post()
        }
    }
}

/// A banner under the First steps card or capsule, or in the card's place where
/// there isn't room for both. `platform-shells` / Notices keep their width beside First steps.
struct NoticeUnderGuide<Row: View, Notice: View>: View {
    /// Without one the row is left as it is, and a tall card scrolls.
    let hasNotice: Bool
    /// The HUD's top row, with or without First steps.
    @ViewBuilder let row: (_ showsGuide: Bool) -> Row
    @ViewBuilder let notice: Notice

    var body: some View {
        ViewThatFits(in: .vertical) {
            stack(showsGuide: true)
            stack(showsGuide: !hasNotice)
        }
    }

    private func stack(showsGuide: Bool) -> some View {
        VStack(spacing: 8) {
            row(showsGuide).fixedSize(horizontal: false, vertical: hasNotice)
            notice
        }
    }
}
