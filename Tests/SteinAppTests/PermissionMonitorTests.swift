import AppKit
import ServiceManagement
import XCTest
import SteinCore
@testable import Stein

final class PermissionMonitorTests: XCTestCase {
    @MainActor private final class System {
        var management = AppManagement.allowed
        var login = SMAppService.Status.enabled
        var probes = 0
        var reads = 0
        var requests = 0
        var registrations = 0
        var suspended = false
        var waiting: CheckedContinuation<AppManagement,Never>?

        func make(interval: TimeInterval = 60) -> PermissionMonitor {
            let agent = LoginAgent(hasPayload:{ true },status:{
                self.reads += 1
                return self.login
            },register:{ self.registrations += 1 })
            return PermissionMonitor(login:agent,interval:interval,probe:{
                self.probes += 1
                guard self.suspended else { return self.management }
                return await withCheckedContinuation {
                    XCTAssertNil(self.waiting, "Two simultaneous probes")
                    self.waiting = $0
                }
            }, request:{
                self.requests += 1
                return true
            })
        }

        func finish(_ value: AppManagement) {
            let current = waiting
            waiting = nil
            current?.resume(returning:value)
        }
    }

    @MainActor private func eventually(_ condition: () -> Bool, file: StaticString = #filePath,
                                       line: UInt = #line) async throws {
        let end = ContinuousClock.now.advanced(by:.seconds(2))
        while !condition() && ContinuousClock.now < end { try await Task.sleep(for:.milliseconds(5)) }
        XCTAssertTrue(condition(),file:file,line:line)
    }

    func testOnlyKnownPositiveAnswersCanEnableActions() {
        XCTAssertEqual(AppManagement(result:0),.allowed)
        XCTAssertEqual(AppManagement(result:1),.denied)
        XCTAssertEqual(AppManagement(result:2),.undetermined)
        for result: Int32 in [-1,3,127,255] {
            XCTAssertEqual(AppManagement(result:result),.unavailable)
        }
        for state in [AppManagement.checking,.allowed,.undetermined,.denied,.unavailable] {
            for login: LoginAgent.Notice? in [nil,.approval,.incomplete,.unavailable(nil)] {
                XCTAssertEqual(PermissionStatus(management:state,login:login).ready,
                               state == .allowed && login == nil)
            }
        }
    }

    @MainActor func testFreshChildRequiredForEachActionAndLoginIsRechecked() async throws {
        let system = System()
        let monitor = system.make()
        defer { monitor.stop() }
        var runs = 0
        monitor.start(mayRequest:true)
        try await eventually { monitor.canProceed }
        system.management = .denied
        monitor.validate { runs += 1 }
        XCTAssertFalse(monitor.canProceed)
        try await eventually { monitor.status.management == .denied }
        XCTAssertEqual(runs,0)
        XCTAssertEqual(system.requests,0)
        system.management = .allowed
        monitor.refresh()
        try await eventually { monitor.canProceed }
        XCTAssertEqual(runs,0, "Restoring permission must not replay the click")
        system.login = .requiresApproval
        monitor.validate { runs += 1 }
        try await eventually { monitor.status.login == .approval }
        XCTAssertEqual(runs,0)
        XCTAssertEqual(system.registrations,0)
        system.login = .enabled
        monitor.refresh()
        try await eventually { monitor.canProceed }
        monitor.validate { runs += 1 }
        monitor.validate { runs += 1 }
        try await eventually { runs == 1 }
        XCTAssertEqual(system.probes,6)
    }

    @MainActor func testRequestOnlyOnceOnEligiblePageAndNeverForDenialOrError() async throws {
        let system = System()
        system.management = .undetermined
        let monitor = system.make()
        defer { monitor.stop() }
        monitor.start(mayRequest:false)
        try await eventually { monitor.status.management == .undetermined }
        XCTAssertEqual(system.requests,0)
        monitor.start(mayRequest:true)
        try await eventually { system.requests == 1 }
        monitor.stop()
        monitor.start(mayRequest:true)
        try await eventually { system.reads == 3 }
        XCTAssertEqual(system.requests,1)
        XCTAssertFalse(monitor.canProceed)

        for value in [AppManagement.denied,.unavailable] {
            let fresh = system.make()
            system.management = value
            fresh.start(mayRequest:true)
            try await eventually { fresh.status.management == value }
            fresh.validate { XCTFail("Permission denied") }
            XCTAssertFalse(fresh.canProceed)
            fresh.stop()
        }
        XCTAssertEqual(system.requests,1)
    }

    @MainActor func testMultipleRefreshesCoalesceAndEarlierSampleCannotApproveClick() async throws {
        let system = System()
        let monitor = system.make()
        defer { monitor.stop(); system.finish(.unavailable) }
        monitor.start(mayRequest:true)
        try await eventually { monitor.canProceed }
        system.suspended = true
        monitor.refresh()
        try await eventually { system.waiting != nil }
        monitor.validate { XCTFail("Accepted stale permission") }
        for _ in 0..<50 { monitor.refresh() }
        XCTAssertEqual(system.probes,2)
        system.finish(.allowed)
        try await eventually { system.waiting != nil }
        XCTAssertTrue(monitor.validating)
        system.finish(.denied)
        try await eventually { !monitor.validating }
        XCTAssertEqual(system.probes,3)
        XCTAssertFalse(monitor.canProceed)
    }

    @MainActor func testRevocationWhileClickIsQueuedCannotReplayAfterRestoration() async throws {
        let system = System()
        let monitor = system.make()
        defer { monitor.stop(); system.finish(.unavailable) }
        monitor.start(mayRequest:true)
        try await eventually { monitor.canProceed }
        system.suspended = true
        monitor.refresh()
        try await eventually { system.waiting != nil }
        monitor.validate { XCTFail("Replayed a cancelled operation") }
        system.finish(.denied)
        try await eventually { system.waiting != nil }
        XCTAssertFalse(monitor.validating)
        system.finish(.allowed)
        try await eventually { monitor.canProceed }
        XCTAssertEqual(system.probes,3)
    }

    @MainActor func testStoppedSessionCannotDeliverActionsOrPermissionRequests() async throws {
        let system = System()
        let monitor = system.make()
        defer { monitor.stop(); system.finish(.unavailable) }
        monitor.start(mayRequest:true)
        try await eventually { monitor.canProceed }
        system.suspended = true
        monitor.validate { XCTFail("Stale update started") }
        try await eventually { system.waiting != nil }
        monitor.stop()
        XCTAssertFalse(monitor.canProceed)
        monitor.start(mayRequest:true)
        XCTAssertEqual(system.probes,2)
        system.finish(.allowed)
        try await eventually { system.waiting != nil }
        XCTAssertFalse(monitor.canProceed)
        monitor.stop()
        system.finish(.undetermined)
        await Task.yield()
        XCTAssertEqual(system.reads,1)
        XCTAssertEqual(system.requests,0)
        XCTAssertEqual(monitor.status,PermissionStatus())
    }

    @MainActor func testPollingTracksBothSettingsThenStopsWhileIdle() async throws {
        let system = System()
        let monitor = system.make(interval:0.05)
        defer { monitor.stop() }
        monitor.refresh()
        XCTAssertEqual(system.reads + system.probes,0)
        monitor.start(mayRequest:true)
        try await eventually { monitor.canProceed }
        system.login = .requiresApproval
        try await eventually { monitor.status.login == .approval }
        system.login = .enabled
        system.management = .denied
        try await eventually { monitor.status.login == nil && monitor.status.management == .denied }
        XCTAssertFalse(monitor.canProceed)
        system.management = .allowed
        try await eventually { monitor.canProceed }
        monitor.stop()
        let probes = system.probes
        let reads = system.reads
        monitor.refresh()
        try await Task.sleep(for:.milliseconds(180))
        XCTAssertEqual(system.probes,probes)
        XCTAssertEqual(system.reads,reads)
        XCTAssertEqual(system.registrations,0)
        XCTAssertFalse(monitor.canProceed)
    }
}
