import SwiftUI
import WickmeterCore

/// Shown inside the popover in place of the main screen.
struct SettingsView: View {
    @ObservedObject var model: AppModel
    let done: () -> Void
    @State private var reminders: String
    @State private var filter: String

    init(model: AppModel, done: @escaping () -> Void) {
        self.model = model
        self.done = done
        _reminders = State(initialValue: model.settings.customReminderMinutes.map(String.init).joined(separator: ", "))
        _filter = State(initialValue: model.settings.projectFilter)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Stepper(value: $model.settings.limitMinutes, in: 15...1440, step: 15) {
                Text("Daily limit: \(TimeText.duration(minutes: Double(model.settings.limitMinutes)))")
            }
            Text("Remind at (minutes)")
            TextField(automaticReminders, text: $reminders)
                .textFieldStyle(.roundedBorder)
                .onSubmit(commit)
            Picker("After the limit, every", selection: $model.settings.overtimeEveryMinutes) {
                Text("Never").tag(0)
                ForEach([15, 30, 60], id: \.self) { Text("\($0) min").tag($0) }
            }
            soundPicker("Reminder sound", $model.settings.reminderSound)
            soundPicker("Time is up sound", $model.settings.limitSound)
            Picker("New day starts at", selection: $model.settings.dayStartHour) {
                ForEach(0..<7, id: \.self) { Text(String(format: "%02d:00", $0)).tag($0) }
            }
            Picker("Theme", selection: $model.settings.theme) {
                ForEach(Settings.Theme.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
            }
            Toggle("Launch at login", isOn: Binding(
                get: { model.launchesAtLogin }, set: { model.setLaunchAtLogin($0) }))
            if let error = model.loginError {
                Text(error).font(.caption).foregroundStyle(.orange)
            }

            Divider()
            Text("Automatic tracking").font(.headline)
            Toggle("Claude Code", isOn: $model.settings.trackClaudeCode)
            Text("Reads only the timestamps of the session logs, never the conversation.")
                .font(.caption).foregroundStyle(.secondary)
            if model.settings.trackClaudeCode {
                TextField("Only projects containing… (empty = all)", text: $filter)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(commit)
            }

            Divider()
            HStack {
                Button("Notification settings…") { model.notifier.openSettings() }
                Spacer()
                Button("Done") {
                    commit()
                    done()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .onDisappear(perform: commit)
    }

    /// Choosing a system sound plays it once.
    private func soundPicker(_ title: String, _ selection: Binding<String>) -> some View {
        Picker(title, selection: selection) {
            Text(Settings.defaultSound).tag(Settings.defaultSound)
            Text(Settings.noSound).tag(Settings.noSound)
            Divider()
            ForEach(Notifier.systemSounds, id: \.self) { Text($0).tag($0) }
        }
        .onChange(of: selection.wrappedValue) { model.notifier.play($0) }
    }

    private var automaticReminders: String {
        var automatic = model.settings
        automatic.customReminderMinutes = []
        return "Automatic: " + automatic.reminderMinutes.map(String.init).joined(separator: ", ")
    }

    /// Text fields apply on Return or when leaving, not on every key.
    private func commit() {
        model.settings.customReminderMinutes = Settings.parseReminders(reminders)
        model.settings.projectFilter = filter.trimmingCharacters(in: .whitespaces)
    }
}
