import SwiftUI

public struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var voiceEnabled: Bool
    @State private var countdownEnabled: Bool
    @State private var hapticEnabled: Bool
    @State private var highContrast: Bool
    @State private var useVitalsBand: Bool
    @State private var showEtaChips: Bool
    @State private var showEtaEndInBand: Bool

    let onApply: (_ highContrast: Bool) -> Void

    public init(onApply: @escaping (_ highContrast: Bool) -> Void) {
        let settings = DatabaseManager.shared.getUserSettings()
        _voiceEnabled = State(initialValue: settings.voiceEnabled)
        _countdownEnabled = State(initialValue: settings.countdownEnabled)
        _hapticEnabled = State(initialValue: settings.hapticEnabled)
        _highContrast = State(initialValue: settings.theme == "high_contrast")
        _useVitalsBand = State(initialValue: settings.useVitalsBand)
        _showEtaChips = State(initialValue: settings.showEtaChips)
        _showEtaEndInBand = State(initialValue: settings.showEtaEndInBand)
        self.onApply = onApply
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section("Audio & Haptics") {
                    Toggle("Voice Cues", isOn: $voiceEnabled)
                    Toggle("3-2-1 Countdown Beeps", isOn: $countdownEnabled)
                    Toggle("Haptics", isOn: $hapticEnabled)
                }
                Section("Display") {
                    Toggle("Always-On High Contrast", isOn: $highContrast)
                    Toggle("Vitals Band Header (Default)", isOn: $useVitalsBand)
                    Toggle("Show ETA Chips", isOn: $showEtaChips)
                    Toggle("Show ETA End in Band", isOn: $showEtaEndInBand)
                }
                Section(footer: Text("Settings are saved on device.")) {
                    Button(action: apply) {
                        Text("Save Settings")
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") { apply() }
                        .bold()
                }
            }
        }
    }

    private func apply() {
        let theme = highContrast ? "high_contrast" : "system"
        let saved = DatabaseManager.shared.saveUserSettings(
            UserSettings(voiceEnabled: voiceEnabled,
                         countdownEnabled: countdownEnabled,
                         hapticEnabled: hapticEnabled,
                         theme: theme,
                         useVitalsBand: useVitalsBand,
                         showEtaChips: showEtaChips,
                         showEtaEndInBand: showEtaEndInBand)
        )
        if saved { onApply(highContrast) }
        dismiss()
    }
}
