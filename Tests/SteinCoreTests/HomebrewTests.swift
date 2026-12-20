import XCTest
@testable import SteinCore

private actor Commands: Executing {
    private(set) var invocations: [[String]] = []
    let respond: @Sendable ([String]) throws -> Output
    nonisolated let canAuthorize: Bool
    init(canAuthorize: Bool = false, respond: @escaping @Sendable ([String]) throws -> Output) {
        self.canAuthorize = canAuthorize
        self.respond = respond
    }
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
            if args == ["info","--json=v2","--cask","sample"] {
                return result(#"{"casks":[{"token":"sample","tap":"homebrew/cask","artifacts":[{"app":["Sample.app"]}]}]}"#)
            }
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
        XCTAssertEqual(calls.count,4)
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
            if args == ["info","--json=v2","--cask","sample"] {
                return result(#"{"casks":[{"token":"sample","tap":"homebrew/cask","artifacts":[{"app":["Sample.app"]}]}]}"#)
            }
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
            if args == ["info","--json=v2","--cask","sample"] {
                return result(#"{"casks":[{"token":"sample","tap":"homebrew/cask","artifacts":[{"app":["Sample.app"]}]}]}"#)
            }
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

    func testReceiptDetectsOnlyElevatedUninstallSteps() {
        let rule = ["executable":"/Library/Example/uninstall.sh","sudo":true] as [String:Any]
        XCTAssertTrue(ManualUpdate.elevatedRemoval([["uninstall":[["script":rule,"pkgutil":["example"]]]]]))
        XCTAssertTrue(ManualUpdate.elevatedRemoval([["uninstall":["early_script":[rule]]]]))
        XCTAssertFalse(ManualUpdate.elevatedRemoval([["zap":[["script":rule]]],["uninstall":[["quit":["example.app"]]]]]))
        XCTAssertFalse(ManualUpdate.elevatedRemoval([["uninstall":[["script":["sudo":false]]]]]))
    }

    func testRequiredVersusConditionalInstallSteps() throws {
        func requires(_ value: String) throws -> Bool {
            let data = #"{"casks":[{"token":"sample","tap":"homebrew/cask","artifacts":[{"postflight_steps":[{"steps":[{"type":"symlink","sudo":\#(value)}]}]}]}]}"#
            return try ManualUpdate.elevatedInstall(Data(data.utf8),for:cask)
        }
        XCTAssertTrue(try requires("true"))
        XCTAssertFalse(try requires(#""if_needed""#))
        XCTAssertFalse(try requires("false"))
        XCTAssertTrue(ManualUpdate.elevatedRemoval([
            ["uninstall_preflight_steps":[["steps":[["type":"run","sudo":true]]]]]
        ]))
    }

    func testAuthorizedCaskCanBeSelectedPreviewedAndUpgraded() async throws {
        let commands = Commands(canAuthorize:true) { args in
            switch args.first {
            case "outdated": return result(#"{"formulae":[],"casks":[{"name":"sample","current_version":"2"}]}"#,1)
            case "info": return result(#"{"casks":[{"token":"sample","tap":"homebrew/cask","artifacts":[{"pkg":["Example.pkg"]}]}]}"#)
            case "deps": return result()
            case "upgrade": return args.contains("--dry-run") ? result("==> Would upgrade 1 outdated package:\nsample 1 -> 2") : result()
            default: throw SteinError("Unexpected command")
            }
        }
        let brew = Homebrew(inventory:inventory,process:commands)
        let report = try await brew.check([cask],refresh:false)
        XCTAssertEqual(report.needsAuthorization,[cask.id])
        XCTAssertTrue(report.manual.isEmpty)
        let update = try XCTUnwrap(report.updates.first)
        let plan = try await brew.preview(update,installed:[cask])
        try await brew.apply(plan.root)
        let calls = await commands.invocations
        XCTAssertEqual(calls.last,["upgrade","--cask","--greedy","sample"])
        XCTAssertEqual(calls.filter { $0.first == "upgrade" && !$0.contains("--dry-run") }.count,1)
    }

    func testNewPkgOrInstallerRequiresManualUpdateWithoutQuitOrUpgrade() async throws {
        for artifact in [#"{"pkg":["Example.pkg"]}"#, #"{"installer":[{"script":{"sudo":true}}]}"#] {
            let commands = Commands { args in
                guard args == ["info","--json=v2","--cask","sample"] else { throw SteinError("Unexpected action") }
                return result(#"{"casks":[{"token":"sample","tap":"homebrew/cask","artifacts":[\#(artifact)]}]}"#)
            }
            let brew = Homebrew(inventory:inventory,process:commands)
            let report = try await brew.authorization(in:[Update(cask,"2"),Update(foo,"2")])
            XCTAssertEqual(report.manual,[cask.id])
            do {
                _ = try await brew.preview(Update(cask,"2"),installed:[cask])
                XCTFail("Unexpected approval")
            } catch is AdministratorRequired {}
            let calls = await commands.invocations
            XCTAssertEqual(calls.count,2)
            XCTAssertTrue(calls.allSatisfy { $0.first == "info" })
        }
    }

    func testOldUninstallerPreventsEvenDryRunAndCommandIsOnlyText() async throws {
        let input = Item(kind:.cask,token:"fuse-t",version:"1.2.7",elevatedRemoval:true)
        let commands = Commands { _ in throw SteinError("Unexpected action") }
        do {
            _ = try await Homebrew(inventory:inventory,process:commands).preview(Update(input,"1.2.9"),installed:[input])
            XCTFail("Unexpected approval")
        } catch is AdministratorRequired {}
        let calls = await commands.invocations
        XCTAssertTrue(calls.isEmpty)
        XCTAssertEqual(ManualUpdate.command(for:input),"brew upgrade --cask fuse-t")
        XCTAssertEqual(ManualUpdate.command(for:other),"brew upgrade --formula studio/tools/other")
        XCTAssertNil(ManualUpdate.command(for:Item(token:"bad;example",version:"1")))
        XCTAssertNil(ManualUpdate.command(for:Item(token:"--help",version:"1")))
        XCTAssertNil(ManualUpdate.command(for:Item(token:"sample",tap:"org/tap$(x)",version:"1")))
    }

    func testRuntimeSudoIsDistinctFromOrdinaryErrors() async throws {
        for text in ["sudo: a terminal is required to read the password", "sudo: a password is required",
                     "sudo is unavailable or disabled by HOMEBREW_NO_SUDO.", "The pkg artifact requires sudo"] {
            XCTAssertTrue(result("",1,error:text).upgradeFailure is AdministratorRequired)
        }
        XCTAssertFalse(result("",1,error:"curl: (28) download timeout").upgradeFailure is AdministratorRequired)
        XCTAssertFalse(result("",1,error:"Permission denied").upgradeFailure is AdministratorRequired)
        let commands = Commands { _ in result("",1,error:"sudo: a terminal is required to read the password") }
        do {
            try await Homebrew(inventory:inventory,process:commands).apply(Update(cask,"2"))
            XCTFail("Unexpected success")
        } catch is AdministratorRequired {}
    }

    func testUncertainMetadataIsNotMisreportedAsSudo() async throws {
        let commands = Commands { _ in result(#"{"casks":[{"token":"x","tap":"wrong/tap","artifacts":[]}]}"#) }
        let brew = Homebrew(inventory:inventory,process:commands)
        let report = try await brew.authorization(in:[Update(cask,"2")])
        XCTAssertTrue(report.manual.isEmpty)
        XCTAssertFalse(report.issues.isEmpty)
        do {
            _ = try await brew.preview(Update(cask,"2"),installed:[cask])
            XCTFail("Metadata did not match")
        } catch { XCTAssertFalse(error is AdministratorRequired) }
    }

    func testLocalCaskMetadataOnly() async throws {
        guard ProcessInfo.processInfo.environment["STEIN_LOCAL_CHECK"] == "1" else { throw XCTSkip("Opt-in cask check") }
        let inventory = try Inventory.locate()
        let items = try await inventory.read()
        let selected = items.filter { $0.kind == .cask }.map { Update($0,"latest") }
        let brew = Homebrew(inventory:inventory)
        let report = try await brew.authorization(in:selected)
        XCTAssertTrue(report.issues.isEmpty,report.issues.joined())
        print("Read-only cask checks",selected.count,"manual",selected.filter { report.manual.contains($0.id) }.map(\.item.token))
    }

    func testRegularChecksWakeAndRetryKeepOriginalDeadline() {
        let start = Date(timeIntervalSince1970:100)
        let zone = TimeZone(secondsFromGMT:0)!
        var schedule = CheckSchedule(now:start, in:zone)
        schedule.completed(at:start,failed:false,in:zone)
        let ten = Date(timeIntervalSince1970:36000)
        XCTAssertEqual(schedule.next(deadlines:[:],now:start,in:zone),ten)
        let due = start.addingTimeInterval(3600)
        let reminder = [foo.id:due]
        let wake = start.addingTimeInterval(3000)
        XCTAssertEqual(schedule.next(deadlines:reminder,now:wake,in:zone),due)
        // A separately requested check fails before the reminder is due.
        schedule.completed(at:wake,failed:true,in:zone)
        XCTAssertEqual(schedule.next(deadlines:reminder,now:wake,in:zone),due)
        schedule.completed(at:due,failed:true,in:zone)
        XCTAssertEqual(schedule.next(deadlines:reminder,now:due,in:zone),ten)
        schedule.completed(at:due,failed:false,in:zone)
        XCTAssertEqual(schedule.next(deadlines:reminder,now:due,in:zone),due)
        XCTAssertEqual(Policy.quitTimeout,90)
    }
}
