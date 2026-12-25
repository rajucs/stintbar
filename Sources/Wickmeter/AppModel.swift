import AppKit
import ServiceManagement
import CoreGraphics
import WickmeterCore

@MainActor
final class AppModel: ObservableObject {
    enum Dot { case hidden, bright, faint }

    @Published private(set) var book: Timebook
    @Published private(set) var now = Date()
    @Published private(set) var saveError: String?
    @Published var label = "" {
        didSet {
            guard label != oldValue else { return }
            book.rename(label)
        }
    }

    @Published var settings: Settings {
        didSet {
            guard settings != oldValue else { return }
            apply(changedFrom: oldValue)
        }
    }
    /// Timestamps from the Claude Code logs of the last weeks (empty when tracking is off).
    @Published private(set) var logSnapshot = LogSnapshot()
    @Published private(set) var history: History
    @Published private(set) var loginError: String?

    var config: ReminderConfig { settings.reminderConfig }
    var clock: DayClock { DayClock(startHour: settings.dayStartHour) }
    let notifier = Notifier()
    private let store: TimebookStore
    private var timer: Timer?
    private var lastSave = Date.distantPast
    private let logs = ClaudeCodeLogs()
    private var lastScan = Date.distantPast
    private var lastHistory = Date.distantPast
    /// Claude Code keeps about a month of logs; reading that far fills the month view at the first start.
    private let scanDays = 35
    private var scanning = false
    /// Reminders wait for the first scan, so they are not based on half the day.
    private var logsReady = false

    init() {
        // WICKMETER_DATA_DIR keeps a trial run away from the real data.
        let directory = ProcessInfo.processInfo.environment["WICKMETER_DATA_DIR"].map { URL(fileURLWithPath: $0) }
            ?? TimebookStore.dataDirectory(
                in: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0])
        store = TimebookStore(directory: directory)
        book = store.load()
        settings = store.loadSettings()
        history = store.loadHistory()
        switch book.state {
        case let .running(_, _, saved), let .paused(saved): label = saved
        case .stopped: break
        }
        logsReady = !settings.trackClaudeCode
        applyTheme()
        tick()
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)  // keeps ticking while the popover is being used
        self.timer = timer
    }

    // MARK: What the views show

    var used: Double { book.usedMinutes(on: now, now: now, clock: clock, logEvents: logSnapshot.all) }
    var countdown: Countdown { Countdown(usedMinutes: used, limitMinutes: config.limitMinutes) }

    var todaysBlocks: [Block] {
        book.allBlocks(on: now, now: now, clock: clock, logs: logSnapshot)
            .filter { $0.minutes >= 1 }  // a lone message is not worth a row
    }

    var todaysRecord: DayRecord { book.record(on: now, now: now, clock: clock, logs: logSnapshot) }

    /// Minutes of one project today, whatever the capitals.
    func minutes(of project: String, in record: DayRecord) -> Double {
        record.projects.first { $0.key.caseInsensitiveCompare(project) == .orderedSame }?.value ?? 0
    }

    /// What the menu bar counts down: the pinned project if it has a budget, else the whole day.
    var menuBar: (countdown: Countdown, name: String) {
        let pinned = settings.pinnedProject
        guard let budget = settings.projectBudgets[pinned] else { return (countdown, "") }
        let used = minutes(of: pinned, in: todaysRecord)
        return (Countdown(usedMinutes: used, limitMinutes: budget), String(pinned.prefix(10)))
    }

    var dot: Dot {
        guard book.isRunning else { return .hidden }
        return Int(now.timeIntervalSinceReferenceDate) % 2 == 0 ? .bright : .faint
    }

    /// Hours per day, oldest first, today last.
    var week: [(day: Date, hours: Double)] {
        (0..<7).reversed().map { back in
            let day = clock.calendar.date(byAdding: .day, value: -back, to: now)!
            let minutes = back == 0 ? used : history.days[clock.key(for: day)]?.total ?? 0
            return (day, minutes / 60)
        }
    }

    func setBudget(_ minutes: Int?, for project: String) {
        settings.projectBudgets[project] = minutes
        if minutes == nil && settings.pinnedProject == project { settings.pinnedProject = "" }
    }

    // MARK: Actions

    func start() { change { $0.start(label: label, at: now) } }
    func pause() { change { $0.pause(at: now) } }

    func stop() {
        change { $0.stop(at: now) }
        label = ""
    }

    func add(minutes: Double) { change { $0.add(minutes: minutes, at: now, clock: clock) } }

    private func change(_ action: (inout Timebook) -> Void) {
        now = Date()
        action(&book)
        remind()
        save()
        updateHistory()
    }

    private func tick() {
        now = Date()
        let anyInput = CGEventType(rawValue: ~0)!  // kCGAnyInputEventType: only the idle time, no events
        let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
        var next = book
        let paused = next.checkActivity(now: now, idleSeconds: idle)
        if next != book { book = next }
        if paused {
            notifier.send(title: "Wickmeter paused", body: "No activity for 30 minutes.", sound: settings.reminderSound)
        }
        let reminded = remind()
        // While running, the last activity is written every 30 s, so a crash or quit loses little.
        if now.timeIntervalSince(lastScan) >= 30 { scan() }
        if notifier.denied { notifier.refresh() }
        if now.timeIntervalSince(lastHistory) >= 30 {
            updateHistory()
            alertProjects()
        }
        if paused || reminded || (book.isRunning && now.timeIntervalSince(lastSave) >= 30) { save() }
    }

    @discardableResult
    private func remind() -> Bool {
        guard logsReady else { return false }
        var next = book
        let due = next.takeReminder(now: now, config: config, clock: clock, logEvents: logSnapshot.all)
        if next != book { book = next }
        guard due != nil else { return false }
        let over = used >= Double(config.limitMinutes)
        notifier.send(
            title: over ? "Wickmeter: time is up" : "Wickmeter",
            body: TimeText.summary(usedMinutes: used, limitMinutes: config.limitMinutes),
            sound: over ? settings.limitSound : settings.reminderSound)
        return true
    }

    private func alertProjects() {
        guard logsReady, !settings.projectBudgets.isEmpty else { return }
        let record = todaysRecord
        let over = settings.projectBudgets.filter { minutes(of: $0.key, in: record) >= Double($0.value) }
        for project in book.takeProjectAlerts(over.keys.sorted(), now: now, clock: clock) {
            notifier.send(
                title: "Wickmeter: \(project) budget used",
                body: TimeText.summary(
                    usedMinutes: minutes(of: project, in: record),
                    limitMinutes: settings.projectBudgets[project] ?? 0),
                sound: settings.limitSound)
            save()
        }
    }

    private func updateHistory() {
        guard logsReady else { return }
        lastHistory = now
        var next = history
        for back in 0..<scanDays {
            let day = clock.calendar.date(byAdding: .day, value: -back, to: now)!
            next.set(book.record(on: day, now: now, clock: clock, logs: logSnapshot),
                     for: clock.key(for: day), recent: back < 7)
        }
        guard next != history else { return }
        history = next
        do { try store.save(history) } catch { saveError = "Could not save: \(error.localizedDescription)" }
    }

    // MARK: Claude Code logs

    private func scan() {
        guard settings.trackClaudeCode, !scanning else { return }
        scanning = true
        lastScan = Date()
        let asked = settings
        let clock = clock
        let firstDay = clock.calendar.date(byAdding: .day, value: 1 - scanDays, to: now)!
        let since = clock.interval(containing: firstDay).start
        Task {
            let folders = await logs.events(since: since, projectFilter: asked.projectFilter)
            let snapshot = await Task.detached { LogSnapshot(folders: folders, clock: clock) }.value
            scanning = false
            // The settings may have changed while reading: then read again.
            guard settings.trackClaudeCode, settings.projectFilter == asked.projectFilter,
                  settings.dayStartHour == asked.dayStartHour
            else { return scan() }
            logSnapshot = snapshot
            logsReady = true
            if remind() { save() }
            updateHistory()
            alertProjects()
        }
    }

    // MARK: Settings

    private func apply(changedFrom old: Settings) {
        do { try store.save(settings) } catch { saveError = "Could not save: \(error.localizedDescription)" }
        if settings.theme != old.theme { applyTheme() }
        if settings.trackClaudeCode != old.trackClaudeCode || settings.projectFilter != old.projectFilter
            || settings.dayStartHour != old.dayStartHour {
            logSnapshot = LogSnapshot()
            logsReady = !settings.trackClaudeCode
            scan()
        }
    }

    private func applyTheme() {
        NSApplication.shared.appearance = switch settings.theme {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }

    var launchesAtLogin: Bool { SMAppService.mainApp.status == .enabled }

    func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = SMAppService.mainApp.status == .requiresApproval
                ? "Allow Wickmeter in System Settings › General › Login Items." : nil
        } catch {
            loginError = error.localizedDescription
        }
        objectWillChange.send()
    }

    func save() {
        do {
            try store.save(book)
            lastSave = now
            saveError = nil
        } catch {
            saveError = "Could not save: \(error.localizedDescription)"
        }
    }
}
