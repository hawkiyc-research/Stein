import AppKit
import ServiceManagement
import SteinPermissions
import SteinCore

enum AppManagement: Equatable, Sendable {
    case checking, allowed, denied, undetermined, unavailable

    init(result: Int32) {
        switch result {
        case 0: self = .allowed
        case 1: self = .denied
        case 2: self = .undetermined
        default: self = .unavailable
        }
    }

    static func read() async -> Self {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos:.utility).async {
                continuation.resume(returning: Self(result:stein_read_app_management()))
            }
        }
    }
}

struct PermissionStatus: Equatable {
    var management: AppManagement = .checking
    var login: LoginAgent.Notice?
    var ready: Bool { management == .allowed && login == nil }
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
         probe: @escaping @MainActor () async -> AppManagement, request: @escaping () -> Bool) {
        self.login = login
        self.interval = interval
        self.probe = probe
        self.request = request
    }

    static func bundled() -> PermissionMonitor {
        // Never launch an XCTest host, a preview executable or another app as a probe.
        let bundled = Bundle.main.bundleIdentifier == "app.stein.Stein"
            && Bundle.main.bundleURL.pathExtension == "app"
        return PermissionMonitor(login:.bundled(), probe:{
            guard bundled else { return .unavailable }
            return await AppManagement.read()
        }, request:{ bundled && stein_request_app_management() })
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

    func stop() {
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
            if self.active, self.generation == session {
                self.receive(value, action:action)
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

    private func receive(_ value: AppManagement, action: Action?) {
        let current = PermissionStatus(management:value, login:login.check(registerIfMissing:false))
        if current != status { status = current }
        if !current.ready && pending != nil {
            // A revocation observed during an earlier read cancels a queued click too.
            pending = nil
            validating = false
        }
        if mayRequest && value == .undetermined { requestOnce() }
        if let action {
            validating = false
            if status.ready { action() }
        }
    }

    private func requestOnce() {
        guard !requested else { return }
        requested = true
        // If the request interface is missing, Settings still supports manual addition.
        _ = request()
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
