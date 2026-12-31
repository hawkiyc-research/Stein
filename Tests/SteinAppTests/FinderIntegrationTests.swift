import Darwin
import XCTest
@testable import SteinCore
@testable import Stein

final class FinderIntegrationTests: XCTestCase {
    private func host(_ name: String = "Archive") throws -> (URL,Item) {
        let fm = FileManager.default
        let base = try fm.url(for:.itemReplacementDirectory,in:.userDomainMask,
                              appropriateFor:fm.temporaryDirectory,create:true).resolvingSymlinksInPath()
        addTeardownBlock { try FileManager.default.removeItem(at:base) }
        let root = base.appendingPathComponent(name + ".app")
        return (root,Item(kind:.cask,token:name.lowercased(),version:"1",paths:[root.path],bundleIDs:["test." + name]))
    }

    private func plugIn(_ host: URL, _ point: String, name: String, pid: Int32,
                        folder: String = "PlugIns") throws -> ProcessTable.Registration {
        let root = host.appendingPathComponent("Contents/\(folder)/\(name).appex")
        let binary = root.appendingPathComponent("Contents/MacOS/\(name)Task")
        let identifier = "test.extension." + name
        let fm = FileManager.default
        try fm.createDirectory(at:binary.deletingLastPathComponent(),withIntermediateDirectories:true)
        XCTAssertTrue(fm.createFile(atPath:binary.path,contents:Data(),attributes:[.posixPermissions:0o755]))
        let data = try PropertyListSerialization.data(fromPropertyList:[
            "CFBundleIdentifier":identifier, "CFBundleExecutable":binary.lastPathComponent,
            "CFBundlePackageType":"XPC!", "NSExtension":["NSExtensionPointIdentifier":point]
        ],format:.binary,options:0)
        try data.write(to:root.appendingPathComponent("Contents/Info.plist"))
        return .init(pid:pid,bundle:root,identifier:identifier,executable:binary,name:name)
    }

    func testDifferentHostsAndExtensionNames() throws {
        let (archive,a) = try host()
        let (photos,b) = try host("Photos")
        let menu = try plugIn(archive,"com.apple.FinderSync",name:"ContextMenu",pid:10)
        let preview = try plugIn(archive,"com.apple.quicklook.preview",name:"Renderer",pid:11)
        let thumb = try plugIn(photos,"com.apple.quicklook.thumbnail",name:"SmallImage",pid:12)
        let other = try plugIn(photos,"com.apple.FinderSync",name:"Overlay",pid:13)
        for app in [menu,preview,thumb,other] {
            let path = try XCTUnwrap(app.executable).path
            XCTAssertEqual([a,b].filter { FinderIntegration.canRemain(path,in:$0) }.count,1)
        }
        XCTAssertTrue(try ProcessTable.snapshot([a,b],registered:[menu,preview,thumb,other]).isEmpty)
    }

    func testMainAppAndWorkersStillBlockAlongsideFinder() throws {
        let (root,item) = try host()
        let menu = try plugIn(root,"com.apple.FinderSync",name:"Menu",pid:20)
        let sync = try plugIn(root,"com.apple.fileprovider-nonui",name:"Sync",pid:21)
        let outside = try plugIn(root,"com.apple.FinderSync",name:"Copy",pid:22,folder:"Helpers")
        let main = ProcessTable.Registration(pid:23,bundle:root,identifier:"test.Archive",
            executable:root.appendingPathComponent("Contents/MacOS/Archive"),name:"Archive")
        let worker = try XCTUnwrap(menu.bundle).appendingPathComponent("Contents/MacOS/Worker")
        XCTAssertTrue(FileManager.default.createFile(atPath:worker.path,contents:Data(),attributes:[.posixPermissions:0o755]))
        let child = ProcessTable.Registration(pid:24,bundle:menu.bundle,identifier:menu.identifier,
                                               executable:worker,name:"Worker")
        let hits = try ProcessTable.snapshot([item],registered:[menu,sync,outside,main,child])
        XCTAssertEqual(hits[item.id],["SyncTask (PID 21)","CopyTask (PID 22)","Archive.app (PID 23)","Worker (PID 24)"])
        XCTAssertFalse(FinderIntegration.canRemain(worker.path,in:item))
    }

    func testUncertainRegistrationAndChangedMetadataFailClosed() throws {
        let (root,item) = try host()
        let menu = try plugIn(root,"com.apple.FinderSync",name:"Context",pid:30)
        let path = try XCTUnwrap(menu.executable).path
        let bundle = try XCTUnwrap(menu.bundle)
        let unknown = ProcessTable.Registration(pid:31,bundle:bundle,identifier:menu.identifier,executable:nil,name:"Unknown")
        let mismatch = ProcessTable.Registration(pid:32,bundle:bundle,identifier:"different",executable:menu.executable,name:nil)
        let sameID = ProcessTable.Registration(pid:33,bundle:nil,identifier:"test.Archive",executable:nil,name:"Archive")
        let hits = try ProcessTable.snapshot([item],registered:[menu,unknown,mismatch,sameID])
        XCTAssertEqual(hits[item.id],["Unknown (PID 31)","ContextTask (PID 32)","Archive (PID 33)"])
        XCTAssertTrue(FinderIntegration.canRemain(path,in:item))
        try Data("invalid".utf8).write(to:bundle.appendingPathComponent("Contents/Info.plist"))
        XCTAssertFalse(FinderIntegration.canRemain(path,in:item))
        XCTAssertEqual(try ProcessTable.snapshot([item],registered:[menu])[item.id],["ContextTask (PID 30)"])
    }

    func testExtensionLinkedFromAnotherAppCannotQualify() throws {
        let (root,item) = try host()
        let (other,_) = try host("Other")
        let foreign = try plugIn(other,"com.apple.FinderSync",name:"Shared",pid:40)
        let link = root.appendingPathComponent("Contents/PlugIns/Shared.appex")
        try FileManager.default.createDirectory(at:link.deletingLastPathComponent(),withIntermediateDirectories:true)
        try FileManager.default.createSymbolicLink(at:link,withDestinationURL:try XCTUnwrap(foreign.bundle))
        XCTAssertFalse(FinderIntegration.canRemain(link.appendingPathComponent("Contents/MacOS/SharedTask").path,in:item))
    }

    @MainActor func testUpgradeRechecksForNewWorkersBeforeWriting() async throws {
        let (root,item) = try host()
        let menu = try plugIn(root,"com.apple.FinderSync",name:"Menu",pid:50)
        let worker = ProcessTable.Registration(pid:51,bundle:root,identifier:"test.Archive",
            executable:root.appendingPathComponent("Contents/Helpers/MenuTask"),name:"MenuTask")

        for extra in [nil,worker] {
            let service = TestCask(item)
            let ui = TestInteraction(service:service,menu:menu,lateWorker:extra)
            let result = await Upgrade(service:service,ui:ui).run([Update(item,"2")],monitored:[item.id])
            let changes = await service.writes
            XCTAssertEqual(changes,extra == nil ? 1 : 0)
            XCTAssertEqual(result.states[item.id],extra == nil ? .verified : .deferred)
            XCTAssertTrue(result.pendingReopens.isEmpty)
        }
    }

    // Only read already running processes. Never launch an extension or change its settings.
    func testLiveFinderPlugIns() throws {
        guard let pids = ProcessInfo.processInfo.environment["STEIN_TEST_EXTENSION_PIDS"] else {
            throw XCTSkip("Opt-in read-only check of specific extension processes")
        }
        for value in pids.split(separator:",") {
            let pid = try XCTUnwrap(Int32(value))
            var buffer = [CChar](repeating:0,count:4096)
            XCTAssertGreaterThan(proc_pidpath(pid,&buffer,4096),0)
            let path = String(cString:buffer)
            let edge = try XCTUnwrap(path.range(of:".app/Contents/PlugIns/",options:.backwards))
            let host = String(path[..<edge.lowerBound]) + ".app"
            let item = Item(kind:.cask,token:"example",version:"1",paths:[host])
            let raw = Item(token:"control",version:"1",paths:[host])
            let hits = try ProcessTable.snapshot([item,raw])
            let label = ProcessTable.label(pid:pid,executable:path)
            XCTAssertTrue(hits[raw.id]?.contains(label) == true)
            XCTAssertFalse(hits[item.id]?.contains(label) == true)
            print("Extension",host,label,"other blockers",hits[item.id]?.count ?? 0)
        }
    }

    // Opt in with a closed cask whose Finder or Quick Look plug-ins are still running.
    @MainActor func testResidentExtensionsWithoutRunningHost() async throws {
        guard let token = ProcessInfo.processInfo.environment["STEIN_TEST_EXTENSION_CASK"] else {
            throw XCTSkip("Opt-in read-only process check")
        }
        let inventory = try await Inventory.locate().read()
        let item = try XCTUnwrap(inventory.first { $0.kind == .cask && $0.token == token })
        let control = Item(token:"unfiltered",version:"1",paths:item.paths)
        let hits = try ProcessTable.snapshot([item,control])
        XCTAssertFalse((hits[control.id] ?? []).isEmpty, "No resident process to check")
        XCTAssertNil(hits[item.id])
        let busy = try await Controller().running(in:[item,control])
        XCTAssertEqual(busy,[control.id])
    }
}

// Exercise the real upgrade sequence with an in-memory receipt and no Homebrew writes.
private actor TestCask: UpgradeService {
    let item: Item
    private(set) var previews = 0
    private(set) var writes = 0

    init(_ item: Item) { self.item = item }
    func read() -> [Item] {
        writes == 0 ? [item] : [Item(kind:.cask,token:item.token,version:"2",paths:item.paths,bundleIDs:item.bundleIDs)]
    }
    func preview(_ update: Update, installed: [Item]) -> Plan {
        previews += 1
        return Plan(root:update,dependencies:[])
    }
    func apply(_ target: Update) { writes += 1 }
    func verify(_ change: Update, installed: [Item]) throws {
        XCTAssertEqual(installed.first?.version,change.target)
    }
}

@MainActor private final class TestInteraction: Interaction {
    let service: TestCask
    let menu: ProcessTable.Registration
    let lateWorker: ProcessTable.Registration?

    init(service: TestCask, menu: ProcessTable.Registration, lateWorker: ProcessTable.Registration?) {
        self.service = service
        self.menu = menu
        self.lateWorker = lateWorker
    }

    func running(in installed: [Item]) async throws -> Set<String> {
        var apps = [menu]
        if let lateWorker, await service.previews == 2 { apps.append(lateWorker) }
        return Set(try ProcessTable.snapshot(installed,registered:apps).keys)
    }
    func installationConflicts(in items: [Item]) async throws -> [String:String] { [:] }
    func progress(_ state: BatchResult) {}
    func allow(_ dependency: Update, for roots: [Update]) async -> Bool { XCTFail(); return false }
    func choices(for items: [Item], needed: @escaping @MainActor (Set<String>) -> Set<String>) async -> [String:ExitChoice] {
        XCTFail("A Finder plug-in should not trigger a quit prompt")
        return [:]
    }
    func quit(_ item: Item, approved: QuitApproval) async -> ExitOutcome { XCTFail(); return .refused }
    func reopen(_ requests: [ReopenRequest]) async -> [String:String] { XCTFail(); return [:] }
}
