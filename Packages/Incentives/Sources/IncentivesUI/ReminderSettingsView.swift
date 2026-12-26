import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import IncentivesCore

/// Daily reminder time and the evening "streak saver" nudge.
public struct ReminderSettingsView: View {
    @Environment(IncentivesStore.self) private var store
    @State private var settings = ReminderSettings()
    @State private var loaded = false
    @State private var denied = false
    public init() {}

    public var body: some View {
        Form {
            Section {
                Toggle("Daily reminder", isOn: $settings.enabled)
                if settings.enabled {
                    DatePicker("Time", selection: timeBinding, displayedComponents: .hourAndMinute)
                    Toggle("Streak saver at 9:30 pm", isOn: $settings.streakSaver)
                }
            } footer: {
                Text(settings.enabled
                     ? "We skip the reminder on days you've already practised. The streak saver only fires if your streak is about to end."
                     : "A gentle nudge once a day helps the habit stick.")
            }
            if denied {
                Section {
                    Text("Notifications are turned off for this app. Turn them on in Settings to get reminders.")
                        .font(.subheadline)
                    #if canImport(UIKit)
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }
                    #endif
                }
            }
        }
        .navigationTitle("Reminders")
        .onAppear {
            if !loaded { settings = store.state.reminder; loaded = true }
        }
        .onChange(of: settings) { old, new in
            guard loaded else { return }
            if new.enabled && !old.enabled {
                Task {
                    #if canImport(UserNotifications)
                    let granted = await ReminderScheduler.requestAuthorization()
                    #else
                    let granted = false
                    #endif
                    denied = !granted
                    if granted { store.updateReminders(settings) } else { settings.enabled = false }
                }
            } else {
                store.updateReminders(new)
            }
        }
    }

    private var timeBinding: Binding<Date> {
        Binding {
            Calendar.current.date(from: DateComponents(hour: settings.hour, minute: settings.minute)) ?? Date()
        } set: { date in
            let c = Calendar.current.dateComponents([.hour, .minute], from: date)
            settings.hour = c.hour ?? 19
            settings.minute = c.minute ?? 0
        }
    }
}

#Preview {
    NavigationStack { ReminderSettingsView() }.environment(IncentivesStore.preview())
}
