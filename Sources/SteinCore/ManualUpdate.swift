import Foundation

struct AdministratorRequired: LocalizedError, Sendable {
    var errorDescription: String? { ManualUpdate.explanation }
}

public enum ManualUpdate {
    public static var explanation: String {
        tr("此項更新需要 sudo 權限。請自行在「終端機」執行下方指令，依 Homebrew 提示授權。",
           "This update requires sudo. Run the command in Terminal and authorize Homebrew when prompted.")
    }

    // Display text only. Never pass the generated string to a shell or elevate brew itself.
    public static func command(for item: Item) -> String? {
        let tap = item.tap.components(separatedBy:"/")
        guard tap.count == 2, tap.allSatisfy(Item.valid), Item.valid(item.token) else { return nil }
        var args = ["brew","upgrade",item.kind.option]
        if item.kind == .cask && item.version == "latest" { args.append("--greedy") }
        if item.isHead { args.append("--fetch-HEAD") }
        return (args + [item.argument]).joined(separator:" ")
    }

    private static func objects(_ value: Any?) -> [[String:Any]] {
        if let entry = value as? [String:Any] { return [entry] }
        return (value as? [Any] ?? []).compactMap { $0 as? [String:Any] }
    }

    // Optional "if_needed" steps are not a blanket sudo requirement.
    private static func elevatedSteps(_ artifact: [String:Any], names: [String]) -> Bool {
        names.contains { name in
            objects(artifact[name]).contains { group in
                objects(group["steps"]).contains { step in
                    step["sudo"] as? Bool == true || step["type"] as? String == "delete_keychain_certificate"
                }
            }
        }
    }

    // Only the old version's uninstall steps run during this upgrade. Ignore zap.
    static func elevatedRemoval(_ receipts: [[String:Any]]) -> Bool {
        receipts.contains { receipt in
            if elevatedSteps(receipt,names:["uninstall_preflight_steps","uninstall_postflight_steps"]) { return true }
            return objects(receipt["uninstall"]).contains { rule in
                ["script","early_script"].contains { key in
                    objects(rule[key]).contains { $0["sudo"] as? Bool == true }
                }
            }
        }
    }

    static func elevatedInstall(_ data: Data, for item: Item) throws -> Bool {
        guard let json = try JSONSerialization.jsonObject(with:data) as? [String:Any],
              let casks = json["casks"] as? [[String:Any]], casks.count == 1,
              let cask = casks.first, cask["token"] as? String == item.token,
              cask["tap"] as? String == item.tap, let artifacts = cask["artifacts"] as? [[String:Any]] else {
            throw SteinError(tr("無法確認套件的安裝規則，請重新檢查。","Cannot verify the cask installation rules. Check again."))
        }
        return artifacts.contains { artifact in
            if artifact["pkg"] != nil || artifact["keyboard_layout"] != nil
                || elevatedSteps(artifact,names:["preflight_steps","postflight_steps"]) { return true }
            return objects(artifact["installer"]).contains { rule in
                rule["sudo"] as? Bool == true || objects(rule["script"]).contains { $0["sudo"] as? Bool == true }
            }
        }
    }
}

extension Output {
    var upgradeFailure: Error {
        let message = (text + "\n" + errors).lowercased()
        let signals = ["sudo: a terminal is required","sudo: a password is required",
                       "sudo: no tty present","sudo: no askpass program","sudo is unavailable",
                       "requires sudo","requires `sudo`","sudo has been disabled"]
        if code != 0 && signals.contains(where:message.contains) { return AdministratorRequired() }
        return failure
    }
}

extension Homebrew {
    func needsTerminal(_ item: Item) async throws -> Bool {
        guard item.kind == .cask else { return false }
        if item.elevatedRemoval { return true }
        let info = try await process.run(["info","--json=v2","--cask",item.argument])
        guard info.code == 0 else { throw info.upgradeFailure }
        return try ManualUpdate.elevatedInstall(info.data,for:item)
    }

    // A failed metadata request must not hide other updates. Preview checks again before any quit.
    func authorization(in updates: [Update]) async throws -> (manual: Set<String>, issues: [String]) {
        let casks = updates.map(\.item).filter { $0.kind == .cask }
        let flags = try await boundedMap(casks,brew:true) { item -> Bool? in
            do { return try await self.needsTerminal(item) }
            catch is AdministratorRequired { return true }
            catch is CancellationError { throw CancellationError() }
            catch { return nil }
        }
        var manual = Set<String>()
        var issues = [String]()
        for (item, flag) in zip(casks,flags) {
            if flag == true { manual.insert(item.id) }
            if flag == nil {
                issues.append(item.name + tr(" 的授權需求尚未確認，更新前會再檢查。",
                                              " · Authorization requirements will be checked again before updating."))
            }
        }
        return (manual,issues)
    }
}
