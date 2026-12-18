import XCTest
import ServiceManagement
@testable import Stein

final class LoginAgentTests: XCTestCase {
    private final class System {
        var current: SMAppService.Status
        var afterRegistration: SMAppService.Status = .enabled
        var failure: NSError?
        var hasPayload = true
        var attempts = 0
        var reads = 0

        init(_ status: SMAppService.Status) { current = status }

        func agent() -> LoginAgent {
            LoginAgent(hasPayload:{ self.hasPayload }, status:{
                self.reads += 1
                return self.current
            }, register:{
                self.attempts += 1
                self.current = self.afterRegistration
                if let failure = self.failure { throw failure }
            })
        }
    }

    func testManualOpenRegistersMissingServiceAndVerifiesOnce() {
        for initial in [SMAppService.Status.notFound, .notRegistered] {
            let system = System(initial)
            var agent = system.agent()
            XCTAssertNil(agent.check(registerIfMissing:true))
            XCTAssertEqual(system.attempts,1)
            XCTAssertEqual(system.reads,2)
            XCTAssertNil(agent.check(registerIfMissing:true))
            XCTAssertEqual(system.attempts,1)
        }
    }

    func testRevokedApprovalNeverTriggersRegistration() {
        let system = System(.enabled)
        var agent = system.agent()
        XCTAssertNil(agent.check(registerIfMissing:true))
        system.current = .requiresApproval
        XCTAssertEqual(agent.check(registerIfMissing:false),.approval)
        XCTAssertEqual(agent.check(registerIfMissing:true),.approval)
        system.current = .enabled
        XCTAssertNil(agent.check(registerIfMissing:false))
        XCTAssertEqual(system.attempts,0)
    }

    func testApprovalStateWinsEvenIfRegistrationThrows() {
        let system = System(.notFound)
        system.failure = NSError(domain:"Service",code:1)
        system.afterRegistration = .requiresApproval
        var agent = system.agent()
        XCTAssertEqual(agent.check(registerIfMissing:true),.approval)
        XCTAssertEqual(agent.check(registerIfMissing:false),.approval)
        system.current = .enabled
        XCTAssertNil(agent.check(registerIfMissing:false))
        XCTAssertEqual(system.attempts,1)
    }

    func testFailureStaysActionableUntilExplicitRetry() {
        let system = System(.notRegistered)
        system.failure = NSError(domain:"Service",code:17)
        system.afterRegistration = .notFound
        var agent = system.agent()
        XCTAssertEqual(agent.check(registerIfMissing:true),.unavailable("Service 17"))
        XCTAssertEqual(agent.check(registerIfMissing:false),.unavailable("Service 17"))
        XCTAssertEqual(system.attempts,1)
        system.failure = nil
        system.afterRegistration = .enabled
        XCTAssertNil(agent.check(registerIfMissing:true))
        XCTAssertEqual(system.attempts,2)
    }

    func testUnconfirmedRegistrationIsNeitherSuccessNorAnApprovalRequest() {
        let system = System(.notFound)
        system.afterRegistration = .notRegistered
        var agent = system.agent()
        XCTAssertEqual(agent.check(registerIfMissing:false),.unavailable(nil))
        XCTAssertEqual(system.attempts,0)
        XCTAssertEqual(agent.check(registerIfMissing:true),.unavailable(nil))
        XCTAssertEqual(system.attempts,1)
        system.current = .enabled
        XCTAssertNil(agent.check(registerIfMissing:false))
    }

    func testBrokenBundleDoesNotOfferApprovalOrRegister() {
        let system = System(.notFound)
        system.hasPayload = false
        var agent = system.agent()
        XCTAssertEqual(agent.check(registerIfMissing:true),.incomplete)
        XCTAssertEqual(system.attempts,0)
        XCTAssertEqual(system.reads,0)
    }

    func testPackagedAgentMatchesLaunchDefinition() throws {
        let root = URL(fileURLWithPath:#filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let source = root.appendingPathComponent("Packaging/\(LoginAgent.label).plist")
        let data = try Data(contentsOf:source)
        let info = try XCTUnwrap(PropertyListSerialization.propertyList(from:data,format:nil) as? [String:Any])
        XCTAssertEqual(info["Label"] as? String,LoginAgent.label)
        XCTAssertEqual(info["BundleProgram"] as? String,LoginAgent.program)
        XCTAssertEqual(info["RunAtLoad"] as? Bool,true)
        XCTAssertFalse(LoginAgent.hasPayload(at:root))
        if let path = ProcessInfo.processInfo.environment["STEIN_TEST_APP_BUNDLE"] {
            XCTAssertTrue(LoginAgent.hasPayload(at:URL(fileURLWithPath:path)))
        }
    }
}
