import AppKit
import ServiceManagement
import CoreGraphics
import StintbarCore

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
    /// Timestamps from the Claude Code logs of the last 7 days (empty when tracking is off).
    @Published private(set) var logEvents: [Date] = []
    @Published private(set) var loginError: String?

    var config: ReminderConfig { settings.reminderConfig }
    var clock: DayClock { DayClock(startHour: settings.dayStartHour) }
    let notifier = Notifier()
    private let store: TimebookStore
    private var timer: Timer?
    private var lastSave = Date.distantPast
    private let logs = ClaudeCodeLogs()
    private var lastScan = Date.distantPast
    private var scanning = false
    /// Reminders wait for the first scan, so they are not based on half the day.
    private var logsReady = false

    init() {
        // STINTBAR_DATA_DIR keeps a trial run away from the real data.
        let directory = ProcessInfo.processInfo.environment["STINTBAR_DATA_DIR"].map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("Stintbar")
        store = TimebookStore(directory: directory)
        book = store.load()
        settings = store.loadSettings()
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

    var used: Double { book.usedMinutes(on: now, now: now, clock: clock, logEvents: logEvents) }
    var countdown: Countdown { Countdown(usedMinutes: used, limitMinutes: config.limitMinutes) }
    /// Timer and log blocks of today, oldest first.
    var todaysBlocks: [Session] {
        let auto = Timebook.logBlocks(logEvents, on: now, now: now, clock: clock)
            .filter { $0.duration >= 60 }  // a lone message is not worth a row
            .map { Session(start: $0.start, end: $0.end, label: "Auto") }
        return (book.blocks(on: now, now: now, clock: clock) + auto).sorted { $0.start < $1.start }
    }

    var dot: Dot {
        guard book.isRunning else { return .hidden }
        return Int(now.timeIntervalSinceReferenceDate) % 2 == 0 ? .bright : .faint
    }

    /// Hours per day, oldest first, today last.
    var week: [(day: Date, hours: Double)] {
        (0..<7).reversed().map { back in
            let day = clock.calendar.date(byAdding: .day, value: -back, to: now)!
            return (day, book.usedMinutes(on: day, now: now, clock: clock, logEvents: logEvents) / 60)
        }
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
    }

    private func tick() {
        now = Date()
        let anyInput = CGEventType(rawValue: ~0)!  // kCGAnyInputEventType: only the idle time, no events
        let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
        var next = book
        let paused = next.checkActivity(now: now, idleSeconds: idle)
        if next != book { book = next }
        if paused { notifier.send(title: "Stintbar paused", body: "No activity for 30 minutes.") }
        let reminded = remind()
        // While running, the last activity is written every 30 s, so a crash or quit loses little.
        if now.timeIntervalSince(lastScan) >= 30 { scan() }
        if notifier.denied { notifier.refresh() }
        if paused || reminded || (book.isRunning && now.timeIntervalSince(lastSave) >= 30) { save() }
    }

    @discardableResult
    private func remind() -> Bool {
        guard logsReady else { return false }
        var next = book
        let due = next.takeReminder(now: now, config: config, clock: clock, logEvents: logEvents)
        if next != book { book = next }
        guard due != nil else { return false }
        notifier.send(
            title: used >= Double(config.limitMinutes) ? "Stintbar: time is up" : "Stintbar",
            body: TimeText.summary(usedMinutes: used, limitMinutes: config.limitMinutes))
        return true
    }

    // MARK: Claude Code logs

    private func scan() {
        guard settings.trackClaudeCode, !scanning else { return }
        scanning = true
        lastScan = Date()
        let asked = settings
        let clock = clock
        let firstDay = clock.calendar.date(byAdding: .day, value: -6, to: now)!
        let since = clock.interval(containing: firstDay).start
        Task {
            let events = await logs.events(since: since, projectFilter: asked.projectFilter)
            let thin = Timebook.thinned(events, clock: clock)
            scanning = false
            // The settings may have changed while reading: then read again.
            guard settings.trackClaudeCode, settings.projectFilter == asked.projectFilter,
                  settings.dayStartHour == asked.dayStartHour
            else { return scan() }
            logEvents = thin
            logsReady = true
            if remind() { save() }
        }
    }

    // MARK: Settings

    private func apply(changedFrom old: Settings) {
        do { try store.save(settings) } catch { saveError = "Could not save: \(error.localizedDescription)" }
        if settings.theme != old.theme { applyTheme() }
        if settings.trackClaudeCode != old.trackClaudeCode || settings.projectFilter != old.projectFilter
            || settings.dayStartHour != old.dayStartHour {
            logEvents = []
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
                ? "Allow Stintbar in System Settings › General › Login Items." : nil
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
