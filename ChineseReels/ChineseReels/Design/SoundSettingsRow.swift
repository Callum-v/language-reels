//
//  SoundSettingsRow.swift
//  ChineseReels
//
//  Drop into any settings Form:
//
//      Form {
//          SoundSettingsRow()
//      }
//

import SwiftUI

struct SoundSettingsRow: View {
    @AppStorage(SoundHaptics.soundsEnabledKey) private var soundsEnabled = true
    @AppStorage(SoundHaptics.hapticsEnabledKey) private var hapticsEnabled = true

    var body: some View {
        Section {
            Toggle(isOn: $soundsEnabled) {
                Label("Sound Effects", systemImage: "speaker.wave.2.fill")
            }
            .onChange(of: soundsEnabled) { _, isOn in
                if isOn { SoundHaptics.shared.sound(.tap) }
            }

            Toggle(isOn: $hapticsEnabled) {
                Label("Haptics", systemImage: "iphone.radiowaves.left.and.right")
            }
            .onChange(of: hapticsEnabled) { _, isOn in
                if isOn { SoundHaptics.shared.haptic(.tap) }
            }
        } header: {
            Text("Feedback")
        } footer: {
            Text("Subtle sounds and vibrations when you flip cards, answer, and save words.")
        }
    }
}

#Preview {
    Form { SoundSettingsRow() }
}
