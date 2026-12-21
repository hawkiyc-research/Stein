import SwiftUI
import SteinCore

struct PermissionPanel: View {
    let status: PermissionStatus
    let count: Int
    let openManagement, openUpdater, openLogin: () -> Void

    static var unavailable: String {
        tr("無法確認 App 管理權限。請檢查系統設定，Stein 會再試一次。",
           "Stein can’t verify App Management. Check System Settings. Stein will retry.")
    }

    private var managementDetail: String {
        switch status.management {
        case .unavailable: return Self.unavailable
        case .undetermined:
            return tr("在「隱私權與安全性」的「App 管理」中允許 Stein。",
                      "Allow Stein in Privacy & Security → App Management.")
        default:
            return tr("允許 Stein 透過 Homebrew 更新你選取的 App。",
                      "Allow Stein to update the apps you select through Homebrew.")
        }
    }

    private var backgroundDetail: String {
        if let notice = status.login, notice != .approval { return notice.text }
        return tr("允許 Stein 在登入時啟動，並定期檢查更新。",
                  "Allow Stein to start at login and check for updates periodically.")
    }

    private let appName = SteinComponent.application.displayName
    private let helperName = SteinComponent.updater.displayName

    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:10) {
                Image(nsImage:Art.parcel).resizable().interpolation(.none).scaledToFit()
                    .frame(width:40,height:30).accessibilityHidden(true)
                Text(count == 0 ? tr("尚未選擇監控項目","No items selected for monitoring") :
                        tr("正在監控 \(count) 個項目","Monitoring \(count) items"))
                    .font(.system(size:18,weight:.bold))
            }.frame(maxWidth:.infinity).frame(height:58)
                .background(Color.gold.opacity(0.10))
            divider
            row(icon:"lock.shield.fill", name:appName + tr(" · App 管理"," · App Management"),
                detail:managementDetail, allowed:status.management == .allowed,
                failed:status.management == .unavailable, action:openManagement)
            if let updater = status.updater {
                divider
                row(icon:"arrow.triangle.2.circlepath", name:helperName + tr(" · App 管理"," · App Management"),
                    detail:updater == .unavailable
                        ? tr("請確認 macOS 允許開啟 \(helperName)，並檢查 Homebrew 安裝。",
                             "Check that macOS allows \(helperName) to open and verify its installation.")
                        : tr("允許 \(helperName) 在 \(appName) 結束後更新主程式。",
                             "Allow \(helperName) to update \(appName) after it quits."),
                    allowed:updater == .allowed,failed:updater == .unavailable,action:openUpdater)
            }
            divider
            row(icon:"clock.arrow.circlepath", name:tr("背景執行","Background Activity"),
                detail:backgroundDetail, allowed:status.login == nil,
                failed:status.login != nil && status.login != .approval,
                retry:status.login != nil && status.login != .approval,
                action:status.login == .incomplete ? nil : openLogin)
        }
    }

    private var divider: some View {
        Rectangle().fill(Color.pine.opacity(0.3)).frame(height:1).padding(.horizontal,19)
    }

    private func row(icon: String, name: String, detail: String, allowed: Bool, failed: Bool,
                     retry: Bool = false, action: (() -> Void)?) -> some View {
        let reading = status.management == .checking
        let color = reading ? Color.ink.opacity(0.64) : allowed ? Color.pine : failed ? Color.rust : Color.bronze
        let title = reading ? tr("確認中","Checking") :
            allowed ? tr("已允許","Allowed") :
            failed ? tr("無法確認","Unavailable") : tr("未允許","Not allowed")
        return HStack(spacing:14) {
            Image(systemName:icon).font(.system(size:21,weight:.medium))
                .frame(width:42,height:42).foregroundStyle(Color.pine)
                .background(Color.pine.opacity(0.08),in:RoundedRectangle(cornerRadius:10))
                .accessibilityHidden(true)
            VStack(alignment:.leading,spacing:6) {
                HStack(spacing:10) {
                    Text(name).font(.system(size:16,weight:.bold))
                    HStack(spacing:5) {
                        Circle().fill(reading ? .gray : allowed ? Color(red:0.04,green:0.55,blue:0.24) : failed ? .rust : .gold)
                            .frame(width:9,height:9).overlay(Circle().strokeBorder(color.opacity(0.45)))
                        Text(title).font(.system(size:12,weight:.semibold))
                    }.foregroundStyle(color).padding(.horizontal,8).padding(.vertical,3)
                        .background(color.opacity(0.09),in:Capsule())
                }
                Text(detail).font(.system(size:13)).foregroundStyle(Color.ink.opacity(0.83))
                    .lineLimit(3)
            }.frame(maxWidth:.infinity,alignment:.leading)
                .accessibilityElement(children:.combine)
            if !reading, !allowed, let action {
                let label = retry ? tr("重試登錄","Retry Registration") : tr("開啟設定","Open Settings")
                Button(action:action) {
                    HStack(spacing:6) {
                        Text(label)
                        Image(systemName:retry ? "arrow.clockwise" : "arrow.up.right").font(.system(size:12,weight:.bold))
                    }
                }.buttonStyle(SteinButtonStyle()).fixedSize()
                    .accessibilityLabel(Text(name + " · " + label))
            }
        }.padding(.horizontal,22).frame(maxHeight:.infinity)
    }
}
