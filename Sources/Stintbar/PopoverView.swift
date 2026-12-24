import Charts
import SwiftUI
import StintbarCore

struct PopoverView: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var notifier: Notifier
    @State private var minutesToAdd = ""
    @State private var showingSettings = false

    init(model: AppModel) {
        self.model = model
        notifier = model.notifier
    }

    var body: some View {
        Group {
            if showingSettings {
                SettingsView(model: model) { showingSettings = false }
            } else {
                main
            }
        }
        .padding(14)
        .frame(width: 330)
    }

    private var main: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            TextField("Label, e.g. Client A: homepage", text: $model.label)
                .textFieldStyle(.roundedBorder)
            controls
            addTime
            Divider()
            blocks
            Divider()
            weekChart
            Divider()
            footer
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().stroke(Color.secondary.opacity(0.2), lineWidth: 9)
                Circle()
                    .trim(from: 0, to: min(1, model.used / Double(model.config.limitMinutes)))
                    .stroke(Color(nsColor: MenuBarImage.color(model.countdown.level)),
                            style: StrokeStyle(lineWidth: 9, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text(model.countdown.text).font(.title2.monospacedDigit().weight(.semibold))
            }
            .frame(width: 92, height: 92)
            VStack(alignment: .leading, spacing: 4) {
                Text("Done \(TimeText.duration(minutes: model.used))")
                Text("Limit \(TimeText.duration(minutes: Double(model.config.limitMinutes)))")
                    .foregroundStyle(.secondary)
                Text(status).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var status: String {
        switch model.book.state {
        case .running: "Running"
        case .paused: "Paused"
        case .stopped: "Stopped"
        }
    }

    private var controls: some View {
        HStack {
            Button { model.start() } label: { Label("Start", systemImage: "play.fill") }
                .disabled(model.book.isRunning)
            Button { model.pause() } label: { Label("Pause", systemImage: "pause.fill") }
                .disabled(!model.book.isRunning)
            Button { model.stop() } label: { Label("Stop", systemImage: "stop.fill") }
                .disabled(model.book.state == .stopped)
        }
    }

    private var addTime: some View {
        HStack {
            Text("Add time").fixedSize()
            Button("+15") { model.add(minutes: 15) }
            Button("+30") { model.add(minutes: 30) }
            TextField("min", text: $minutesToAdd)
                .textFieldStyle(.roundedBorder)
                .frame(width: 52)
                .onSubmit(addTyped)
            Button("Add", action: addTyped).disabled(typed == nil)
        }
    }

    /// Negative numbers correct a mistake.
    private var typed: Double? {
        guard let value = Int(minutesToAdd.trimmingCharacters(in: .whitespaces)),
              value != 0, abs(value) <= 1440 else { return nil }
        return Double(value)
    }

    private func addTyped() {
        guard let minutes = typed else { return }
        model.add(minutes: minutes)
        minutesToAdd = ""
    }

    private var blocks: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Today").font(.headline)
            if model.todaysBlocks.isEmpty {
                Text("No blocks yet").foregroundStyle(.secondary)
            } else {
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(Array(model.todaysBlocks.enumerated().reversed()), id: \.offset) { _, block in
                            HStack {
                                Text("\(time(block.start))–\(time(block.end))").monospacedDigit().fixedSize()
                                Text(block.label).lineLimit(1).foregroundStyle(.secondary)
                                Spacer()
                                Text(TimeText.duration(minutes: block.end.timeIntervalSince(block.start) / 60)).fixedSize()
                            }
                            .font(.callout)
                        }
                    }
                }
                .frame(height: CGFloat(min(model.todaysBlocks.count, 5)) * 21)
            }
            if model.settings.trackClaudeCode {
                Text("Overlapping time is counted once.").font(.caption).foregroundStyle(.secondary)
            }
            if let added = model.book.addedMinutes[model.clock.key(for: model.now)], added > 0 {
                Text("Added by hand: \(TimeText.duration(minutes: added))")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func time(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }

    private var weekChart: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Last 7 days").font(.headline)
            Chart(model.week, id: \.day) { entry in
                BarMark(x: .value("Day", entry.day, unit: .day), y: .value("Hours", entry.hours))
                RuleMark(y: .value("Limit", Double(model.config.limitMinutes) / 60))
                    .foregroundStyle(.secondary)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) { _ in
                    AxisValueLabel(format: .dateTime.weekday(.narrow), centered: true)
                }
            }
            .frame(height: 90)
        }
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
                Button { showingSettings = true } label: { Label("Settings", systemImage: "gearshape") }
                Spacer()
                Button("Quit Stintbar") {
                    model.save()
                    NSApplication.shared.terminate(nil)
                }
            }
        }
    }
}
