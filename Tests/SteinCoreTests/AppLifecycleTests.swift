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
                     hash: UInt8 = 1, signer: Data? = nil) -> ClosedApp {
        ClosedApp(path:path,identifier:id,executable:path + "/Contents/MacOS/A",build:build,
                  version:build,team:team,hash:Data([hash]),signingID:signingID,signerSHA256:signer)
    }

    func testNestedUIAndHelpersAreNotAdditionalSessions() {
        let item = Item(kind:.cask,token:"a",version:"1",paths:[path])
        let parent = instance()
        let helper = instance(12,root:path + "/Contents/MacOS/Nested.app")
        XCTAssertEqual(AppSessions.classify([parent,helper,instance(13,root:helper.path)],item:item),.active([parent]))
        XCTAssertEqual(AppSessions.classify([helper],item:item),.none)
        XCTAssertEqual(AppSessions.classify([parent,instance(21)],item:item),.active([parent,instance(21)]))
        XCTAssertEqual(AppSessions.classify([parent,instance(12,root:"/Applications/Copy.app")],item:item),.ambiguous)
        XCTAssertNotEqual(AppSessions.active([parent]),AppSessions.active([instance(started:456)]))
        XCTAssertEqual(AppSessions.classify([],item:item),.none)
    }

    func testApprovalCannotExpandOrFollowReusedPIDs() {
        let first = instance(), second = instance(22)
        let approved = QuitApproval(owners:[first,second],family:[11:first.started!,22:second.started!])
        XCTAssertTrue(approved.permits(.active([second]),processes:[22:second.started!]))
        XCTAssertTrue(approved.permits(.none,processes:[:]))
        XCTAssertFalse(approved.permits(.active([first,instance(23)]),processes:[:]))
        XCTAssertFalse(approved.permits(.active([instance(started:333)]),processes:[:]))
        XCTAssertFalse(approved.permits(.none,processes:[22:Date(timeIntervalSince1970:333)]))
        XCTAssertFalse(approved.permits(.none,processes:[989:first.started!]))
        XCTAssertFalse(approved.permits(.ambiguous,processes:[:]))
    }

    func testSiblingsAndEmbeddedCandidatesHaveExactBoundaries() {
        let base = "/Applications/abc.app"
        let item = Item(kind:.cask,token:"abc",version:"1",paths:[base])
        for name in ["abc_helper_0.app","abc_helper_1.app","abc Helper (Renderer).app","abc.app/Contents/Helpers/X.app"] {
            XCTAssertEqual(item.helperHost(for:"/Applications/" + name),base)
        }
        for path in ["/Other/abc_helper_0.app","/Applications/abcd_helper_1.app","/Applications/abc_editor.app",
                     "/Applications/abc.app.copy/Contents/X.app","/Applications/abc_helper_1.app/More.app"] {
            XCTAssertNil(item.helperHost(for:path))
        }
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

    func testTeamIDTakesPrecedenceOverTheCertificate() {
        let leaf = Data(repeating:1,count:32)
        let before = app(signer:leaf)
        XCTAssertTrue(before.accepts(app(hash:2,signer:Data(repeating:2,count:32)),upgraded:true))
        for team: String? in ["OTHER",nil,""] {
            let changed = app(team:team,hash:2,signer:leaf)
            XCTAssertFalse(before.accepts(changed,upgraded:true))
            XCTAssertFalse(changed.accepts(before,upgraded:true))
        }
        XCTAssertFalse(app(team:"",signer:leaf).accepts(app(team:"",hash:2,signer:leaf),upgraded:true))
    }

    func testTeamlessUpdateRequiresTheSameLeafAndAppIdentity() throws {
        let leaf = Data(repeating:1,count:32)
        let before = app(team:nil,signer:leaf)
        let after = app(team:nil,build:"2",hash:2,signer:leaf)
        XCTAssertTrue(before.accepts(after,upgraded:true))
        XCTAssertFalse(before.accepts(after,upgraded:false))
        XCTAssertTrue(before.accepts(before,upgraded:false))
        for invalid in [app(team:nil,hash:2,signer:Data(repeating:2,count:32)),
                        app(team:nil,hash:2),app(id:"other",team:nil,hash:2,signer:leaf),
                        app("/Applications/Copy.app",team:nil,hash:2,signer:leaf),
                        app(team:nil,signingID:"other",hash:2,signer:leaf)] {
            XCTAssertFalse(before.accepts(invalid,upgraded:true))
        }
        let malformed = Data([1])
        XCTAssertFalse(app(team:nil,signer:malformed).accepts(app(team:nil,hash:2,signer:malformed),upgraded:true))
        // A handoff can cross Stein versions. Missing data cannot authorize a different build.
        let saved = try JSONEncoder().encode(before)
        let restored = try JSONDecoder().decode(ClosedApp.self,from:saved)
        XCTAssertTrue(restored.accepts(after,upgraded:true))
        let old = try JSONDecoder().decode(ClosedApp.self,from:JSONEncoder().encode(app(team:nil)))
        XCTAssertNil(old.signerSHA256)
        XCTAssertFalse(old.accepts(after,upgraded:true))
    }

    func testUserOrInstallerRelaunchDoesNotCreateASecondInstance() {
        XCTAssertEqual(LaunchDecision.decide(app(),sessions:.none,idle:true),.open)
        XCTAssertEqual(LaunchDecision.decide(app(),sessions:.none,idle:false),.uncertain)
        XCTAssertEqual(LaunchDecision.decide(app(),sessions:.active([instance(666),instance(123)]),idle:false),.alreadyRunning)
        XCTAssertEqual(LaunchDecision.decide(app(),sessions:.ambiguous,idle:false),.uncertain)
        XCTAssertEqual(LaunchDecision.decide(app(),sessions:.active([instance(root:"/Applications/Copy.app")]),idle:true),.uncertain)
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
