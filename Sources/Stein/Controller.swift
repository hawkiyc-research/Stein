import AppKit
import SwiftUI
import ServiceManagement
import SteinCore

enum Screen: Equatable {
    case home, loading, picker, checking, selection, reminder, progress, current, error, idle
    var size: CGSize {
        switch self {
        case .picker: return CGSize(width: 770, height: 645)
        case .selection: return CGSize(width: 740, height: 545)
        case .progress: return CGSize(width: 740, height: 576)
        case .home: return CGSize(width: 595, height: 310)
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
    var selectable: Set<String> { Set(available.map(\.id)).subtracting(manualIDs) }
    @Published var batch = BatchResult()
    @Published var warning = ""
    @Published var loginNotice = ""
    @Published var reminder = Reminder.day
    @Published var updating = false
    @Published var preferences = Preferences()
    private var candidates: [Update] = []
    private let store = PreferenceFile(url: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Stein/monitoring.json"))
    private var main: NSWindow?
    var prompts: [PromptWindow] = []
    private var timer: Timer?
    private var checks = CheckSchedule()
    private var sleeping = false
    private var inFlight = false
    private var manual = false
    private var needsWake = false
    private var abortView = false
    private var loadingError = false
    private var attemptedLogin = false
    private var pendingPicker = false
    private var loadingPicker = false
    private let service = SMAppService.agent(plistName: "app.stein.Stein.login.plist")
    var duringSetup: Bool { !preferences.configured }

    func applicationDidFinishLaunching(_ notification: Notification) {
        #if DEBUG
        if CommandLine.arguments.contains("--render-examples") {
            renderExamples()
            return
        }
        #endif
        configureMenu()
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(sleep), name: NSWorkspace.willSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(wake), name: NSWorkspace.didWakeNotification, object: nil)
        loadSettings()
        if loadingError { return }
        if !CommandLine.arguments.contains("--background") { configureLogin() }
        if duringSetup { picker() }
        else if CommandLine.arguments.contains("--background") { beginCheck(foreground: false) }
        else { present(.home) }
    }
    private func configureMenu() {
        let menu = NSMenu()
        let holder = NSMenuItem()
        menu.addItem(holder)
        let app = NSMenu()
        app.addItem(withTitle: tr("關於 Stein","About Stein"), action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        app.addItem(.separator())
        app.addItem(withTitle: tr("關閉視窗", "Close Window"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        app.addItem(withTitle: tr("結束 Stein","Quit Stein"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        holder.submenu = app
        NSApp.mainMenu = menu
    }
    private func loadSettings() {
        do { preferences = try store.load(); loadingError = false }
        catch { loadingError = true; showError(error) }
    }
    private func configureLogin() {
        guard !attemptedLogin else { return }
        attemptedLogin = true
        let registered = UserDefaults.standard.bool(forKey:"registeredLogin")
        if service.status == .notRegistered && !registered {
            do { try service.register() }
            catch { loginNotice = tr("無法註冊登入啟動。", "Could not register at login. ") + error.localizedDescription; return }
        }
        if service.status == .enabled || service.status == .requiresApproval {
            UserDefaults.standard.set(true, forKey:"registeredLogin")
        }
        if service.status != .enabled {
            loginNotice = tr("請在「系統設定」允許 Stein 於背景執行。", "Allow Stein to run in the background in System Settings.")
        }
    }
    func openLoginSettings() { SMAppService.openSystemSettingsLoginItems() }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if let front = prompts.last { front.window.makeKeyAndOrderFront(nil); return false }
        if screen != .idle { main?.makeKeyAndOrderFront(nil); return false }
        if loadingError { loadSettings(); if loadingError { return false } }
        if duringSetup { picker() } else { present(.home) }
        return false
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if updating { NSApp.requestUserAttention(.informationalRequest); return .terminateCancel }
        return .terminateNow
    }
    func activate() {
        if NSApp.activationPolicy() != .regular { NSApp.setActivationPolicy(.regular) }
        NSApp.activate(ignoringOtherApps: true)
    }
    func present(_ page: Screen) {
        activate()
        timer?.invalidate()
        if screen != page || main == nil {
            main?.orderOut(nil)
            main?.delegate = nil
            main?.contentView = nil
            screen = page
            let window = SteinWindow.make(size: page.size, resize: [.selection,.progress,.picker,.error].contains(page))
            window.delegate = self
            window.contentView = NSHostingView(rootView: SteinView(model: self))
            window.center()
            main = window
        }
        main?.standardWindowButton(.closeButton)?.isEnabled = !updating
        main?.makeKeyAndOrderFront(nil)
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
        do { try store.save(settings); preferences = settings; return true }
        catch { showError(error); return false }
    }
    @objc private func sleep() { sleeping = true; timer?.invalidate() }
    @objc private func wake() {
        sleeping = false
        if inFlight || screen != .idle { needsWake = true; return }
        beginCheck(foreground: false)
    }
    private func schedule() {
        timer?.invalidate()
        #if DEBUG
        if rendering { return }
        #endif
        guard !sleeping, !inFlight, !updating, screen == .idle, preferences.enabled, !loadingError else { return }
        let tick = checks.next(deadlines: preferences.deadlines, wake: needsWake)
        needsWake = false
        let t = Timer(fire: max(tick, Date().addingTimeInterval(1)), interval: 0, repeats: false) { [weak self] _ in
            Task { @MainActor in self?.beginCheck(foreground: false) }
        }
        timer = t
        RunLoop.main.add(t, forMode: .common)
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
        let first = duringSetup
        var edited = preferences
        edited.confirm(installed, selection: checked)
        guard save(edited) else { return }
        if first || !edited.enabled { hide() }
        if edited.enabled { beginCheck(foreground: !first) }
    }
    func checkManually() {
        guard preferences.enabled else { return }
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
        guard preferences.enabled, !updating, !sleeping, !inFlight else { return }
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
                guard !abortView, !sleeping else { return }
                installed = items
                let additions = preferences.newItems(in: items)
                for (index, item) in additions.enumerated() {
                    if abortView || sleeping { return }
                    let status = additions.count > 1 ? " · \(index + 1) / \(additions.count)" : ""
                    let monitor = await ask(title: tr("偵測到新安裝的項目","New installation") + status,
                        message: tr("是否要監控 \(item.name)？","Monitor \(item.name)?"),
                        detail: item.argument + "   ·   " + item.version, negative: tr("不監控","Don’t Monitor"), positive: tr("監控","Monitor"))
                    var edited = preferences
                    edited.record(item, monitor: monitor)
                    guard save(edited) else { return }
                }
                guard !sleeping, !abortView else { return }
                if !manual, screen == .idle { NSApp.setActivationPolicy(.accessory) }
                var edited = preferences
                edited.reconcile(items)
                if edited != preferences, !save(edited) { return }
                let selected = items.filter { preferences.monitored?.contains($0.id) == true }
                guard !selected.isEmpty else { hide(); return }
                if manual { present(.checking) }
                let scan = try await Homebrew(inventory: inventory).check(selected)
                let now = Date()
                checks.completed(at: now, failed: !scan.issues.isEmpty)
                guard !abortView else { return }
                warning = scan.issues.joined(separator: "\n")
                if warning.isEmpty {
                    edited.removeResolved(checked: scan.checked, outstanding: scan.updates)
                    if edited != preferences, !save(edited) { return }
                }
                candidates = scan.updates
                available = edited.visible(candidates, manual: manual, now: now)
                if sleeping { needsWake = true; return }
                if !available.isEmpty {
                    manualIDs = scan.manual
                    authorizationIDs = scan.needsAuthorization
                    checked = selectable
                    present(.selection)
                } else if manual {
                    present(warning.isEmpty ? .current : .error)
                }
            } catch {
                checks.completed(failed: true)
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
        guard !updating else { return }
        let targets = retry ? batch.failures : available.filter { checked.contains($0.id) && !manualIDs.contains($0.id) }
        guard !targets.isEmpty else { return }
        if !retry {
            var edited = preferences
            edited.deferUpdates(Set(available.map(\.id)).subtracting(checked), until:.day, candidates:candidates)
            guard save(edited) else { return }
            batch = BatchResult()
        }
        updating = true
        present(.progress)
        Task {
            do {
                let brew = Homebrew(inventory: try Inventory.locate())
                let previous = batch
                let engine = Upgrade(brew: brew, ui: self, prior: previous)
                let outcome = await engine.run(targets, monitored: preferences.monitored ?? [])
                batch = outcome
                updating = false
                main?.standardWindowButton(.closeButton)?.isEnabled = true
                var edited = preferences
                outcome.saveDecisions(to: &edited, candidates: candidates, previous: previous)
                guard save(edited) else { return }
                if !outcome.needsAttention, outcome.ids(.verified).isEmpty, outcome.notices.isEmpty { hide() }
            } catch { updating = false; showError(error) }
        }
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
