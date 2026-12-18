import XCTest
@testable import SteinCore

final class AppLifecycleTests: XCTestCase {
    private let path = "/Applications/A.app"
    private let bundleID = "example.A"
    private func instance(_ pid: Int32 = 11, root: String? = nil, started: Double = 123) -> AppInstance {
        AppInstance(pid:pid,started:Date(timeIntervalSince1970:started),path:root ?? path,
                    identifier:bundleID,executable:(root ?? path) + "/Contents/MacOS/A")
    }
    private func app(_ path: String = "/Applications/A.app", id: String = "example.A",
                     team: String? = "TEAM", signingID: String = "example.A", build: String = "1",
                     hash: UInt8 = 1) -> ClosedApp {
        ClosedApp(path:path,identifier:id,executable:path + "/Contents/MacOS/A",build:build,
                  version:build,team:team,hash:Data([hash]),signingID:signingID)
    }

    func testNestedUIAndHelpersAreNotAdditionalSessions() {
        let item = Item(kind:.cask,token:"a",version:"1",paths:[path])
        let parent = instance()
        let helper = instance(12,root:path + "/Contents/MacOS/Nested.app")
        XCTAssertEqual(AppSessions.classify([parent,helper,instance(13,root:helper.path)],item:item),.single(parent))
        XCTAssertEqual(AppSessions.classify([helper],item:item),.none)
        XCTAssertEqual(AppSessions.classify([parent,instance(21)],item:item),.ambiguous)
        XCTAssertEqual(AppSessions.classify([parent,instance(12,root:"/Applications/Copy.app")],item:item),.ambiguous)
        XCTAssertNotEqual(AppSessions.single(parent),AppSessions.single(instance(started:456)))
        XCTAssertEqual(AppSessions.classify([],item:item),.none)
    }

    func testUnchangedOriginalVersusNewVersion() {
        XCTAssertTrue(app().accepts(app(),upgraded:false))
        XCTAssertFalse(app().accepts(app(build:"2",hash:2),upgraded:false))
        XCTAssertFalse(app().accepts(app(hash:9),upgraded:false))
        XCTAssertTrue(app().accepts(app(build:"2",hash:2),upgraded:true))
        XCTAssertFalse(app(team:nil).accepts(app(team:nil,hash:2),upgraded:true))
        for invalid in [app(id:"other"),app("/Applications/Copy.app"),app(team:"OTHER"),app(signingID:"other")] {
            XCTAssertFalse(app().accepts(invalid,upgraded:true))
        }
        XCTAssertNil(ClosedApp.capture(instance(root:"/not-an-app/missing.app")))
    }

    func testUserOrInstallerRelaunchDoesNotCreateASecondInstance() {
        XCTAssertEqual(LaunchDecision.decide(app(),sessions:.none,idle:true),.open)
        XCTAssertEqual(LaunchDecision.decide(app(),sessions:.none,idle:false),.uncertain)
        XCTAssertEqual(LaunchDecision.decide(app(),sessions:.single(instance(666)),idle:false),.alreadyRunning)
        XCTAssertEqual(LaunchDecision.decide(app(),sessions:.ambiguous,idle:false),.uncertain)
        XCTAssertEqual(LaunchDecision.decide(app(),sessions:.single(instance(root:"/Applications/Copy.app")),idle:true),.uncertain)
    }

    func testValidationKeepsMissingRecordsAligned() async throws {
        let item = Item(kind:.cask,token:"a",version:"1",paths:[path])
        let requests = (0..<15).map { i in
            ReopenRequest(item:item, original:app("/missing/Example\(i).app"), upgraded:false)
        }
        let records = try await ReopenRequest.validate(requests)
        XCTAssertEqual(records.count,requests.count)
        XCTAssertTrue(records.allSatisfy { $0 == nil })
    }

    func testInstalledAppVerificationDoesNotLaunchAnything() async throws {
        guard ProcessInfo.processInfo.environment["STEIN_TEST_LOCAL_DOCKER"] == "1" else { throw XCTSkip("Opt-in signature check") }
        let path = "/Applications/Docker.app"
        let app = AppInstance(pid:123,started:nil,path:path,identifier:"com.docker.docker",
                              executable:path + "/Contents/MacOS/com.docker.backend")
        let original = try XCTUnwrap(ClosedApp.capture(app))
        XCTAssertNotNil(original.validated(upgraded:false))
        XCTAssertTrue(original.stillInstalled())
        XCTAssertNil(ClosedApp.capture(instance(root:path)))
    }
}
