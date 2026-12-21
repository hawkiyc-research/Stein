import SwiftUI
import SteinCore

struct SteinView: View {
    @ObservedObject var model: Controller
    @ObservedObject private var permissions: PermissionMonitor

    init(model: Controller) {
        self.model = model
        self.permissions = model.permissions
    }

    @State private var now = Date()
    private var screen: Screen { model.screen }
    private var picking: Bool { screen == .picker }
    private var title: String {
        switch screen {
        case .home,.idle: return Bundle.main.object(forInfoDictionaryKey:"CFBundleDisplayName") as? String ?? "Stein"
        case .loading: return tr("讀取安裝清單","Reading inventory")
        case .checking: return tr("正在檢查更新","Checking for updates")
        case .picker: return tr("監控項目選擇","Items to monitor")
        case .paused: return tr("已暫停監控","Monitoring paused")
        case .selection: return tr("可用更新","Available updates")
        case .reminder: return tr("提醒時間","Remind me")
        case .progress: return tr("更新進度","Update progress")
        case .current: return tr("檢查完成","Check complete")
        case .error: return tr("無法完成操作","Unable to complete")
        }
    }
    private var subtitle: String {
        switch screen {
        case .home: return tr("Homebrew 更新管理","Homebrew updates")
        case .picker: return tr("已選取 \(model.checked.count) / \(model.monitorRows.count) 個項目",
                                "\(model.checked.count) of \(model.monitorRows.count) selected")
        case .selection: return tr("已選取 \(model.checked.count) 個項目","\(model.checked.count) selected")
        case .progress:
            if let key = model.pendingAuthorization, let current = model.batch.updates[key] {
                return tr("等待管理員授權","Waiting for authorization") + " · " + current.item.name
            }
            if model.batch.reopening { return tr("正在驗證並重開 App","Verifying and reopening apps") }
            if model.updating { return tr("正在處理更新","Working on your updates") }
            let n = model.batch.failures.count
            if n > 0 { return tr("\(n) 個項目更新失敗","Failed updates · \(n)") }
            if model.batch.needsAttention { return tr("部分項目需到終端機更新","Some items require Terminal") }
            if !model.batch.notices.isEmpty { return tr("處理完畢，請查看項目提示","Finished · Review the notices below") }
            return tr("本次更新已完成","Updates complete")
        default: return ""
        }
    }
    var body: some View {
        VStack(spacing:0) {
            Banner(title:title,subtitle:subtitle,compact:![Screen.selection,.progress,.picker].contains(screen))
            Surface { content }
                .padding(.horizontal,13).padding(.top,12)
            HStack(spacing:12) { buttons }.padding(.horizontal,18).frame(height:73)
        }
        .background(LinearGradient(colors:[.pine,.shade],startPoint:.topLeading,endPoint:.bottomTrailing))
        .environment(\.locale, Locale(identifier: model.usesChinese ? "zh-Hant" : "en"))
        .ignoresSafeArea()
        .task(id:screen) {
            guard screen == .reminder else { return }
            while !Task.isCancelled {
                now = Date()
                if model.reminder == .tonight && Reminder.tonight.deadline(at:now) == nil { model.reminder = .day }
                do { try await Task.sleep(for:.seconds(1)) } catch { break }
            }
        }
    }
    @ViewBuilder private var content: some View {
        switch screen {
        case .home:
            PermissionPanel(status:permissions.status, count:model.preferences.monitored?.count ?? 0,
                openManagement:permissions.openManagement, openUpdater:permissions.openUpdater, openLogin:permissions.openLogin)
                .id(model.usesChinese)
        case .paused:
            VStack(spacing:10) {
                Label(tr("未選取任何 Homebrew 項目","No Homebrew items selected"),systemImage:"pause.circle.fill")
                    .font(.title3.bold()).foregroundStyle(Color.pine)
                Text(tr("Stein 會在背景待命，直到你重新選取監控項目。\n這段期間不會檢查更新或詢問新安裝的項目。",
                        "Stein will stay idle in the background. Update checks and prompts for new installations will resume when you select items to monitor."))
                    .font(.system(size:14)).multilineTextAlignment(.center).lineSpacing(3)
                    .lineLimit(4)
            }.padding(.horizontal,22)
        case .loading,.checking:
            ProgressView().controlSize(.regular).tint(.pine)
        case .current:
            Label(tr("沒有需要更新的 App／套件","No apps or packages need updating"),systemImage:"checkmark.circle.fill")
                .font(.title3.bold()).foregroundStyle(Color.pine).padding()
        case .picker,.selection: selectionList
        case .progress: progressList
        case .reminder:
            Picker(tr("下次提醒","Next reminder"),selection:$model.reminder) {
                ForEach(Reminder.allCases,id:\.rawValue) { option in
                    Text(option.title).tag(option)
                        .disabled(option == .tonight && option.deadline(at:now) == nil)
                }
            }.pickerStyle(.menu).labelsHidden().frame(maxWidth:365).controlSize(.large)
                .environment(\.colorScheme,.light).padding(14)
        case .error:
            ScrollView {
                Text(model.warning).textSelection(.enabled).font(.body)
                    .frame(maxWidth:.infinity,alignment:.leading).padding()
            }
        case .idle: EmptyView()
        }
    }
    @ViewBuilder private var buttons: some View {
        switch screen {
        case .home:
            secondary(tr("選擇程式要監控的項目","Select Items to Monitor"),model.picker)
            Spacer()
            primary(tr("檢查更新","Check for Updates"),model.checkManually).disabled(!model.preferences.enabled || !permissions.canProceed)
        case .picker,.selection:
            secondary(tr("全選","Select All")) {
                model.checked = picking ? Set(model.monitorRows.map(\.id)) : model.selectable
            }
            secondary(tr("全不選","Deselect All")) { model.checked = [] }
            Spacer()
            if picking { primary(tr("確定","OK"),model.confirmPicker) }
            else {
                secondary(tr("取消","Cancel"),model.postpone).keyboardShortcut(.cancelAction)
                Button { model.startUpgrade() } label: {
                    HStack(spacing:7) { Text(tr("更新","Update")); Image(systemName:"chevron.up.2").fontWeight(.heavy) }
                }.buttonStyle(SteinButtonStyle(primary:true)).keyboardShortcut(.defaultAction).disabled(model.checked.isDisjoint(with:model.selectable) || !permissions.canProceed)
            }
        case .progress:
            if !model.updating && model.batch.needsAttention {
                if !model.batch.failures.isEmpty {
                    Button(tr("重試失敗項目","Retry Failed Items")) { model.startUpgrade(retry:true) }
                        .buttonStyle(SteinButtonStyle(primary:true)).disabled(!permissions.canProceed)
                }
                secondary(tr("稍後處理","Handle Later"),model.handleLater)
            }
            Spacer()
            primary(tr("確定","OK"),model.closeMessage).disabled(model.updating || model.batch.needsAttention)
        case .reminder:
            Spacer()
            primary(tr("確定","OK")) { model.finishReminder(model.reminder) }
        case .current,.error,.paused:
            Spacer()
            primary(tr("確定","OK"),model.closeMessage)
        default: Spacer()
        }
    }
    private func primary(_ title:String,_ action:@escaping ()->Void) -> some View {
        Button(title,action:action).buttonStyle(SteinButtonStyle(primary:true)).keyboardShortcut(.defaultAction)
    }
    private func secondary(_ title:String,_ action:@escaping ()->Void) -> some View {
        Button(title,action:action).buttonStyle(SteinButtonStyle())
    }
    private var selectionList: some View {
        VStack(spacing:0) {
            HStack {
                Text(tr("項目","Item")).padding(.leading,picking ? 63 : 82)
                Spacer()
                column(tr("目前版本","Installed"))
                if !picking { column(tr("最新版本","Latest")) }
            }.font(.system(size:16,weight:.bold)).padding(.horizontal,16).frame(height:45)
            separator
            ScrollView {
                LazyVStack(spacing:0) {
                    if picking {
                        ForEach(0..<4,id:\.self) { n in
                            let group = model.monitorRows.filter { $0.item.group == n }
                            if !group.isEmpty {
                                let label = [tr("應用程式與其他 Cask","Apps and other casks"),tr("直接安裝的 Formula","Requested formulae"),
                                             tr("相依套件","Dependencies"),tr("未分類","Unclassified")][n]
                                Text(label + "  ·  \(group.count)").font(.system(size:13,weight:.bold))
                                    .frame(maxWidth:.infinity,alignment:.leading).padding(.horizontal,22)
                                    .frame(height:28).background(Color.pine.opacity(0.09))
                                ForEach(group) { row($0) }
                            }
                        }
                    } else {
                        ForEach(model.updateRows) { row($0) }
                    }
                }
            }
            if !model.warning.isEmpty { alert(model.warning) }
            if !picking { accessNotice }
        }.padding(.vertical,5)
    }
    private func column(_ text: String) -> some View {
        Text(text).lineLimit(1).minimumScaleFactor(0.7).frame(width:145,alignment:.trailing).help(text)
    }
    private var separator: some View { Rectangle().fill(Color.pine.opacity(0.75)).frame(height:1).padding(.horizontal,14) }
    private func row(_ entry: ProductRow) -> some View {
        let item = entry.item
        let target = entry.latest
        let manual = !picking && model.manualIDs.contains(item.id)
        let marked = model.checked.contains(item.id) && !manual
        return VStack(spacing:0) {
            Button {
                if marked { model.checked.remove(item.id) } else { model.checked.insert(item.id) }
            } label: {
                HStack(spacing:12) {
                    Image(systemName:manual ? "lock.fill" : marked ? "checkmark.square.fill" : "square")
                        .font(.system(size:22,weight:.semibold)).symbolRenderingMode(.palette)
                        .foregroundStyle(marked ? Color.white : Color.ink.opacity(0.55), Color(red:0.04,green:0.47,blue:0.23))
                    PackageIcon(item:item,side:picking ? 30 : 43)
                    VStack(alignment:.leading,spacing:1) {
                        Text(item.name).font(.system(size:picking ? 15 : 18,weight:.semibold))
                            .lineLimit(1).truncationMode(.middle)
                        if item.tap != "homebrew/core" && item.tap != "homebrew/cask" || item.pinned {
                            Text((item.pinned ? tr("已鎖定 · ","Pinned · ") : "") + item.tap).font(.caption).lineLimit(1)
                        }
                    }
                    Spacer(minLength:2)
                    column(item.version)
                    if !picking { column(target == "latest" ? tr("未提供版本號","Unversioned") : target ?? tr("已是最新","Current")) }
                }
                .font(.system(size:picking ? 14 : 16,weight:.medium,design:.monospaced))
                .padding(.horizontal,20).frame(height:picking ? 45 : 61).contentShape(Rectangle())
            }.buttonStyle(.plain).help(item.argument + " · " + item.version + (target.map{" → " + $0} ?? ""))
                .disabled(manual)
                .accessibilityValue(manual ? tr("需要 sudo 權限","Requires sudo") : marked ? tr("已勾選","Checked") : tr("未勾選","Unchecked"))
            if let child = entry.updater {
                HStack(spacing:12) {
                    Image(systemName:"arrow.turn.down.right").accessibilityHidden(true)
                    Text(SteinComponent.updater.displayName).fontWeight(.medium)
                    Spacer()
                    column(child.version)
                    if !picking { column(entry.updaterLatest ?? tr("已是最新","Current")) }
                }.padding(.leading,73).padding(.trailing,20).padding(.bottom,9)
                    .font(.system(size:13,design:.monospaced)).foregroundStyle(Color.pine)
                    .accessibilityElement(children:.combine)
            }
            if manual { terminalInstructions(item) }
            if !picking && model.authorizationIDs.contains(item.id) {
                Label(tr("需要 sudo 權限，更新時可能會要求輸入 Mac 密碼。",
                         "Requires sudo. You may be asked for your Mac password during the upgrade."),
                      systemImage:"lock.shield")
                    .font(.system(size:13,weight:.semibold)).foregroundStyle(Color.bronze)
                    .padding(.horizontal,21).padding(.bottom,8)
            }
            separator.opacity(0.5)
        }
    }
    private func terminalInstructions(_ item: Item) -> some View {
        VStack(alignment:.leading,spacing:5) {
            Label(ManualUpdate.explanation,systemImage:"terminal")
                .font(.system(size:13,weight:.semibold)).foregroundStyle(Color.bronze)
                .fixedSize(horizontal:false,vertical:true)
            if let command = ManualUpdate.command(for:item) {
                Text(command).font(.system(size:13,weight:.medium,design:.monospaced))
                    .foregroundStyle(Color.ink).textSelection(.enabled).fixedSize(horizontal:false,vertical:true)
            }
        }.frame(maxWidth:.infinity,alignment:.leading)
            .padding(10).background(Color.bronze.opacity(0.09),in:RoundedRectangle(cornerRadius:7))
            .padding(.horizontal,15).padding(.bottom,8)
    }
    @ViewBuilder private var accessNotice: some View {
        let status = permissions.status
        if !status.ready && status.management != .checking {
            HStack(spacing:10) {
                Label(tr("請確認所列權限","Check the listed permissions"),systemImage:"lock.fill")
                Spacer()
                if status.management != .allowed {
                    Button(tr("App 管理","App Management"),action:permissions.openManagement)
                }
                if let value = status.updater, value != .allowed {
                    Button(SteinComponent.updater.displayName,action:permissions.openUpdater)
                }
                if let notice = status.login, notice != .incomplete {
                    Button(notice == .approval ? tr("背景執行","Background") : tr("重試登錄","Retry Registration"),
                           action:permissions.openLogin)
                }
            }.font(.system(size:13,weight:.semibold)).foregroundStyle(Color.bronze)
                .buttonStyle(.bordered).environment(\.colorScheme,.light)
                .padding(.horizontal,12).padding(.vertical,7)
                .background(Color.gold.opacity(0.18),in:RoundedRectangle(cornerRadius:7))
                .padding(.horizontal,14).padding(.vertical,4)
            if status.login == .incomplete || status.management == .unavailable {
                alert(status.login == .incomplete ? LoginAgent.Notice.incomplete.text : PermissionPanel.unavailable)
            } else if screen == .progress, model.batch.updates.values.contains(where:{ $0.item.component != nil }),
                      status.management != .allowed || status.updater.map({ $0 != .allowed }) == true {
                alert(tr("新版可能需要重新授權。若開關已開啟，請離開再進入「App 管理」，確認新版的權限。",
                         "The new version may need approval. If the switch is already on, reopen App Management and check the new version."))
            }
        }
    }
    private var progressList: some View {
        VStack(spacing:0) {
            HStack {
                Text(tr("項目","Item")).padding(.leading,56)
                Spacer()
                Text(tr("更新狀態","Update status")).frame(width:247,alignment:.leading)
            }.font(.system(size:16,weight:.bold)).padding(.horizontal,18).frame(height:43)
            separator
            ScrollView {
                LazyVStack(spacing:0) {
                    ForEach(model.batch.order,id:\.self) { key in
                        if let update = model.batch.updates[key], let status = model.batch.states[key] {
                            let parents = model.batch.parents[key]?.sorted().joined(separator:", ")
                            HStack(spacing:13) {
                                PackageIcon(item:update.item,side:35)
                                VStack(alignment:.leading,spacing:2) {
                                    Text(update.item.name).font(.system(size:16,weight:.semibold))
                                    if let parents { Text(tr("隨 \(parents) 升級","Required by \(parents)")).font(.caption) }
                                    if !update.target.isEmpty { Text(update.item.version + " → " + update.target).font(.caption.monospacedDigit()) }
                                }.lineLimit(2)
                                Spacer()
                                if model.pendingAuthorization == key {
                                    Label(tr("等待管理員授權","Waiting for authorization"),systemImage:"lock.shield")
                                        .foregroundStyle(Color.bronze).font(.headline).frame(width:247,alignment:.leading)
                                } else {
                                    statusLabel(status).frame(width:247,alignment:.leading)
                                }
                            }.padding(.horizontal,20).padding(.vertical,7)
                            if status == .manual { terminalInstructions(update.item) }
                            if let error = status.failure {
                                Text(error).foregroundStyle(Color.rust).textSelection(.enabled)
                                    .frame(maxWidth:.infinity,alignment:.leading).padding(.horizontal,21).padding(.bottom,8)
                            }
                            if let note = model.batch.notices[key] {
                                Text(note).foregroundStyle(Color.bronze).textSelection(.enabled)
                                    .frame(maxWidth:.infinity,alignment:.leading).padding(.horizontal,21).padding(.bottom,8)
                            }
                            separator.opacity(0.55)
                        }
                    }
                }
            }
            if !model.updating && (!model.batch.failures.isEmpty ||
                    model.batch.updates.values.contains(where:{ $0.item.component != nil })) { accessNotice }
            if let key = model.pendingAuthorization, let update = model.batch.updates[key] {
                HStack(spacing:12) {
                    VStack(alignment:.leading,spacing:3) {
                        Label(update.item.name,systemImage:"lock.shield").lineLimit(1).font(.headline)
                        Text(tr("也可以點選 Dock 中的 SteinAskPass。","You can also click SteinAskPass in the Dock."))
                            .font(.callout).fixedSize(horizontal:false,vertical:true)
                    }
                    Spacer()
                    Button(tr("重新顯示授權視窗","Show Authorization Window")) {
                        model.authorizationWindows.reveal()
                    }.buttonStyle(SteinButtonStyle(primary:true))
                }.padding(.horizontal,16).padding(.vertical,9)
                    .background(Color.gold.opacity(0.17),in:RoundedRectangle(cornerRadius:8))
                    .padding(.horizontal,12).padding(.bottom,4)
            } else if model.batch.states.values.contains(.waiting) {
                alert(tr("正在等待 App 與背景程序退出，最多 \(Policy.quitTimeoutText) 秒。","Waiting up to \(Policy.quitTimeoutText) seconds for apps and background processes to exit."))
            } else if !model.updating && !model.batch.failures.isEmpty {
                alert(model.batch.ids(.manual).isEmpty
                      ? tr("請先處理上方的問題，再重試失敗項目。","Resolve the issues above before retrying failed items.")
                      : tr("重試會略過需要 sudo 的項目，請另行在終端機更新。","Retry skips items requiring sudo. Update those separately in Terminal."))
            }
        }.padding(.vertical,5)
    }
    @ViewBuilder private func statusLabel(_ status: UpdateStatus) -> some View {
        switch status {
        case .waiting,.working,.preparing:
            HStack { ProgressView().controlSize(.small); Text(status.title) }.font(.headline)
        default:
            let icon = status == .verified ? "checkmark.circle.fill" : status.failure != nil ? "xmark.circle.fill" :
                status == .manual ? "terminal" : status == .protected ? "lock.fill" : "clock"
            Label(status.title, systemImage:icon).font(.headline)
                .foregroundStyle(status == .verified ? Color.pine : status.failure != nil ? .rust : .bronze)
        }
    }
    private func alert(_ message:String) -> some View {
        ScrollView {
            Label(message,systemImage:"exclamationmark.triangle.fill")
                .font(.system(size:13,weight:.medium)).frame(maxWidth:.infinity,alignment:.leading)
                .textSelection(.enabled)
        }.frame(height:message.count < 68 ? 19 : 43).padding(8).foregroundStyle(Color.bronze)
            .background(Color.gold.opacity(0.22),in:RoundedRectangle(cornerRadius:6)).padding(.horizontal,14).padding(.vertical,4)
    }
}

struct PackageIcon: View {
    let item: Item
    let side: CGFloat
    var body: some View {
        let app = item.paths.first(where: { $0.hasSuffix(".app") })
        Group {
            if let sprite = Art.artwork[item.token] {
                Image(nsImage:sprite).resizable().interpolation(.none).scaledToFit()
            } else if let app {
                Image(nsImage:NSWorkspace.shared.icon(forFile:app)).resizable().interpolation(.high).scaledToFit()
            } else {
                Image(nsImage:Art.parcel).resizable().interpolation(.none).scaledToFit()
            }
        }
        .frame(width:side*1.7,height:side).accessibilityHidden(true)
    }
}
