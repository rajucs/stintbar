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
        VStack(alignment: .leading, spacing: 8) {
            Card(title: "Daily budget") {
                HStack {
                    stepButton("minus", "Less time", -15)
                    Spacer()
                    Text(TimeText.duration(minutes: Double(model.settings.limitMinutes)))
                        .font(.title2.weight(.semibold)).monospacedDigit()
                    Spacer()
                    stepButton("plus", "More time", 15)
                }
                row("New day starts at") {
                    menu("New day starts at", $model.settings.dayStartHour) {
                        ForEach(0..<7, id: \.self) { Text(String(format: "%02d:00", $0)).tag($0) }
                    }
                }
            }

            Card(title: "Reminders") {
                Text("Remind at (minutes)")
                TextField(automaticReminders, text: $reminders)
                    .softField()
                    .labelsHidden()
                    .onSubmit(commit)
                row("After the limit, every") {
                    menu("After the limit, every", $model.settings.overtimeEveryMinutes) {
                        Text("Never").tag(0)
                        ForEach([15, 30, 60], id: \.self) { Text("\($0) min").tag($0) }
                    }
                }
                row("Reminder sound") { soundPicker("Reminder sound", $model.settings.reminderSound) }
                row("Time is up sound") { soundPicker("Time is up sound", $model.settings.limitSound) }
                Button("Notification settings…") { model.notifier.openSettings() }
                    .buttonStyle(.link)
                    .font(.caption)
            }

            Card(title: "General") {
                row("Theme") {
                    Picker("Theme", selection: $model.settings.theme) {
                        ForEach(Settings.Theme.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
                }
                row("Launch at login") {
                    switchToggle("Launch at login", Binding(
                        get: { model.launchesAtLogin }, set: { model.setLaunchAtLogin($0) }))
                }
                if let error = model.loginError {
                    Text(error).font(.caption).foregroundStyle(.orange)
                }
            }

            Card(title: "Automatic tracking") {
                row("Claude Code") { switchToggle("Claude Code", $model.settings.trackClaudeCode) }
                Text("Reads only the timestamps of the session logs, never the conversation.")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if model.settings.trackClaudeCode {
                    TextField("Only projects containing… (empty = all)", text: $filter)
                        .softField()
                        .onSubmit(commit)
                }
            }

            Button {
                commit()
                done()
            } label: {
                Text("Done").frame(maxWidth: .infinity)
            }
            .buttonStyle(SoftButtonStyle(prominent: true))
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
        }
        .onDisappear(perform: commit)
    }

    /// Name on the left, its control at the right edge.
    private func row(_ title: String, @ViewBuilder control: () -> some View) -> some View {
        HStack {
            Text(title)
            Spacer()
            control()
        }
        .frame(minHeight: 22)
    }

    private func stepButton(_ symbol: String, _ name: String, _ minutes: Int) -> some View {
        Button {
            model.settings.limitMinutes = min(1440, max(15, model.settings.limitMinutes + minutes))
        } label: {
            Image(systemName: symbol).frame(width: 28, height: 18)
        }
        .buttonStyle(SoftButtonStyle())
        .accessibilityLabel(name)
    }

    private func menu<Value: Hashable>(
        _ title: String, _ selection: Binding<Value>, @ViewBuilder options: () -> some View
    ) -> some View {
        Picker(title, selection: selection, content: options)
            .labelsHidden()
            .fixedSize()
    }

    private func switchToggle(_ title: String, _ isOn: Binding<Bool>) -> some View {
        Toggle(title, isOn: isOn)
            .toggleStyle(.switch)
            .controlSize(.mini)
            .labelsHidden()
    }

    /// Choosing a system sound plays it once.
    private func soundPicker(_ title: String, _ selection: Binding<String>) -> some View {
        menu(title, selection) {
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
