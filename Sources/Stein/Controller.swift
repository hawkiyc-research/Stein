import AppKit
import SwiftUI
import OSLog
import SteinCore
import SteinBridge

enum Screen: Equatable {
    case home, loading, picker, paused, checking, selection, reminder, progress, current, error, idle
    var size: CGSize {
        switch self {
        case .picker: return CGSize(width: 770, height: 645)
        case .selection: return CGSize(width: 740, height: 545)
        case .progress: return CGSize(width: 740, height: 576)
        case .home: return CGSize(width: 710, height: 552)
        case .paused: return CGSize(width: 560, height: 333)
        case .reminder: return CGSize(width: 550, height: 305)
        case .error: return CGSize(width: 620, height: 400)
        default: return CGSize(width: 560, height: 290)
        }
    }
}

@MainActor final class Controller: NSObject, NSApplicationDelegate, NSWindowDelegate, ObservableObject {
    @Published var screen = Screen.idle
    @Published var installed: [Item] = []
    @Published var checked = Set<String>()
    @Published var available: [Update] = []
    @Published var manualIDs = Set<String>()
    @Published var authorizationIDs = Set<String>()
    var monitorRows: [ProductRow] { ProductRow.rows(installed) }
    var updateRows: [ProductRow] { ProductRow.rows(installed,updates:available) }
    var selectable: Set<String> { Set(updateRows.map(\.id)).subtracting(manualIDs) }
    private var handingOff = false
    @Published var batch = BatchResult()
    @Published var warning = ""
    let permissions: PermissionMonitor
    @Published var reminder = Reminder.day
    @Published var updating = false
    @Published var pendingAuthorization: String?
    var authorizationWindows = AuthorizationWindows()
    @Published var preferences = Preferences()
    private var candidates: [Update] = []
    private let store: PreferenceFile
    private(set) var main: NSWindow?
    var prompts: [PromptWindow] = []
    private var timer: Timer?
    var nextBackgroundCheck: Date? { timer?.isValid == true ? timer?.fireDate : nil }
    private let menuDefaults: UserDefaults
    private(set) var checks: CheckSchedule
    @Published private(set) var usesChinese = Language.isChinese
    private var sleeping = false
    private var suspendedCheck: CheckedContinuation<Void, Never>?
    private var inFlight = false
    private var manual = false
    private var abortView = false
    private var loadingError = false
    private let log = Logger(subsystem:"app.stein.Stein",category:"Background")
    private var pendingPicker = false
    private var loadingPicker = false
    var duringSetup: Bool { !preferences.configured }

    init(permissions: PermissionMonitor? = nil, store: PreferenceFile? = nil, defaults: UserDefaults = .standard) {
        menuDefaults = defaults
        checks = SchedulePreferences(defaults: defaults).load()
        self.permissions = permissions ?? .bundled()
        #if STEIN_LAB
        self.store = store ?? PreferenceFile(url:Lab.root.appendingPathComponent("monitoring.json"))
        #else
        self.store = store ?? PreferenceFile(url:FileManager.default.urls(for:.applicationSupportDirectory, in:.userDomainMask)[0]
            .appendingPathComponent("Stein/monitoring.json"))
        #endif
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        #if DEBUG
        if CommandLine.arguments.contains("--render-examples") {
            renderExamples()
            return
        }
        #endif
        configureMenu()
        let notifications = NotificationCenter.default
        notifications.addObserver(self, selector: #selector(clockChanged), name: .NSSystemTimeZoneDidChange, object: nil)
        notifications.addObserver(self, selector: #selector(clockChanged), name: .NSSystemClockDidChange, object: nil)
        notifications.addObserver(self, selector: #selector(localeChanged), name: NSLocale.currentLocaleDidChangeNotification, object: nil)
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(sleep), name: NSWorkspace.willSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(wake), name: NSWorkspace.didWakeNotification, object: nil)
        center.addObserver(self, selector:#selector(activeSpaceChanged), name:NSWorkspace.activeSpaceDidChangeNotification, object:nil)
        if Channel.invited {
            Task { await receiveResult() }
            return
        }
        guard (try? HandoffLock()) != nil else { NSApp.terminate(nil); return }
        #if STEIN_LAB
        Task { await startLab() }
        #else
        startSession(background: CommandLine.arguments.contains("--background"))
        #endif
    }

    func startSession(background: Bool) {
        loadSettings()
        if loadingError { return }
        if !background { permissions.registerLoginIfMissing() }
        if duringSetup { picker() }
        else if background { schedule() }
        else { present(.home) }
    }
    private func loadSettings() {
        do {
            preferences = try store.load()
            preferences.groupComponents()
            loadingError = false
            // Keep the first planned slot even if the Mac shuts down before it.
            if preferences.enabled { saveSchedule() }
        } catch { loadingError = true; showError(error) }
    }
    private func saveSchedule() {
        do { try SchedulePreferences(defaults: menuDefaults).save(checks) }
        catch { log.error("Unable to save the background check schedule: \(error.localizedDescription)") }
    }
    private func resumeMonitoring() {
        #if DEBUG
        if rendering { return }
        #endif
        guard !handingOff, let main, !sleeping, !NSApp.isHidden, !main.isMiniaturized,
              screen != .idle, screen != .paused else { return }
        // A replacement can lose its grant even when both pre-upgrade checks passed.
        // Let each new binary register from the result screen, without resuming a failed job.
        let afterReplacement = screen == .progress && !updating &&
            batch.updates.values.contains { $0.item.component != nil }
        permissions.start(mayRequest:preferences.enabled && (screen == .home || screen == .selection || afterReplacement))
    }
    func applicationDidBecomeActive(_ notification: Notification) {
        showPendingWindows()
        resumeMonitoring()
    }
    func applicationDidHide(_ notification: Notification) { permissions.stop() }
    func applicationDidUnhide(_ notification: Notification) { resumeMonitoring() }
    func applicationWillTerminate(_ notification: Notification) { permissions.stop() }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if let anchor = main ?? prompts.first?.window {
            // Ask AppKit to visit the existing Space. Never relocate or recreate the window.
            if anchor.isMiniaturized { anchor.deminiaturize(nil) }
            if NSApp.delegate === self { anchor.makeKeyAndOrderFront(nil) }
            showPendingWindows()
            if pendingAuthorization != nil { authorizationWindows.reveal(automatic:true) }
            return false
        }
        if loadingError { loadSettings(); if loadingError { return false } }
        permissions.registerLoginIfMissing()
        if duringSetup { picker() } else { present(.home) }
        return false
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if updating { NSApp.requestUserAttention(.informationalRequest); return .terminateCancel }
        return .terminateNow
    }
    func startForeground(with window: NSWindow) {
        // Only the app delegate owns the host process's Dock presence and focus.
        // A controller embedded in a window test still needs a real, ordered window.
        guard NSApp.delegate === self else {
            window.orderBack(nil)
            return
        }
        if NSApp.activationPolicy() != .regular { NSApp.setActivationPolicy(.regular) }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
    }

    @objc private func activeSpaceChanged() { showPendingWindows() }
    func windowDidMiniaturize(_ notification: Notification) { permissions.stop() }
    func windowDidDeminiaturize(_ notification: Notification) {
        showPendingWindows()
        resumeMonitoring()
    }

    func showPendingWindows() {
        guard let anchor = main ?? prompts.first?.window,
              anchor.isVisible, !anchor.isMiniaturized, anchor.isOnActiveSpace else { return }
        for prompt in prompts where prompt.window !== anchor && prompt.window.parent == nil {
            let window = prompt.window
            let offset = CGFloat(anchor.childWindows?.count ?? 0) * 20
            window.setFrameOrigin(NSPoint(x:anchor.frame.midX-window.frame.width/2+offset,
                                          y:anchor.frame.midY-window.frame.height/2-offset))
            anchor.addChildWindow(window,ordered:.above)
        }
        if NSApp.isActive { prompts.last?.window.makeKeyAndOrderFront(nil) }
    }

    func present(_ page: Screen) {
        timer?.invalidate()
        let first = main == nil
        let resize = [Screen.selection,.progress,.picker,.error].contains(page)
        let window = main ?? SteinWindow.make(size:page.size,resize:resize)
        if screen != page || first {
            permissions.stop()
            window.contentView = nil
            screen = page
            if !first { SteinWindow.resize(window,to:page.size,resizable:resize) }
            window.delegate = self
            window.contentView = NSHostingView(rootView: SteinView(model: self))
            if first { window.center() }
            main = window
        }
        window.standardWindowButton(.closeButton)?.isEnabled = !updating
        if first { startForeground(with:window) }
        else if NSApp.isActive && window.isOnActiveSpace && !window.isMiniaturized {
            window.makeKeyAndOrderFront(nil)
        }
        showPendingWindows()
        resumeMonitoring()
    }
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard !updating, prompts.isEmpty else { return false }
        switch screen {
        case .selection: postpone()
        case .reminder: finishReminder(.day)
        case .loading, .checking: pendingPicker = false; abortView = true; hide()
        case .progress where batch.needsAttention: handleLater()
        case .error where loadingError: hide()
        default: hide()
        }
        return false
    }
    func hide() {
        permissions.stop()
        authorizationWindows.finish()
        main?.orderOut(nil)
        main?.delegate = nil
        main?.contentView = nil
        main = nil
        screen = .idle
        if prompts.isEmpty { NSApp.setActivationPolicy(.accessory) }
        schedule()
    }
    private func showError(_ error: Error) {
        warning = error.localizedDescription
        present(.error)
    }
    @discardableResult private func save(_ settings: Preferences) -> Bool {
        #if DEBUG
        if rendering { preferences = settings; return true }
        #endif
        do {
            try store.save(settings)
            if preferences.enabled != settings.enabled {
                checks.restartMonitoring()
                saveSchedule()
            }
            preferences = settings
            return true
        } catch { showError(error); return false }
    }
    @objc func sleep() {
        sleeping = true
        timer?.invalidate()
        permissions.stop()
    }
    @objc func wake() {
        sleeping = false
        let pending = suspendedCheck
        suspendedCheck = nil
        pending?.resume()
        resumeMonitoring()
        schedule()
    }
    // Only the single in-flight check can wait here. Retain completed work across
    // sleep rather than dropping a result and querying Homebrew again on wake.
    func waitUntilAwake() async {
        while sleeping {
            await withCheckedContinuation { suspendedCheck = $0 }
        }
    }

    @objc nonisolated private func clockChanged() {
        // The civil slot is unchanged. Only its mapping to an absolute timer changes.
        Task { @MainActor [weak self] in self?.schedule() }
    }
    private func schedule() {
        timer?.invalidate()
        timer = nil
        #if DEBUG
        if rendering { return }
        #endif
        guard !sleeping, !inFlight, !updating, screen == .idle, preferences.enabled, !loadingError else { return }
        // Login, wake, and returning to idle all use the same persisted deadlines.
        let tick = checks.next(deadlines: preferences.deadlines)
        let t = Timer(fire: max(tick, Date().addingTimeInterval(1)), interval: 0, repeats: false) { [weak self] fired in
            MainActor.assumeIsolated {
                guard let self, self.timer === fired else { return }
                self.beginCheck(foreground: false)
            }
        }
        timer = t
        RunLoop.main.add(t, forMode: .common)
        log.info("Background timer scheduled in \(Int(t.fireDate.timeIntervalSinceNow), privacy: .public) seconds")
    }
    private func finishRead() {
        inFlight = false
        loadingPicker = false
        if pendingPicker {
            pendingPicker = false
            picker()
        } else { schedule() }
    }
    func picker() {
        if inFlight {
            // Wait for the previous read to drain and ignore its now-stale results.
            pendingPicker = true
            abortView = true
            present(.loading)
            return
        }
        abortView = false; inFlight = true; loadingPicker = true; warning = ""
        present(.loading)
        Task {
            defer { finishRead() }
            do {
                let items = try await Inventory.locate().read()
                guard !abortView else { return }
                installed = items
                checked = (preferences.monitored ?? []).intersection(items.map(\.id))
                present(.picker)
            } catch { if !abortView { showError(error) } }
        }
    }
    func confirmPicker() {
        guard screen == .picker else { return }
        var edited = preferences
        edited.confirm(installed, selection: checked)
        guard save(edited) else { return }
        present(edited.enabled ? .home : .paused)
    }
    func checkManually() {
        guard screen == .home, preferences.enabled else { return }
        permissions.validate { [weak self] in self?.beginManualCheck() }
    }
    private func beginManualCheck() {
        guard screen == .home, preferences.enabled, !sleeping else { return }
        if inFlight {
            guard !loadingPicker else { picker(); return }
            abortView = false
            manual = true
            present(.checking)
        } else { beginCheck(foreground: true) }
    }
    private func beginCheck(foreground: Bool) {
        #if DEBUG
        if rendering { return }
        #endif
        guard preferences.enabled, !updating, !sleeping, !inFlight,
              foreground ? permissions.canProceed : screen == .idle else { return }
        if !foreground {
            // A clock or time-zone change may race an already queued timer.
            let now = Date()
            guard checks.next(deadlines: preferences.deadlines, now: now) <= now else { schedule(); return }
        }
        timer?.invalidate()
        inFlight = true
        manual = foreground; abortView = false
        warning = ""
        if manual { present(.loading) }
        Task {
            defer { finishRead() }
            do {
                let inventory = try Inventory.locate()
                let items = try await inventory.read()
                if sleeping { await waitUntilAwake() }
                guard !abortView else { return }
                installed = items
                let additions = preferences.newItems(in: items)
                for (index, item) in additions.enumerated() {
                    if sleeping { await waitUntilAwake() }
                    if abortView { return }
                    let status = additions.count > 1 ? " · \(index + 1) / \(additions.count)" : ""
                    let monitor = await ask {
                        PromptText(title: tr("偵測到新安裝的項目","New installation") + status,
                            message: tr("是否要監控 \(item.name)？","Monitor \(item.name)?"),
                            detail: item.argument + "   ·   " + item.version, negative: tr("不監控","Don’t Monitor"), positive: tr("監控","Monitor"))
                    }
                    var edited = preferences
                    edited.record(item, monitor: monitor)
                    guard save(edited) else { return }
                }
                if sleeping { await waitUntilAwake() }
                guard !abortView else { return }
                if !manual, screen == .idle { NSApp.setActivationPolicy(.accessory) }
                var edited = preferences
                edited.reconcile(items)
                if edited != preferences, !save(edited) { return }
                let selected = items.filter { preferences.monitored?.contains($0.productID) == true }
                guard !selected.isEmpty else { hide(); return }
                if manual { present(.checking) }
                #if STEIN_LAB
                let scan = try await Homebrew(inventory: inventory).check(selected,refresh:false)
                #else
                let scan = try await Homebrew(inventory: inventory).check(selected)
                #endif
                let now = Date()
                checks.completed(at: now, failed: !scan.issues.isEmpty)
                saveSchedule()
                if sleeping { await waitUntilAwake() }
                guard !abortView else { return }
                warning = scan.issues.joined(separator: "\n")
                if warning.isEmpty {
                    edited.removeResolved(checked: scan.checked, outstanding: scan.updates)
                    if edited != preferences, !save(edited) { return }
                }
                let incomplete = Set(selected.compactMap { item in
                    item.component != nil && !scan.checked.contains(item.id) ? item.productID : nil
                })
                candidates = scan.updates.filter { !incomplete.contains($0.item.productID) }
                available = edited.visible(candidates, manual: manual, now: now)
                if !available.isEmpty {
                    manualIDs = Set(scan.manual.map(SteinComponent.productID))
                    authorizationIDs = Set(scan.needsAuthorization.map(SteinComponent.productID))
                    checked = selectable
                    present(.selection)
                } else if manual {
                    present(warning.isEmpty ? .current : .error)
                }
            } catch {
                checks.completed(failed: true)
                saveSchedule()
                if sleeping { await waitUntilAwake() }
                if manual && !abortView { showError(error) }
            }
        }
    }

    func postpone() {
        reminder = .day
        present(.reminder)
    }
    func finishReminder(_ option: Reminder) {
        var edited = preferences
        edited.deferUpdates(Set(available.map(\.id)), until: option, candidates: candidates)
        if save(edited) { hide() }
    }
    func startUpgrade(retry: Bool = false) {
        #if DEBUG
        if rendering { return }
        #endif
        guard !updating, screen == (retry ? .progress : .selection) else { return }
        let submitted = checked
        permissions.validate { [weak self] in
            // Do not install a selection that changed while macOS was being queried.
            guard let self, retry || self.checked == submitted else { return }
            self.beginUpgrade(retry:retry)
        }
    }
    private func beginUpgrade(retry: Bool) {
        guard !updating, !sleeping, preferences.enabled, permissions.canProceed,
              screen == (retry ? .progress : .selection) else { return }
        let targets = retry ? batch.failures : available.filter { checked.contains($0.item.productID) && !manualIDs.contains($0.item.productID) }
        guard !targets.isEmpty else { return }
        if !retry {
            var edited = preferences
            edited.deferUpdates(Set(available.map(\.item.productID)).subtracting(checked), until:.day, candidates:candidates)
            guard save(edited) else { return }
            batch = BatchResult()
        }
        updating = true
        present(.progress)
        Task {
            do {
                defer { authorizationWindows.finish() }
                let brew = Homebrew(inventory: try Inventory.locate(), authorizationListener:{ [weak controller = self] event in
                    guard let controller else { return }
                    controller.authorizationWindows.handle(event,on:controller)
                })
                let previous = batch
                let engine = Upgrade(brew: brew, ui: self, prior: previous)
                let ordinary = targets.filter { $0.item.component == nil }
                let special = SteinComponent.order(targets.filter { $0.item.component != nil })
                var result = await engine.run(ordinary, monitored:preferences.monitored ?? [],
                                              holdReopens:special.contains { $0.item.component == .application })
                if !special.isEmpty {
                    for item in special { result.record(item,.preparing) }
                    progress(result)
                    do {
                        handingOff = true
                        try await permissions.drainForHandoff()
                        try SteinComponent.paired(special)
                        guard special.allSatisfy({ preferences.monitored?.contains($0.item.productID) == true }) else { throw Pair.invalid }
                        let old = try await Pair.load(host:.application)
                        try await old.checkCopies()
                        guard await Management.read() == .allowed else { throw Pair.invalid }
                        if let helper = special.first(where:{ $0.item.component == .updater }) {
                            result.record(helper,.working)
                            progress(result)
                            try await brew.replace(helper,by:.application) {
                                try Pair.requireIdle(.updater)
                                guard old.matches(.application,pid:getpid()), old.updater.stillInstalled() else { throw Pair.invalid }
                            }
                            let updated = try await Pair.load(host:.application)
                            guard updated.updater.version == helper.target, updated.app == old.app else { throw Pair.invalid }
                            result.record(helper,.verified)
                            progress(result)
                        }
                        if let change = special.first(where:{ $0.item.component == .application }) {
                            result.record(change,.working)
                            progress(result)
                            var edited = preferences
                            result.saveDecisions(to:&edited,candidates:candidates,previous:previous)
                            try store.save(edited)
                            preferences = edited
                            try await handoff(Transfer(batch:result,candidates:candidates,change:change))
                            return
                        }
                    } catch {
                        for item in special where result.states[item.id] != .verified {
                            result.record(item,.failed(error.localizedDescription))
                        }
                    }
                }
                await finish(result,previous:previous)
            } catch { updating = false; handingOff = false; showError(error) }
        }
    }

    private func handoff(_ transfer: Transfer) async throws {
        let pair = try await Pair.load(host:.application)
        guard !sleeping, transfer.change.item == (try pair.inventory.component(.application)) else { throw Pair.invalid }
        try Pair.requireIdle(.updater)
        let link = try await Channel.launch(pair,to:.updater)
        try await link.send(.prepare(transfer))
        guard case .ready = try await link.receive(timeout:20000),
              pair.matches(.updater,pid:link.pid), !sleeping else { throw Pair.invalid }
        try await link.send(.commit)
        guard case .received = try await link.receive() else { throw Pair.invalid }
        // Only the verified handoff may pass the normal in-progress quit guard.
        updating = false
        NSApp.terminate(nil)
    }

    private func receiveResult() async {
        do {
            let pair = try await Pair.load(host:.application)
            let link = try Channel.join(pair,from:.updater)
            guard case .result(let job) = try await link.receive(),
                  job.change.item.component == .application, job.batch.updates[job.change.id] == job.change,
                  job.batch.states[job.change.id]?.failure != nil || pair.app.version == job.change.target else { throw Pair.invalid }
            loadSettings()
            guard !loadingError else { throw Pair.invalid }
            permissions.registerLoginIfMissing()
            candidates = job.candidates
            batch = job.batch
            updating = true
            handingOff = true
            present(.progress)
            try await link.send(.received)
            try? await Pair.waitForExit(pid:link.pid,component:.updater,timeout:6)
            await finish(job.batch,previous:job.batch)
        } catch {
            updating = false
            handingOff = false
            if (try? HandoffLock()) == nil { NSApp.terminate(nil); return }
            showError(error)
        }
    }

    private func finish(_ outcome: BatchResult, previous: BatchResult) async {
        var finished = outcome
        await finished.restore(using:self)
        batch = finished
        updating = false
        handingOff = false
        main?.standardWindowButton(.closeButton)?.isEnabled = true
        var edited = preferences
        finished.saveDecisions(to:&edited,candidates:candidates,previous:previous)
        guard save(edited) else { return }
        if !finished.needsAttention, finished.ids(.verified).isEmpty, finished.notices.isEmpty { hide() }
        else { resumeMonitoring() }
        #if STEIN_LAB
        Lab.record(finished)
        // Only the disposable lab exits after a successful run and a new
        // foreground permission sample. Leave failures visible for diagnosis.
        if finished.failures.isEmpty && !finished.ids(.verified).isEmpty {
            for _ in 0..<60 {
                try? await Task.sleep(for:.milliseconds(250))
                if permissions.canProceed, permissions.status.updater == .allowed {
                    Lab.note("post-update permissions allowed")
                    do {
                        try await permissions.drainForHandoff()
                        Lab.note("lab finished")
                        NSApp.terminate(nil)
                    } catch { Lab.note(error.localizedDescription) }
                    break
                }
            }
        }
        #endif
    }
    func handleLater() {
        var edited = preferences
        edited.deferUpdates(Set(batch.failures.map(\.id)).union(batch.ids(.manual)), until:.day, candidates:candidates)
        if save(edited) { hide() }
    }
    func progress(_ state: BatchResult) { batch = state }
    func closeMessage() { hide() }

    #if DEBUG
    private var rendering = false
    func renderExamples() {
        rendering = true
        PreviewRunner.run(self)
    }
    #endif
}

// Keep app-wide choices independent of in-flight inventory and reminder writes.
extension Controller {
    private static let languageKey = "interfaceLanguage"

    private var language: Language {
        Language(rawValue: menuDefaults.string(forKey: Self.languageKey) ?? "") ?? .system
    }

    @objc nonisolated private func localeChanged() {
        Task { @MainActor [weak self] in
            guard let self, self.language == .system else { return }
            self.configureMenu()
        }
    }

    func configureMenu() {
        language.apply()
        usesChinese = Language.isChinese
        for prompt in prompts { prompt.refreshLanguage() }
        let menu = NSMenu()
        let holder = menu.addItem(withTitle: "Stein", action: nil, keyEquivalent: "")
        let app = NSMenu(title: "Stein")
        holder.submenu = app
        app.addItem(withTitle: tr("關於 Stein","About Stein"), action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        app.addItem(.separator())

        func choices(_ title: String, _ options: [(String, String)], selected: String, action: Selector) {
            let submenu = NSMenu(title: title)
            for (value, label) in options {
                let item = submenu.addItem(withTitle: label, action: action, keyEquivalent: "")
                item.target = self
                item.representedObject = value
                item.state = value == selected ? .on : .off
            }
            app.addItem(withTitle: title, action: nil, keyEquivalent: "").submenu = submenu
        }

        choices(tr("檢查更新頻率", "Update Check Frequency"), CheckFrequency.allCases.map { ($0.rawValue, $0.title) },
                selected: checks.frequency.rawValue, action: #selector(selectFrequency(_:)))
        choices(tr("語言", "Language"), Language.allCases.map { ($0.rawValue, $0.title) },
                selected: language.rawValue, action: #selector(selectLanguage(_:)))
        app.addItem(.separator())
        app.addItem(withTitle: tr("關閉視窗", "Close Window"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        app.addItem(withTitle: tr("結束 Stein","Quit Stein"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        NSApp.mainMenu = menu
    }

    @objc private func selectFrequency(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let value = CheckFrequency(rawValue: raw),
              value != checks.frequency else { return }
        checks.reschedule(value)
        saveSchedule()
        for item in sender.menu?.items ?? [] { item.state = item === sender ? .on : .off }
        schedule()
    }

    @objc private func selectLanguage(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let value = Language(rawValue: raw),
              value != language else { return }
        menuDefaults.set(value.rawValue, forKey: Self.languageKey)
        configureMenu()
    }
}
