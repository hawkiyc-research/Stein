import SteinLocalization
import SwiftUI
import SteinCore

struct PermissionPanel: View {
    let status: PermissionStatus
    let count: Int
    let openManagement, openUpdater, openLogin: () -> Void

    static var unavailable: String {
        tr(.managementUnavailable)
    }

    private var managementDetail: String {
        switch status.management {
        case .unavailable: return Self.unavailable
        case .undetermined:
            return tr(.allowManagement)
        default:
            return tr(.managementHelp)
        }
    }

    private var backgroundDetail: String {
        if let notice = status.login, notice != .approval { return notice.text }
        return tr(.backgroundHelp)
    }

    private let appName = SteinComponent.application.displayName
    private let helperName = SteinComponent.updater.displayName

    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:10) {
                Image(nsImage:Art.parcel).resizable().interpolation(.none).scaledToFit()
                    .frame(width:40,height:30).accessibilityHidden(true)
                Text(count == 0 ? tr(.noSelection) :
                        tr(.monitorCount(count)))
                    .font(.system(size:18,weight:.bold))
            }.frame(maxWidth:.infinity).frame(height:58)
                .background(Color.gold.opacity(0.10))
            divider
            row(icon:"lock.shield.fill", name:appName + " · " + tr(.appManagement),
                detail:managementDetail, allowed:status.management == .allowed,
                failed:status.management == .unavailable, action:openManagement)
            if let updater = status.updater {
                divider
                row(icon:"arrow.triangle.2.circlepath", name:helperName + " · " + tr(.appManagement),
                    detail:updater == .unavailable
                        ? tr(.updaterUnavailable(helperName))
                        : tr(.updaterHelp(helperName, appName)),
                    allowed:updater == .allowed,failed:updater == .unavailable,action:openUpdater)
            }
            divider
            row(icon:"clock.arrow.circlepath", name:tr(.backgroundActivity),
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
        let title = reading ? tr(.checking) :
            allowed ? tr(.allowed) :
            failed ? tr(.unavailable) : tr(.notAllowed)
        return HStack(spacing:14) {
            Image(systemName:icon).font(.system(size:21,weight:.medium))
                .frame(width:42,height:42).foregroundStyle(Color.pine)
                .background(Color.pine.opacity(0.08),in:RoundedRectangle(cornerRadius:10))
                .accessibilityHidden(true)
            VStack(alignment:.leading,spacing:6) {
                HStack(spacing:10) {
                    Text(name).font(.system(size:16,weight:.bold))
                        .lineLimit(1).minimumScaleFactor(0.85)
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
                let label = retry ? tr(.retryRegistration) : tr(.openSettings)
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
