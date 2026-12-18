import XCTest
import SteinAuthorization
@testable import SteinCore

final class AuthorizationTests: XCTestCase {
    private let args = ["upgrade","--cask","--greedy","fuse-t"]
    private let tool = "/Example/Stein.app/Contents/MacOS/SteinAskPass"

    func testOnlyInteractiveUpgradesReceiveTheValidatedHelper() throws {
        let inherited = ["SUDO_ASKPASS":"/unrelated",AskPass.package:"other",AskPass.session:"stale"]
        for readOnly in [["update"],["outdated","--json=v2"],["upgrade","--dry-run","--cask","fuse-t"],
                         ["info","fuse-t"],["upgrade","--cask","--debug"],["upgrade","--cask","bad\nname"]] {
            var env = inherited
            XCTAssertNil(try UpgradeAuthorization.configure(&env,args:readOnly,validatedTool:tool))
            XCTAssertEqual(env,["HOMEBREW_NO_SUDO":"1"])
        }
        var disabled = ["HOMEBREW_NO_SUDO":"1"]
        XCTAssertNil(try UpgradeAuthorization.configure(&disabled,args:args,validatedTool:tool))
        var absent = inherited
        XCTAssertNil(try UpgradeAuthorization.configure(&absent,args:args,validatedTool:nil))
        XCTAssertNil(absent["SUDO_ASKPASS"])
        var env = inherited
        let job = try XCTUnwrap(UpgradeAuthorization.configure(&env,args:args,validatedTool:tool))
        XCTAssertNil(env["HOMEBREW_NO_SUDO"])
        XCTAssertEqual(env["SUDO_ASKPASS"],tool)
        XCTAssertEqual(env[AskPass.package],"fuse-t")
        XCTAssertEqual(env[AskPass.parent],String(getpid()))
        XCTAssertEqual(env.count,4)
        XCTAssertNoThrow(try job.finish())
    }

    func testCancellationChannelIsScopedToOneUpgradeAndReportsUnavailableSeparately() throws {
        var env = [String:String]()
        let first = try XCTUnwrap(UpgradeAuthorization.configure(&env,args:args,validatedTool:tool))
        let id = try XCTUnwrap(env[AskPass.session])
        let connection = try XCTUnwrap(AuthorizationSignal.attach(id))
        let next = try XCTUnwrap(UpgradeAuthorization.configure(&env,args:args,validatedTool:tool))
        XCTAssertNotEqual(env[AskPass.session],id)
        connection.stop(.cancelled)
        XCTAssertThrowsError(try first.finish()) { XCTAssertTrue($0 is AuthorizationCancelled) }
        XCTAssertNil(AuthorizationSignal.attach(id))
        XCTAssertNoThrow(try next.finish())
        next.signal.stop(.unavailable)
        XCTAssertThrowsError(try next.finish()) { XCTAssertTrue($0 is AdministratorRequired) }
        XCTAssertNil(AuthorizationSignal.attach(UUID().uuidString))
    }

    func testCancellationWarningIsPresentInBothLanguages() {
        XCTAssertEqual(AskPass.warning(chinese:true),"使用者取消授權時，Homebrew 可能已經開始移除舊版或安裝相依套件。")
        XCTAssertTrue(AskPass.warning(chinese:false).contains("installing dependencies"))
        XCTAssertFalse(AskPass.validateTool(tool))
        XCTAssertTrue(AskPass.isDescendant(getpid(),of:getppid()))
        XCTAssertFalse(AskPass.isDescendant(getppid(),of:getpid()))
    }

    func testDirectLaunchCannotDisplayAPromptOrReturnInput() throws {
        let bundle = Bundle(for:Self.self).bundleURL.deletingLastPathComponent()
        let project = URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let candidates = [bundle,project.appendingPathComponent(".build/debug")].map {
            $0.appendingPathComponent("SteinAskPass")
        }
        let url = try XCTUnwrap(candidates.first { FileManager.default.isExecutableFile(atPath:$0.path) })
        let task = Process()
        var env = [String:String]()
        let job = try XCTUnwrap(UpgradeAuthorization.configure(&env,args:args,validatedTool:url.path))
        task.executableURL = url
        task.environment = env
        task.standardInput = FileHandle.nullDevice
        let output = Pipe()
        task.standardOutput = output
        try task.run()
        task.waitUntilExit()
        XCTAssertNotEqual(task.terminationStatus,0)
        XCTAssertTrue(output.fileHandleForReading.readDataToEndOfFile().isEmpty)
        XCTAssertThrowsError(try job.finish()) { XCTAssertTrue($0 is AdministratorRequired) }
    }
}
