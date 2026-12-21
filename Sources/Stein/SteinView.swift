import SteinLocalization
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
        case .loading: return tr(.readingInventory)
        case .checking: return tr(.checkingUpdates)
        case .picker: return tr(.itemsToMonitor)
        case .paused: return tr(.monitoringPaused)
        case .selection: return tr(.availableUpdates)
        case .reminder: return tr(.reminderTitle)
        case .progress: return tr(.progressTitle)
        case .current: return tr(.checkComplete)
        case .error: return tr(.unableToComplete)
        }
    }
    private var subtitle: String {
        switch screen {
        case .home: return tr(.homeSubtitle)
        case .picker: return tr(.selectionFraction(model.checked.count, model.monitorRows.count))
        case .selection: return tr(.selectionCount(model.checked.count))
        case .progress:
            if let key = model.pendingAuthorization, let current = model.batch.updates[key] {
                return tr(.waitingForAuthorization) + " · " + current.item.name
            }
            if model.batch.reopening { return tr(.verifyingApps) }
            if model.updating { return tr(.updatingBatch) }
            let n = model.batch.failures.count
            if n > 0 { return tr(.failedCount(n)) }
            if model.batch.needsAttention { return tr(.terminalRequired) }
            if !model.batch.notices.isEmpty { return tr(.reviewNotices) }
            return tr(.updatesComplete)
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
        .environment(\.locale, Locale(identifier: model.interfaceLanguage.code))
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
                .id(model.interfaceLanguage)
        case .paused:
            VStack(spacing:10) {
                Label(tr(.noHomebrewItems),systemImage:"pause.circle.fill")
                    .font(.title3.bold()).foregroundStyle(Color.pine)
                Text(tr(.idleHelp))
                    .font(.system(size:14)).multilineTextAlignment(.center).lineSpacing(3)
                    .lineLimit(4)
            }.padding(.horizontal,22)
        case .loading,.checking:
            ProgressView().controlSize(.regular).tint(.pine)
        case .current:
            Label(tr(.noUpdates),systemImage:"checkmark.circle.fill")
                .font(.title3.bold()).foregroundStyle(Color.pine).padding()
        case .picker,.selection: selectionList
        case .progress: progressList
        case .reminder:
            Picker(tr(.nextReminder),selection:$model.reminder) {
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
            secondary(tr(.selectItems),model.picker)
            Spacer()
            primary(tr(.checkUpdates),model.checkManually).disabled(!model.preferences.enabled || !permissions.canProceed)
        case .picker,.selection:
            secondary(tr(.selectAll)) {
                model.checked = picking ? Set(model.monitorRows.map(\.id)) : model.selectable
            }
            secondary(tr(.deselectAll)) { model.checked = [] }
            Spacer()
            if picking { primary(tr(.ok),model.confirmPicker) }
            else {
                secondary(tr(.cancel),model.postpone).keyboardShortcut(.cancelAction)
                Button { model.startUpgrade() } label: {
                    HStack(spacing:7) { Text(tr(.update)); Image(systemName:"chevron.up.2").fontWeight(.heavy) }
                }.buttonStyle(SteinButtonStyle(primary:true)).keyboardShortcut(.defaultAction).disabled(model.checked.isDisjoint(with:model.selectable) || !permissions.canProceed)
            }
        case .progress:
            if !model.updating && model.batch.needsAttention {
                if !model.batch.failures.isEmpty {
                    Button(tr(.retryFailed)) { model.startUpgrade(retry:true) }
                        .buttonStyle(SteinButtonStyle(primary:true)).disabled(!permissions.canProceed)
                }
                secondary(tr(.handleLater),model.handleLater)
            }
            Spacer()
            primary(tr(.ok),model.closeMessage).disabled(model.updating || model.batch.needsAttention)
        case .reminder:
            Spacer()
            primary(tr(.ok)) { model.finishReminder(model.reminder) }
        case .current,.error,.paused:
            Spacer()
            primary(tr(.ok),model.closeMessage)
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
                Text(tr(.item)).padding(.leading,picking ? 63 : 82)
                Spacer()
                column(tr(.installed))
                if !picking { column(tr(.latest)) }
            }.font(.system(size:16,weight:.bold)).padding(.horizontal,16).frame(height:45)
            separator
            ScrollView {
                LazyVStack(spacing:0) {
                    if picking {
                        ForEach(0..<4,id:\.self) { n in
                            let group = model.monitorRows.filter { $0.item.group == n }
                            if !group.isEmpty {
                                let label = [tr(.appsAndCasks),tr(.requestedFormulae),
                                             tr(.dependencies),tr(.unclassified)][n]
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
                            Text((item.pinned ? tr(.pinnedPrefix) : "") + item.tap).font(.caption).lineLimit(1)
                        }
                    }
                    Spacer(minLength:2)
                    column(item.version)
                    if !picking { column(target == "latest" ? tr(.unversioned) : target ?? tr(.current)) }
                }
                .font(.system(size:picking ? 14 : 16,weight:.medium,design:.monospaced))
                .padding(.horizontal,20).frame(height:picking ? 45 : 61).contentShape(Rectangle())
            }.buttonStyle(.plain).help(item.argument + " · " + item.version + (target.map{" → " + $0} ?? ""))
                .disabled(manual)
                .accessibilityValue(manual ? tr(.requiresSudo) : marked ? tr(.checked) : tr(.unchecked))
            if let child = entry.updater {
                HStack(spacing:12) {
                    Image(systemName:"arrow.turn.down.right").accessibilityHidden(true)
                    Text(SteinComponent.updater.displayName).fontWeight(.medium)
                    Spacer()
                    column(child.version)
                    if !picking { column(entry.updaterLatest ?? tr(.current)) }
                }.padding(.leading,73).padding(.trailing,20).padding(.bottom,9)
                    .font(.system(size:13,design:.monospaced)).foregroundStyle(Color.pine)
                    .accessibilityElement(children:.combine)
            }
            if manual { terminalInstructions(item) }
            if !picking && model.authorizationIDs.contains(item.id) {
                Label(tr(.sudoHelp),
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
                Label(tr(.checkPermissions),systemImage:"lock.fill")
                Spacer()
                if status.management != .allowed {
                    Button(tr(.appManagement),action:permissions.openManagement)
                }
                if let value = status.updater, value != .allowed {
                    Button(SteinComponent.updater.displayName,action:permissions.openUpdater)
                }
                if let notice = status.login, notice != .incomplete {
                    Button(notice == .approval ? tr(.background) : tr(.retryRegistration),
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
                alert(tr(.reauthorize))
            }
        }
    }
    private var progressList: some View {
        VStack(spacing:0) {
            HStack {
                Text(tr(.item)).padding(.leading,56)
                Spacer()
                Text(tr(.updateStatus)).frame(width:247,alignment:.leading)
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
                                    if let parents { Text(tr(.requiredBy(parents))).font(.caption) }
                                    if !update.target.isEmpty { Text(update.item.version + " → " + update.target).font(.caption.monospacedDigit()) }
                                }.lineLimit(2)
                                Spacer()
                                if model.pendingAuthorization == key {
                                    Label(tr(.waitingForAuthorization),systemImage:"lock.shield")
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
                        Text(tr(.dockHint))
                            .font(.callout).fixedSize(horizontal:false,vertical:true)
                    }
                    Spacer()
                    Button(tr(.showAuthorization)) {
                        model.authorizationWindows.reveal()
                    }.buttonStyle(SteinButtonStyle(primary:true))
                }.padding(.horizontal,16).padding(.vertical,9)
                    .background(Color.gold.opacity(0.17),in:RoundedRectangle(cornerRadius:8))
                    .padding(.horizontal,12).padding(.bottom,4)
            } else if model.batch.states.values.contains(.waiting) {
                alert(tr(.waitingForExit(Policy.quitTimeoutText)))
            } else if !model.updating && !model.batch.failures.isEmpty {
                alert(model.batch.ids(.manual).isEmpty
                      ? tr(.beforeRetry)
                      : tr(.retryManual))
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
