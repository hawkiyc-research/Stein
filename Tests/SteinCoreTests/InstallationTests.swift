import XCTest
@testable import SteinCore

final class InstallationTests: XCTestCase {
    func testOnlyDistinctInstalledCopiesOfPrimaryBundleBlockUpdates() async throws {
        let fm = FileManager.default
        let base = try fm.url(for:.itemReplacementDirectory,in:.userDomainMask,
                              appropriateFor:fm.temporaryDirectory,create:true).resolvingSymlinksInPath()
        let id = "app.stein.installation-test." + UUID().uuidString
        func fixture(_ name: String, _ identifier: String) throws -> URL {
            let root = base.appendingPathComponent(name + ".app",isDirectory:true)
            try fm.createDirectory(at:root.appendingPathComponent("Contents/MacOS"),withIntermediateDirectories:true)
            let data = try PropertyListSerialization.data(fromPropertyList:[
                "CFBundleIdentifier":identifier,"CFBundleExecutable":"Test"
            ],format:.xml,options:0)
            try data.write(to:root.appendingPathComponent("Contents/Info.plist"))
            let exec = root.appendingPathComponent("Contents/MacOS/Test")
            XCTAssertTrue(fm.createFile(atPath:exec.path,contents:Data(),attributes:[.posixPermissions:0o755]))
            return root
        }
        let primary = try fixture("Primary",id)
        let other = try fixture("Another",id)
        let different = try fixture("Different",id + ".helper")
        let stale = base.appendingPathComponent("Stale.app")
        let link = base.appendingPathComponent("Link.app")
        try fm.createSymbolicLink(at:link,withDestinationURL:primary)
        let item = Item(kind:.cask,token:"test",version:"1",paths:[primary.path],bundleIDs:[id,id + ".helper"])
        let normal = try await Installations.conflicts(in:[item],running:[id:[link]]) { _ in
            [primary,link,different,stale]
        }
        XCTAssertTrue(normal.isEmpty)
        let copies = try await Installations.conflicts(in:[item],running:[:]) { _ in [other,link,stale] }
        let warning = try XCTUnwrap(copies[item.id])
        XCTAssertTrue(warning.contains(primary.path))
        XCTAssertTrue(warning.contains(other.path))
        XCTAssertFalse(warning.contains(stale.path))
        let live = try await Installations.conflicts(in:[item],running:[id:[other]]) { _ in [] }
        XCTAssertEqual(live,copies)
    }
}
