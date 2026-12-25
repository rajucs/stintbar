import SwiftUI
import WickmeterCore

struct TodayView: View {
    @ObservedObject var model: AppModel
    @State private var minutesToAdd = ""

    var body: some View {
        let blocks = model.todaysBlocks
        let record = model.todaysRecord
        VStack(alignment: .leading, spacing: 10) {
            header
            Card {
                TextField("What are you working on? e.g. Client A: homepage", text: $model.label)
                    .softField()
                controls
                addTime
            }
            Card(title: "Timeline") {
                timeline(blocks)
                sessionList(blocks)
            }
            if !record.projects.isEmpty {
                Card(title: "Projects today") { projects(record) }
            }
        }
    }

    private var header: some View {
        let level = model.countdown.level
        let color = Color(nsColor: MenuBarImage.color(level))
        return HStack(spacing: 16) {
            ZStack {
                Circle().stroke(Color.primary.opacity(0.08), lineWidth: 11)
                Circle()
                    .trim(from: 0, to: min(1, model.used / Double(model.config.limitMinutes)))
                    .stroke(AngularGradient(colors: [color.opacity(0.55), color], center: .center),
                            style: StrokeStyle(lineWidth: 11, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: color.opacity(0.5), radius: 5)
                    .animation(.easeInOut(duration: 0.6), value: model.used)
                VStack(spacing: 0) {
                    Text(model.countdown.text).font(.system(size: 26, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text(level == .over ? "over" : "left").font(.caption2).foregroundStyle(.secondary)
                }
            }
            .frame(width: 104, height: 104)
            VStack(alignment: .leading, spacing: 4) {
                Text(TimeText.duration(minutes: model.used))
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                Text("of \(TimeText.duration(minutes: Double(model.config.limitMinutes))) today")
                    .foregroundStyle(.secondary)
                Label(status.text, systemImage: status.icon).font(.caption).foregroundStyle(status.color)
            }
        }
        .padding(.horizontal, 4)
    }

    private var status: (text: String, icon: String, color: Color) {
        switch model.book.state {
        case .running: ("Running", "record.circle", Color(nsColor: Style.fresh))
        case .paused: ("Paused", "pause.circle", .secondary)
        case .stopped: ("Timer stopped", "stop.circle", .secondary)
        }
    }

    private var controls: some View {
        HStack {
            if model.book.isRunning {
                Button { model.pause() } label: { Label("Pause", systemImage: "pause.fill").frame(maxWidth: .infinity) }
            } else {
                Button { model.start() } label: { Label("Start", systemImage: "play.fill").frame(maxWidth: .infinity) }
                    .buttonStyle(SoftButtonStyle(prominent: true))
            }
            Button { model.stop() } label: { Label("Stop", systemImage: "stop.fill").frame(maxWidth: .infinity) }
                .disabled(model.book.state == .stopped)
        }
        .buttonStyle(SoftButtonStyle())
        .controlSize(.large)
    }

    private var addTime: some View {
        HStack {
            Text("Add time").font(.callout).foregroundStyle(.secondary).fixedSize()
            Spacer()
            Button("+15") { model.add(minutes: 15) }
            Button("+30") { model.add(minutes: 30) }
            TextField("min", text: $minutesToAdd)
                .softField()
                .frame(width: 56)
                .onSubmit(addTyped)
            Button("Add", action: addTyped).disabled(typed == nil)
        }
        .buttonStyle(SoftButtonStyle())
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

    /// The day as one bar, a coloured piece per project.
    private func timeline(_ blocks: [Block]) -> some View {
        let day = model.clock.interval(containing: model.now)
        let first = blocks.map(\.start).min() ?? model.now.addingTimeInterval(-3600)
        let start = max(day.start, first.addingTimeInterval(-900))
        let end = max(model.now, blocks.map(\.end).max() ?? model.now)
        let span = max(3600, end.timeIntervalSince(start))
        return VStack(spacing: 2) {
            GeometryReader { space in
                ZStack(alignment: .leading) {
                    Color.primary.opacity(0.08)
                    ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                        Rectangle()
                            .fill(Style.color(block.project))
                            .frame(width: max(2, space.size.width * block.end.timeIntervalSince(block.start) / span))
                            .offset(x: space.size.width * block.start.timeIntervalSince(start) / span)
                            .help("\(block.project): \(time(block.start))–\(time(block.end))")
                    }
                }
                .clipShape(Capsule())
            }
            .frame(height: 14)
            HStack {
                Text(time(start))
                Spacer()
                Text(time(start.addingTimeInterval(span)))
            }
            .font(.caption2).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func sessionList(_ blocks: [Block]) -> some View {
        if blocks.isEmpty {
            Text("Nothing yet. Press Start.").font(.callout).foregroundStyle(.secondary)
        } else {
            ScrollView {
                VStack(spacing: 4) {
                    ForEach(Array(blocks.reversed().enumerated()), id: \.offset) { _, block in
                        HStack(spacing: 6) {
                            Circle().fill(Style.color(block.project)).frame(width: 7, height: 7)
                            Text("\(time(block.start))–\(time(block.end))").monospacedDigit().fixedSize()
                            Text(block.label.isEmpty ? block.project : block.label)
                                .lineLimit(1).foregroundStyle(.secondary)
                            if block.automatic {
                                Image(systemName: "bolt.fill").font(.caption2).foregroundStyle(.secondary)
                                    .help("Tracked automatically")
                            }
                            Spacer()
                            Text(TimeText.duration(minutes: block.minutes)).monospacedDigit().fixedSize()
                        }
                        .font(.caption)
                    }
                }
            }
            .frame(height: CGFloat(min(blocks.count, 4)) * 19)
        }
        if let added = model.book.addedMinutes[model.clock.key(for: model.now)], added > 0 {
            Text("Added by hand: \(TimeText.duration(minutes: added))").font(.caption).foregroundStyle(.secondary)
        }
    }

    private func projects(_ record: DayRecord) -> some View {
        let rows = record.projects.sorted { ($1.value, $0.key) < ($0.value, $1.key) }
        let biggest = rows.first?.value ?? 1
        return VStack(spacing: 7) {
            ForEach(rows.prefix(5), id: \.key) { name, minutes in
                let budget = budget(of: name)
                HStack(alignment: .top, spacing: 4) {
                    ProjectBar(
                        name: name,
                        value: budget.map { "\(TimeText.duration(minutes: minutes)) / \(TimeText.duration(minutes: Double($0.minutes)))" }
                            ?? TimeText.duration(minutes: minutes),
                        fraction: minutes / Double(budget?.minutes ?? Int(biggest.rounded(.up))),
                        color: budget.map { minutes >= Double($0.minutes) ? Color(nsColor: Style.over) : Style.color(name) })
                    budgetMenu(budget?.name ?? name)
                }
            }
        }
    }

    private func budget(of project: String) -> (name: String, minutes: Int)? {
        model.settings.projectBudgets.first { $0.key.caseInsensitiveCompare(project) == .orderedSame }
            .map { ($0.key, $0.value) }
    }

    private func budgetMenu(_ project: String) -> some View {
        Menu {
            Section("Daily budget for \(project)") {
                ForEach([30, 60, 90, 120, 180, 240, 360], id: \.self) { minutes in
                    Button(TimeText.duration(minutes: Double(minutes))) { model.setBudget(minutes, for: project) }
                }
                Button("No budget") { model.setBudget(nil, for: project) }
            }
            if model.settings.projectBudgets[project] != nil {
                Button(model.settings.pinnedProject == project ? "Show the whole day in the menu bar"
                                                               : "Show in the menu bar") {
                    model.settings.pinnedProject = model.settings.pinnedProject == project ? "" : project
                }
            }
        } label: {
            Image(systemName: model.settings.pinnedProject == project ? "pin.fill" : "ellipsis.circle")
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Budget and menu bar")
    }

    private func time(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }
}
