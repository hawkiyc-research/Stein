import XCTest
@testable import SteinCore

private actor Commands: Executing {
    private(set) var invocations: [[String]] = []
    let respond: @Sendable ([String]) throws -> Output
    init(respond: @escaping @Sendable ([String]) throws -> Output) { self.respond = respond }
    func run(_ args: [String]) throws -> Output {
        invocations.append(args)
        return try respond(args)
    }
}

private func result(_ text: String = "", _ code: Int32 = 0, error: String = "") -> Output {
    Output(code: code, data: Data(text.utf8), errors: error)
}

final class HomebrewTests: XCTestCase {
    private let inventory = Inventory(prefix: URL(fileURLWithPath:"/example"))
    private let cask = Item(kind: .cask,token:"sample",version:"1")
    private let other = Item(token:"other",tap:"studio/tools",version:"1")
    private let foo = Item(token:"foo",version:"1")

    func testNoMonitoringDoesNotRunBrew() async throws {
        let commands = Commands { _ in throw SteinError("unexpected") }
        let scan = try await Homebrew(inventory:inventory,process:commands).check([])
        XCTAssertTrue(scan.checked.isEmpty)
        let calls = await commands.invocations
        XCTAssertTrue(calls.isEmpty)
    }

    func testRefreshAndNamedOutdatedExitCode() async throws {
        let commands = Commands { args in
            if args == ["update"] { return result() }
            if args == ["outdated","--json=v2","--cask","--greedy","sample"] {
                return result(#"{"formulae":[],"casks":[{"name":"sample","current_version":"2"}]}"#,1)
            }
            if args == ["outdated","--json=v2","--formula","studio/tools/other"] {
                return result(#"{"formulae":[],"casks":[]}"#)
            }
            throw SteinError("Unexpected command")
        }
        let scan = try await Homebrew(inventory:inventory,process:commands).check([other,cask])
        XCTAssertTrue(scan.issues.isEmpty)
        XCTAssertEqual(scan.checked,[other.id,cask.id])
        XCTAssertEqual(scan.updates,[Update(cask,"2")])
        let calls = await commands.invocations
        XCTAssertEqual(calls.first,["update"])
        XCTAssertEqual(calls.count,3)
    }

    func testBrokenTapDoesNotSuppressHealthyTarget() async throws {
        let commands = Commands { args in
            if args.contains("studio/tools/other") || args == ["update"] {
                return result("",1,error:"Error: curl: (28) Operation timed out")
            }
            return result(#"{"formulae":[{"name":"foo","current_version":"2"}],"casks":[]}"#,1)
        }
        let scan = try await Homebrew(inventory:inventory,process:commands).check([other,foo])
        XCTAssertEqual(scan.checked,[foo.id])
        XCTAssertEqual(scan.updates,[Update(foo,"2")])
        XCTAssertEqual(scan.issues.count,2)
    }

    func testPinnedAndMissingVersionsAreNotSuccesses() async throws {
        let commands = Commands { _ in
            result(#"{"formulae":[{"name":"other","current_version":"2","pinned":true},{"name":"foo"}],"casks":[]}"#,1)
        }
        let scan = try await Homebrew(inventory:inventory,process:commands).check([other,foo],refresh:false)
        XCTAssertTrue(scan.checked.isEmpty)
        XCTAssertEqual(scan.issues.count,2)
        XCTAssertTrue(scan.updates.isEmpty)
    }

    func testCaskPreviewCannotOmitNewDependency() async throws {
        let commands = Commands { args in
            if args == ["upgrade","--cask","--dry-run","--greedy","sample"] {
                return result("==> Would upgrade 1 outdated package:\nsample 1 -> 2")
            }
            if args == ["deps","--cask","--missing","sample"] { return result("newlib") }
            if args == ["install","--dry-run","--formula","newlib"] { return result() }
            throw SteinError("Unexpected command")
        }
        do {
            _ = try await Homebrew(inventory:inventory,process:commands).preview(Update(cask,"2"),installed:[cask])
            XCTFail("Unexpected approval")
        } catch { XCTAssertTrue(error.localizedDescription.contains("newlib")) }
    }

    func testCaskSupplementIncludesIndirectFormulaChangesForConsent() async throws {
        let commands = Commands { args in
            if args == ["upgrade","--cask","--dry-run","--greedy","sample"] {
                return result("==> Would upgrade 1 outdated package:\nsample 1 -> 2")
            }
            if args == ["deps","--cask","--missing","sample"] { return result("newlib") }
            if args == ["install","--dry-run","--formula","newlib"] {
                return result("==> Would install 1 formula:\nnewlib 4 (11MB)\n==> Would upgrade 1 dependency for newlib:\nfoo 1 -> 2")
            }
            throw SteinError("Unexpected command")
        }
        let plan = try await Homebrew(inventory:inventory,process:commands).preview(Update(cask,"2"),installed:[cask,foo])
        XCTAssertEqual(plan.dependencies.map(\.item.token),["newlib","foo"])
        XCTAssertEqual(plan.mayStayInstalled,[foo.id])
    }
    func testApplyOnlyPassesApprovedTargetAndKeepsTimeout() async {
        let commands = Commands { args in
            guard args == ["upgrade","--formula","studio/tools/other"] else { throw SteinError("Unexpected command") }
            return result("",1,error:"curl: (28) Operation timed out https://example.invalid/path")
        }
        do {
            try await Homebrew(inventory:inventory,process:commands).apply(Update(other,"2"))
            XCTFail("Unexpected success")
        } catch {
            XCTAssertTrue(error.localizedDescription.contains("curl: (28) Operation timed out"))
            XCTAssertFalse(error.localizedDescription.contains("example.invalid"))
        }
    }

    func testRegularChecksWakeAndRetryKeepOriginalDeadline() {
        let start = Date(timeIntervalSince1970:100)
        var schedule = CheckSchedule()
        schedule.completed(at:start,failed:false)
        XCTAssertEqual(schedule.next(deadlines:[:],wake:false,now:start),start.addingTimeInterval(21600))
        let due = start.addingTimeInterval(3600)
        let reminder = [foo.id:due]
        let wake = start.addingTimeInterval(3000)
        XCTAssertEqual(schedule.next(deadlines:reminder,wake:true,now:wake),wake)
        schedule.completed(at:wake,failed:true)
        XCTAssertEqual(schedule.next(deadlines:reminder,wake:false,now:wake),due)
        schedule.completed(at:due,failed:true)
        XCTAssertEqual(schedule.next(deadlines:reminder,wake:false,now:due),due.addingTimeInterval(21600))
        schedule.completed(at:due,failed:false)
        XCTAssertEqual(schedule.next(deadlines:reminder,wake:false,now:due),due)
        XCTAssertEqual(Policy.quitTimeout,60)
    }
}
