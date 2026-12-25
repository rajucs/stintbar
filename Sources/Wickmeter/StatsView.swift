import Charts
import SwiftUI
import WickmeterCore

struct StatsView: View {
    @ObservedObject var model: AppModel
    var body: some View {
        let calendar = model.clock.calendar
        let today = model.clock.interval(containing: model.now).start
        let month = calendar.dateInterval(of: .month, for: today)!.start
        let prefix = String(model.clock.key(for: month.addingTimeInterval(12 * 3600)).prefix(7))
        let stats = MonthStats(month: prefix, history: model.history, limitMinutes: model.config.limitMinutes)

        VStack(alignment: .leading, spacing: 10) {
            Text(month.formatted(.dateTime.month(.wide).year())).font(.headline).frame(maxWidth: .infinity)
            HStack(spacing: 8) {
                number("Total", TimeText.duration(minutes: stats.total))
                number("Per active day", TimeText.duration(minutes: stats.averagePerActiveDay))
                number("Over limit", "\(stats.daysOverLimit) of \(stats.activeDays) days")
            }
            Card { heatmap(month, prefix: prefix) }
            Card(title: "Last 7 days") { weekChart }
            if !stats.projects.isEmpty {
                Card(title: "Projects this month") {
                    VStack(spacing: 7) {
                        ForEach(stats.projects.prefix(6), id: \.name) { project in
                            ProjectBar(name: project.name, value: TimeText.duration(minutes: project.minutes),
                                       fraction: project.minutes / (stats.projects.first?.minutes ?? 1))
                        }
                    }
                }
            }
        }
    }

    private func number(_ title: String, _ value: String) -> some View {
        Card {
            Text(value).font(.system(.callout, design: .rounded).weight(.semibold)).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(title).font(.caption2).foregroundStyle(.secondary)
        }
    }

    /// A calendar: the greener, the more hours; a red edge marks a day over the limit.
    private func heatmap(_ month: Date, prefix: String) -> some View {
        let calendar = model.clock.calendar
        let count = calendar.range(of: .day, in: .month, for: month)!.count
        let blanks = (calendar.component(.weekday, from: month) - calendar.firstWeekday + 7) % 7
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let weekdays = (0..<7).map { symbols[($0 + calendar.firstWeekday - 1) % 7] }
        let limit = Double(model.config.limitMinutes)
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
            ForEach(0..<7, id: \.self) { Text(weekdays[$0]).font(.caption2).foregroundStyle(.secondary) }
            ForEach(0..<(blanks + count), id: \.self) { cell in
                if cell < blanks {
                    Color.clear.frame(height: 24)
                } else {
                    let day = cell - blanks + 1
                    let key = "\(prefix)-\(day < 10 ? "0" : "")\(day)"
                    let minutes = model.history.days[key]?.total ?? 0
                    Text("\(day)")
                        .font(.caption2)
                        .frame(maxWidth: .infinity)
                        .frame(height: 24)
                        .background(
                            minutes > 0 ? Color(nsColor: Style.low).opacity(0.2 + 0.7 * min(1, minutes / limit))
                                        : Color.primary.opacity(0.06),
                            in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(Color(nsColor: Style.over), lineWidth: minutes > limit ? 1.5 : 0))
                        .help("\(key): \(TimeText.duration(minutes: minutes))")
                }
            }
        }
    }

    private var weekChart: some View {
        Chart(model.week, id: \.day) { entry in
            BarMark(x: .value("Day", entry.day, unit: .day), y: .value("Hours", entry.hours))
                .foregroundStyle(Style.flameGradient)
                .cornerRadius(5)
            RuleMark(y: .value("Limit", Double(model.config.limitMinutes) / 60))
                .foregroundStyle(Color.primary.opacity(0.4))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .day)) { _ in
                AxisValueLabel(format: .dateTime.weekday(.narrow), centered: true)
            }
        }
        .frame(height: 70)
    }
}
