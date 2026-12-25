import SwiftUI

struct PopoverView: View {
    enum Tab: String, CaseIterable { case today = "Today", stats = "Stats", settings = "Settings" }

    @ObservedObject var model: AppModel
    @ObservedObject private var notifier: Notifier
    @State private var tab: Tab

    init(model: AppModel, tab: Tab = .today) {
        self.model = model
        notifier = model.notifier
        _tab = State(initialValue: tab)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("", selection: $tab) {
                ForEach(Tab.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            switch tab {
            case .today: TodayView(model: model)
            case .stats: StatsView(model: model)
            case .settings: SettingsView(model: model) { tab = .today }
            }

            footer
        }
        .padding(12)
        .frame(width: 340)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 6) {
            if notifier.denied {
                Button { notifier.openSettings() } label: {
                    Label("Notifications are off. Click to turn them on.", systemImage: "bell.slash")
                }
                .buttonStyle(.link)
                .font(.caption)
            }
            if let error = model.saveError {
                Text(error).font(.caption).foregroundStyle(.red)
            }
            HStack {
                Spacer()
                Button("Quit Wickmeter") {
                    model.save()
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.plain)
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
    }
}
