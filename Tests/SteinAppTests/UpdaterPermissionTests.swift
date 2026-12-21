import XCTest
import ServiceManagement
import SteinCore
@testable import SteinBridge
@testable import Stein

final class UpdaterPermissionTests: XCTestCase {
    @MainActor func testHandoffWaitsForStaleAppKitEntryAfterKernelExit() async throws {
        // The kernel reaps the peer before the main run loop drops its record.
        var reads = 0
        try await Pair.waitForExit(pid:41,component:.application,timeout:2,listed:{
            reads += 1
            return reads <= 2 ? [41] : []
        },present:{ _ in false })
        XCTAssertEqual(reads,4)
    }

    @MainActor func testHandoffWaitsForKernelEvenIfAppKitIsAlreadyEmpty() async throws {
        var reads = 0
        try await Pair.waitForExit(pid:41,component:.updater,timeout:2,listed:{
            reads += 1
            return []
        },present:{ _ in reads == 1 })
        XCTAssertEqual(reads,3)
    }

    @MainActor func testHandoffRejectsNewInstanceEvenAfterFirstClearObservation() async throws {
        for newPID: pid_t in [42,41] {
            var reads = 0
            do {
                try await Pair.waitForExit(pid:41,component:.application,timeout:2,listed:{
                    reads += 1
                    return reads == 1 ? [] : [newPID]
                },present:{ _ in reads > 1 })
                XCTFail("A new instance must prevent replacement")
            } catch {
                XCTAssertTrue(error.localizedDescription.contains("Stein (PID \(newPID))"))
                XCTAssertEqual(reads,2)
            }
        }
    }

    @MainActor func testHandoffStuckRecordTimesOutAndCancellationStopsPolling() async throws {
        do {
            try await Pair.waitForExit(pid:41,component:.updater,timeout:0.10,
                                       listed:{ [41] },present:{ _ in false })
            XCTFail("An unresolved record must prevent replacement")
        } catch {
            XCTAssertTrue(error.localizedDescription.contains("SteinUpdater (PID 41)"))
            XCTAssertTrue(error.localizedDescription.contains("macOS"))
        }
        let task = Task { @MainActor in
            try await Pair.waitForExit(pid:41,component:.application,timeout:2,
                                       listed:{ [41] },present:{ _ in true })
        }
        task.cancel()
        do {
            try await task.value
            XCTFail("Cancellation must prevent replacement")
        } catch is CancellationError {}
    }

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
