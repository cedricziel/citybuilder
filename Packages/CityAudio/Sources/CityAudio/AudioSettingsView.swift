#if canImport(SwiftUI)
import CityUI
import SwiftUI

/// SwiftUI view that binds an `AudioSettings` model to user-facing sliders
/// and a mute toggle. Per spec `platform-shells` "Settings exposes audio
/// sliders". Embed in the platform Settings surface.
///
/// Lives in `CityAudio` rather than `CityUI` so the package boundary stays
/// clean — `CityAudio` already owns `AudioSettings`; rendering it doesn't
/// pull AVFoundation into `CityUI`.
@available(iOS 18, macOS 15, *)
public struct AudioSettingsView: View {
    @State private var musicVolume: Float
    @State private var sfxVolume: Float
    @State private var isMuted: Bool
    @State private var spatialEnabled: Bool
    private let settings: AudioSettings
    /// Fired when the user toggles spatial audio. App shells wire this to
    /// `AudioEngine.setSpatialEnabled` so the loop chain rebuilds live.
    /// Spec `audio-playback` "Spatial audio settings".
    private let onSpatialEnabledChange: ((Bool) -> Void)?
    public init(
        settings: AudioSettings,
        onSpatialEnabledChange: ((Bool) -> Void)? = nil
    ) {
        self.settings = settings
        self.onSpatialEnabledChange = onSpatialEnabledChange
        _musicVolume = State(initialValue: settings.musicVolume)
        _sfxVolume = State(initialValue: settings.sfxVolume)
        _isMuted = State(initialValue: settings.isMuted)
        _spatialEnabled = State(initialValue: settings.spatialAudioEnabled)
    }

    public var body: some View {
        Form {
            Section {
                Toggle(GameText.string("audio.muteAll"), isOn: $isMuted)
                    .onChange(of: isMuted) { _, newValue in
                        settings.isMuted = newValue
                    }
            }
            Section(GameText.string("audio.volume")) {
                valueControl(GameText.string("audio.music"), value: $musicVolume, range: 0 ... 1, step: 0.1, format: .percent)
                    .onChange(of: musicVolume) { _, newValue in
                        settings.musicVolume = newValue
                    }
                valueControl(GameText.string("audio.sfx"), value: $sfxVolume, range: 0 ... 1, step: 0.1, format: .percent)
                    .onChange(of: sfxVolume) { _, newValue in
                        settings.sfxVolume = newValue
                    }
            }
            Section(GameText.string("audio.spatial")) {
                Toggle(GameText.string("audio.spatial"), isOn: $spatialEnabled)
                    .onChange(of: spatialEnabled) { _, newValue in
                        settings.spatialAudioEnabled = newValue
                        onSpatialEnabledChange?(newValue)
                    }
            }
        }
    }

    /// A slider on iOS and Mac; a −/+ pair on Apple TV, which has no slider.
    @ViewBuilder
    private func valueControl(
        _ title: String,
        value: Binding<Float>,
        range: ClosedRange<Float>,
        step: Double,
        format: SteppedValue.Format
    ) -> some View {
        #if os(tvOS)
        SteppedValueControl(
            title,
            value: value,
            step: step,
            range: Double(range.lowerBound) ... Double(range.upperBound),
            format: format
        )
        #else
        LabeledContent(title) {
            Slider(value: value, in: range)
        }
        #endif
    }
}
#endif
