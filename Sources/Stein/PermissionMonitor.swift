import AppKit
import ServiceManagement
import SteinPermissions
import SteinCore

import SteinBridge

typealias AppManagement = Management

struct PermissionStatus: Equatable {
    var management: AppManagement = .checking
    var login: LoginAgent.Notice?
    // A standalone ZIP has no self-update Cask. Missing components of a managed
    // installation are reported as unavailable, never as an optional permission.
    var updater: AppManagement?
    var ready: Bool { management == .allowed && login == nil && (updater == nil || updater == .allowed) }
}

// Owned by the foreground session. Focus can move to Settings without ending the session.
@MainActor final class PermissionMonitor: ObservableObject {
    typealias Action = @MainActor () -> Void
    @Published private(set) var status = PermissionStatus()
    @Published private(set) var validating = false
    var canProceed: Bool { active && status.ready && !validating }
    private(set) var active = false

    private var login: LoginAgent
    private let probe: @MainActor () async -> AppManagement
    private let updaterProbe: @MainActor (Bool) async -> AppManagement?
    private let client: UpdaterProbe?
    private var explicitRequest = false
    private let request: () -> Bool
    private let interval: TimeInterval
    private var timer: Timer?
    private var requested = false
    private var mayRequest = false
    private var generation = 0
    private var reading = false
    private var queued = false
    private var pending: Action?

    init(login: LoginAgent, interval: TimeInterval = 1,
         probe: @escaping @MainActor () async -> AppManagement, request: @escaping () -> Bool,
         client: UpdaterProbe? = nil,
         updaterProbe: (@MainActor (Bool) async -> AppManagement?)? = nil) {
        self.client = client
        self.updaterProbe = updaterProbe ?? { await client?.sample(mayRequest:$0) }
        self.login = login
        self.interval = interval
        self.probe = probe
        self.request = request
    }

    static func bundled() -> PermissionMonitor {
        // Never launch an XCTest host, a preview executable or another app as a probe.
        let bundled = Bundle.main.bundleIdentifier == SteinComponent.application.identifier
            && Bundle.main.bundleURL.pathExtension == "app"
        return PermissionMonitor(login:.bundled(), probe:{
            guard bundled else { return .unavailable }
            return await AppManagement.read()
        }, request:{ bundled && stein_request_app_management() },client:bundled ? UpdaterProbe() : nil)
    }

    deinit { timer?.invalidate() }

    func registerLoginIfMissing() {
        updateLogin(register:true)
    }

    private func updateLogin(register: Bool) {
        let notice = login.check(registerIfMissing:register)
        if status.login != notice { status.login = notice }
    }

    func start(mayRequest: Bool) {
        self.mayRequest = mayRequest
        if !active {
            active = true
            let timer = Timer(timeInterval:interval,repeats:true) { [weak self] _ in
                Task { @MainActor in self?.refresh() }
            }
            timer.fireDate = Date().addingTimeInterval(interval)
            timer.tolerance = 0.05
            self.timer = timer
            RunLoop.main.add(timer,forMode:.common)
        }
        refresh()
    }

    func drainForHandoff() async throws {
        stop()
        let deadline = ContinuousClock.now.advanced(by:.seconds(12))
        while reading {
            guard ContinuousClock.now < deadline else { throw Pair.invalid }
            try await Task.sleep(for:.milliseconds(50))
        }
        try await client?.drain()
        // A normal batch can run for hours between consent and this handoff.
        let helper = await updaterProbe(false)
        try await client?.drain()
        guard helper == .allowed, login.check(registerIfMissing:false) == nil else {
            throw SteinError(tr("請確認 SteinUpdater 的 App 管理與 Stein 的背景執行權限，再重試。",
                                "Check SteinUpdater App Management and Stein background activity, then retry."))
        }
    }

    func stop() {
        client?.stop()
        explicitRequest = false
        active = false
        timer?.invalidate()
        timer = nil
        generation += 1
        queued = false
        pending = nil
        validating = false
        status = PermissionStatus()
        // An outstanding child still needs to be reaped. Its old result is ignored.
    }

    // A click must be validated by a sample started after the click. Do not use
    // an earlier positive result or automatically resume a previously blocked action.
    func validate(_ action: @escaping Action) {
        guard canProceed else { return }
        validating = true
        pending = action
        refresh()
    }

    func refresh() {
        guard active else { return }
        if reading {
            queued = true
            return
        }
        reading = true
        let session = generation
        let action = pending
        pending = nil
        Task { [weak self, probe] in
            guard let self, self.generation == session else {
                self?.finishRead()
                return
            }
            let value = await probe()
            guard self.active, self.generation == session else { self.finishRead(); return }
            // Each executable has a separate TCC record. One pending or denied
            // decision must not prevent the other app from appearing in Settings.
            let request = self.explicitRequest || self.mayRequest
            self.explicitRequest = false
            let updater = await self.updaterProbe(request)
            if self.active, self.generation == session {
                self.receive(value, updater:updater, action:action)
            }
            self.finishRead()
        }
    }

    private func finishRead() {
        reading = false
        if queued {
            queued = false
            refresh()
        }
    }

    private func receive(_ value: AppManagement, updater: AppManagement?, action: Action?) {
        let current = PermissionStatus(management:value, login:login.check(registerIfMissing:false),updater:updater)
        if current != status { status = current }
        if !current.ready && pending != nil {
            // A revocation observed during an earlier read cancels a queued click too.
            pending = nil
            validating = false
        }
        if value == .allowed { requested = false }
        if mayRequest && value == .undetermined { requestOnce() }
        if let action {
            validating = false
            if status.ready { action() }
        }
    }

    private func requestOnce() {
        guard !requested else { return }
        requested = true
        let submitted = request()
        #if STEIN_LAB
        Lab.note("main request submitted " + String(submitted))
        #endif
        if !submitted { requested = false }
    }

    func openUpdater() {
        guard active else { return }
        explicitRequest = true
        refresh()
        openManagement()
    }

    func openManagement() {
        guard active else { return }
        if status.management == .undetermined { requestOnce() }
        if let url = URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_AppBundles"),
           NSWorkspace.shared.open(url) { return }
        if let url = URL(string:"x-apple.systempreferences:com.apple.preference.security") {
            NSWorkspace.shared.open(url)
        }
    }

    func openLogin() {
        guard active else { return }
        if case .unavailable = status.login { updateLogin(register:true) }
        if status.login == .approval { SMAppService.openSystemSettingsLoginItems() }
    }

    #if DEBUG
    func preview(_ sample: PermissionStatus) {
        stop()
        active = true
        status = sample
    }
    #endif
}
