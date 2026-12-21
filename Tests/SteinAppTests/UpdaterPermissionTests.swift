import XCTest
import ServiceManagement
import SteinCore
import SteinBridge
@testable import Stein

final class UpdaterPermissionTests: XCTestCase {
    func testUnmanagedDoesNotRequestCompanionButManagedFailsClosed() {
        XCTAssertTrue(PermissionStatus(management:.allowed).ready)
        for state in [Management.checking,.allowed,.denied,.undetermined,.unavailable] {
            XCTAssertEqual(PermissionStatus(management:.allowed,updater:state).ready,state == .allowed)
            XCTAssertFalse(PermissionStatus(management:.denied,updater:state).ready)
            XCTAssertFalse(PermissionStatus(management:.allowed,login:.approval,updater:state).ready)
        }
    }

    @MainActor func testUpdaterRevocationCancelsClickAndStopEndsSampling() async throws {
        var state = Management.allowed
        var samples = 0
        var actions = 0
        let monitor = PermissionMonitor(login:.init(hasPayload:{ true },status:{ .enabled },register:{}),
            interval:0.05,probe:{ .allowed },request:{ false },updaterProbe:{ mayRequest in
                XCTAssertTrue(mayRequest)
                samples += 1
                return state
            })
        defer { monitor.stop() }
        func waitFor(_ condition: () -> Bool) async throws {
            let end = ContinuousClock.now.advanced(by:.seconds(2))
            while !condition() && ContinuousClock.now < end { try await Task.sleep(for:.milliseconds(10)) }
            XCTAssertTrue(condition())
        }
        monitor.start(mayRequest:true)
        try await waitFor { monitor.canProceed }
        state = .denied
        monitor.validate { actions += 1 }
        try await waitFor { monitor.status.updater == .denied }
        XCTAssertFalse(monitor.canProceed)
        state = .allowed
        try await waitFor { monitor.canProceed }
        XCTAssertEqual(actions,0)
        monitor.validate { actions += 1 }
        try await waitFor { actions == 1 }
        monitor.stop()
        let count = samples
        try await Task.sleep(for:.milliseconds(180))
        XCTAssertEqual(samples,count)
    }

    @MainActor func testBothCanRegisterEvenWhenMainHasNoGrant() async throws {
        for value in [Management.denied, .undetermined] {
            var requests = [Bool]()
            let monitor = PermissionMonitor(login:.init(hasPayload:{ true },status:{ .enabled },register:{}),
                interval:60,probe:{ value },request:{ true },updaterProbe:{ request in
                    requests.append(request)
                    return .undetermined
                })
            defer { monitor.stop() }
            monitor.start(mayRequest:true)
            let end = ContinuousClock.now.advanced(by:.seconds(2))
            while requests.isEmpty && ContinuousClock.now < end { try await Task.sleep(for:.milliseconds(10)) }
            XCTAssertEqual(requests,[true])
            XCTAssertEqual(monitor.status.updater,.undetermined)
            XCTAssertFalse(monitor.canProceed)
        }
    }

    func testHandoffLockIsExclusiveAndReleasedOnExit() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:false)
        defer { try? FileManager.default.removeItem(at:root) }
        var lock: HandoffLock? = try HandoffLock(root:root)
        XCTAssertNotNil(lock)
        XCTAssertThrowsError(try HandoffLock(root:root))
        lock = nil
        XCTAssertNoThrow(try HandoffLock(root:root))
    }
}
