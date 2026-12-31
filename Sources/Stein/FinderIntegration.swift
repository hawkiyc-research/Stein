import Foundation
import SteinCore

/// Finder and Quick Look may outlive the containing app. Only their declared
/// extension executables are exempt. A worker in the same bundle still counts.
enum FinderIntegration {
    private static let points: Set<String> = [
        "com.apple.FinderSync", "com.apple.quicklook.preview", "com.apple.quicklook.thumbnail"
    ]

    static func canRemain(_ executable: String, in item: Item,
                          bundle: String? = nil, identifier: String? = nil) -> Bool {
        guard item.kind == .cask,
              let edge = executable.range(of:".appex/Contents/MacOS/",options:.backwards) else { return false }
        let plugIn = String(executable[..<edge.lowerBound]) + ".appex"
        let name = String(executable[edge.upperBound...])
        let folder = (plugIn as NSString).deletingLastPathComponent
        guard !name.isEmpty, !name.contains("/"), name != ".", name != "..",
              item.paths.contains(where:{ $0.hasSuffix(".app") && folder == $0 + "/Contents/PlugIns" }),
              bundle == nil || bundle == plugIn,
              URL(fileURLWithPath:executable).resolvingSymlinksInPath().path == executable,
              FileManager.default.isExecutableFile(atPath:executable) else { return false }

        // Read current metadata on each scan. Bundle caches may outlive a cask replacement.
        let plist = URL(fileURLWithPath:plugIn).appendingPathComponent("Contents/Info.plist")
        guard plist.resolvingSymlinksInPath().path == plist.path,
              let data = try? Data(contentsOf:plist),
              let fields = try? PropertyListSerialization.propertyList(from:data,format:nil) as? [String:Any],
              fields["CFBundlePackageType"] as? String == "XPC!",
              fields["CFBundleExecutable"] as? String == name,
              let id = fields["CFBundleIdentifier"] as? String, !id.isEmpty,
              identifier == nil || identifier == id,
              let info = fields["NSExtension"] as? [String:Any],
              let point = info["NSExtensionPointIdentifier"] as? String else { return false }
        return points.contains(point)
    }
}
