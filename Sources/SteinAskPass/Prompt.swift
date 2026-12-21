import SteinLocalization
import AppKit
import Darwin
import SteinAuthorization

// Reveal only while pressed. The overlay never owns a second editable copy.
@MainActor private final class RevealView: NSView {
    weak var field: NSSecureTextField?
    override func draw(_ dirtyRect: NSRect) {
        NSColor.textBackgroundColor.setFill()
        bounds.fill()
        (field?.stringValue as NSString?)?.draw(at:NSPoint(x:5,y:4),
            withAttributes:[.font:NSFont.monospacedSystemFont(ofSize:14,weight:.regular),
                            .foregroundColor:NSColor.textColor])
    }
}

// AppKit owns the secure field and its editor. No text binding crosses into Stein.
@MainActor private final class Background: NSView {
    static let ink = NSColor(srgbRed:0.03,green:0.15,blue:0.10,alpha:1)
    static let cream = NSColor(srgbRed:1,green:0.974,blue:0.9,alpha:1)
    static let gold = NSColor(srgbRed:1,green:0.73,blue:0.18,alpha:1)

    override func draw(_ dirtyRect: NSRect) {
        NSGradient(starting:Self.ink,ending:NSColor(srgbRed:0.025,green:0.26,blue:0.17,alpha:1))?
            .draw(in:bounds,angle:90)
        Self.gold.setFill()
        NSRect(x:0,y:250,width:bounds.width,height:2).fill()
        Self.cream.setFill()
        NSBezierPath(roundedRect:NSRect(x:14,y:66,width:bounds.width-28,height:171),
                     xRadius:10,yRadius:10).fill()
    }
}

@MainActor private class ActionButton: NSButton {
    static let titleFont = NSFont.systemFont(ofSize:14,weight:.bold)
    var primary = false
    override func draw(_ dirtyRect: NSRect) {
        let highlight = primary && isEnabled
        let bg = highlight ? Background.gold : Background.ink
        let edge = highlight ? Background.cream : NSColor(srgbRed:0.62,green:0.79,blue:0.65,alpha:1)
        let path = NSBezierPath(roundedRect:bounds.insetBy(dx:1,dy:1),xRadius:7,yRadius:7)
        (isEnabled ? bg : .darkGray).setFill()
        path.fill()
        edge.setStroke()
        path.stroke()
        if isHighlighted { NSColor.black.withAlphaComponent(0.18).setFill(); path.fill() }
        let text = NSAttributedString(string:title,attributes:[
            .font:Self.titleFont,
            .foregroundColor:highlight ? Background.ink : Background.cream])
        text.draw(at:NSPoint(x:(bounds.width-text.size().width)/2,y:(bounds.height-text.size().height)/2))
    }
}

@MainActor private final class RevealButton: ActionButton {
    weak var overlay: RevealView?
    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(nil)
        overlay?.isHidden = false
        overlay?.needsDisplay = true
        defer {
            overlay?.isHidden = true
            window?.makeFirstResponder(overlay?.field)
        }
        super.mouseDown(with:event)
    }
}

@MainActor private final class Prompt: NSObject, NSTextFieldDelegate, NSWindowDelegate, NSApplicationDelegate {
    var onReady: (() -> Void)?
    var onFinish: ((Bool) -> Void)?
    let window = NSWindow(contentRect:NSRect(x:0,y:0,width:564,height:338),
                          styleMask:[.titled,.closable],backing:.buffered,defer:false)
    let field = NSSecureTextField(frame:NSRect(x:32,y:87,width:373,height:30))
    let overlay = RevealView(frame:.zero)
    let confirm = ActionButton(frame:NSRect(x:440,y:15,width:108,height:36))

    init(item: String, language: Language) {
        super.init()
        window.title = "SteinAskPass · " + item
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.level = .normal
        window.delegate = self
        window.tabbingMode = .disallowed
        window.collectionBehavior = [.managed, .participatesInCycle]
        let contents = Background(frame:NSRect(x:0,y:0,width:564,height:338))
        window.contentView = contents
        func label(_ text: String, frame: NSRect, color: NSColor, font: NSFont) {
            let line = NSTextField(wrappingLabelWithString:text)
            line.frame = frame
            line.textColor = color
            line.font = font
            line.isSelectable = false
            contents.addSubview(line)
        }
        let icon = NSImageView(frame:NSRect(x:17,y:264,width:62,height:62))
        if let url = Bundle.main.url(forResource:"Mug",withExtension:"png") { icon.image = NSImage(contentsOf:url) }
        #if DEBUG
        if icon.image == nil { icon.image = NSImage(contentsOfFile:"Design/SteinAskPass-D.png") }
        #endif
        contents.addSubview(icon)
        label(language.text(.authTitle),
              frame:NSRect(x:93,y:293,width:451,height:30),color:Background.cream,font:.systemFont(ofSize:21,weight:.bold))
        let name = NSTextField(labelWithString:item)
        name.frame = NSRect(x:93,y:266,width:451,height:22)
        name.lineBreakMode = .byTruncatingMiddle
        name.toolTip = item
        name.textColor = Background.gold
        name.font = .monospacedSystemFont(ofSize:15,weight:.semibold)
        contents.addSubview(name)
        label(language.text(.authorizationWarning),frame:NSRect(x:32,y:175,width:500,height:48),
              color:NSColor(srgbRed:0.56,green:0.1,blue:0.04,alpha:1),font:.systemFont(ofSize:14,weight:.bold))
        label(language.text(.passwordInfo),
              frame:NSRect(x:32,y:125,width:500,height:47),color:Background.ink,font:.systemFont(ofSize:14))
        field.placeholderString = language.text(.password)
        field.font = .systemFont(ofSize:15)
        field.bezelStyle = .roundedBezel
        field.appearance = NSAppearance(named:.aqua)
        field.delegate = self
        field.isAutomaticTextCompletionEnabled = false
        let revealTitle = language.text(.reveal)
        let textWidth = (revealTitle as NSString).size(withAttributes:[.font:ActionButton.titleFont]).width
        let width = max(118, ceil(textWidth) + 20)
        let reveal = RevealButton(frame:NSRect(x:532-width,y:86,width:width,height:33))
        reveal.title = revealTitle
        field.frame.size.width = reveal.frame.minX - field.frame.minX - 9
        overlay.frame = field.frame
        reveal.setButtonType(.momentaryPushIn)
        overlay.field = field
        overlay.isHidden = true
        reveal.overlay = overlay
        let cancel = ActionButton(frame:NSRect(x:320,y:15,width:108,height:36))
        cancel.title = language.text(.cancel)
        cancel.keyEquivalent = "\u{1b}"
        cancel.target = self
        cancel.action = #selector(cancelEntry)
        confirm.title = language.text(.confirm)
        confirm.primary = true
        confirm.keyEquivalent = "\r"
        confirm.target = self
        confirm.action = #selector(confirmEntry)
        confirm.isEnabled = false
        for view in [field,overlay,reveal,cancel,confirm] as [NSView] { contents.addSubview(view) }
        window.initialFirstResponder = field
        window.center()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        window.makeKeyAndOrderFront(nil)
        onReady?()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        // A Dock click must not create another field, process or sudo request.
        window.makeKeyAndOrderFront(nil)
        return false
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        if !window.isKeyWindow { window.makeKeyAndOrderFront(nil) }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        cancelEntry()
        return .terminateCancel
    }

    @objc private func cancelEntry() { onFinish?(false) }
    @objc private func confirmEntry() {
        guard confirm.isEnabled else { return }
        onFinish?(true)
    }
    func windowShouldClose(_ sender: NSWindow) -> Bool { cancelEntry(); return false }

    func controlTextDidBeginEditing(_ obj: Notification) {
        guard let editor = field.currentEditor() as? NSTextView else { return }
        editor.allowsUndo = false
        editor.isAutomaticTextReplacementEnabled = false
        editor.isContinuousSpellCheckingEnabled = false
    }

    func controlTextDidChange(_ obj: Notification) {
        confirm.isEnabled = ((field.currentEditor() as? NSTextView)?.textStorage?.length ?? 0) > 0
        confirm.needsDisplay = true
    }

    func clear() {
        field.abortEditing()
        field.stringValue = ""
    }

    // Only the sudo-created pipe ever receives the response. Use a bounded locked
    // staging area, erase it on every path, and exit instead of reusing this process.
    func submit(to receiver: pid_t) -> Bool {
        window.makeFirstResponder(nil)
        return withUnsafeTemporaryAllocation(of:UInt8.self,capacity:1024) { storage in
            guard let bytes = storage.baseAddress, mlock(bytes,storage.count) == 0 else { return false }
            defer {
                _ = memset_s(bytes,storage.count,0,storage.count)
                munlock(bytes,storage.count)
            }
            var count = 0
            for byte in field.stringValue.utf8 {
                guard count < storage.count - 1, byte != 0, byte != 10, byte != 13 else { return false }
                bytes[count] = byte
                count += 1
            }
            clear()
            guard count > 0, getppid() == receiver else { return false }
            bytes[count] = 10
            return Darwin.write(STDOUT_FILENO,bytes,count + 1) == count + 1
        }
    }
}

@main private enum SteinAskPass {
    #if DEBUG
    // This path captures an empty, noninteractive window. It never reads or sends input.
    @MainActor private static func preview(_ destination: String) -> Never {
        NSApplication.shared.setActivationPolicy(.accessory)
        let sample = Prompt(item:"fuse-t",language: Language.current)
        sample.field.isEditable = false
        sample.field.isSelectable = false
        let window = sample.window
        window.ignoresMouseEvents = true
        window.displayIfNeeded()
        guard let view = window.contentView, let bitmap = view.bitmapImageRepForCachingDisplay(in:view.bounds)
        else { _exit(2) }
        for button in view.subviews.compactMap({ $0 as? ActionButton }) {
            let width = (button.title as NSString).size(withAttributes:[.font:ActionButton.titleFont]).width
            guard width + 12 <= button.bounds.width else { _exit(5) }
        }
        guard sample.overlay.frame == sample.field.frame else { _exit(6) }
        view.cacheDisplay(in:view.bounds,to:bitmap)
        guard let data = bitmap.representation(using:.png,properties:[:]) else { _exit(3) }
        do { try data.write(to:URL(fileURLWithPath:destination),options:.withoutOverwriting) }
        catch { _exit(4) }
        _exit(0)
    }
    #endif

    @MainActor static func main() {
        #if DEBUG
        if CommandLine.arguments.dropFirst().first == "--preview-empty-authorization",
           let destination = CommandLine.arguments.last, destination.hasSuffix(".png") { preview(destination) }
        #endif
        let env = ProcessInfo.processInfo.environment
        guard let session = env[AskPass.session], let channel = AuthorizationSignal.attach(session) else { _exit(1) }
        let parent = getppid()
        var status = stat()
        var coreLimit = rlimit(rlim_cur:0,rlim_max:0)
        guard getuid() != 0, geteuid() == getuid(),
              AskPass.path(of:parent) == "/usr/bin/sudo",
              fstat(STDOUT_FILENO,&status) == 0, (status.st_mode & S_IFMT) == S_IFIFO,
              let owner = env[AskPass.parent].flatMap(Int32.init), let main = AskPass.path(of:owner),
              main.hasSuffix(".app/Contents/MacOS/Stein"), AskPass.isDescendant(parent,of:owner),
              AskPass.helperURL(forHostExecutable:URL(fileURLWithPath:main)).path == AskPass.path(of:getpid()),
              Bundle.main.bundleIdentifier == AskPass.identifier,
              let item = env[AskPass.package], AskPass.validName(item),
              setrlimit(RLIMIT_CORE,&coreLimit) == 0 else {
            channel.stop(.unavailable)
            _exit(1)
        }
        signal(SIGPIPE,SIG_IGN)
        let app = NSApplication.shared
        let language = Language.system.resolved(preferred: env[AskPass.language]
            ?? Locale.preferredLanguages.first ?? "en")
        guard let windows = PromptChannel(channel.id),
              app.activationPolicy() == .regular || app.setActivationPolicy(.regular) else {
            channel.stop(.unavailable)
            _exit(1)
        }
        let menu = NSMenu()
        let commands = NSMenu(title:"SteinAskPass")
        menu.addItem(NSMenuItem())
        menu.items[0].submenu = commands
        commands.addItem(withTitle:language.text(.quitAskPass),
                         action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        app.mainMenu = menu

        let prompt = Prompt(item:item,language:language)
        app.delegate = prompt
        let front = windows.observeFront { [weak prompt] in
            guard let prompt, windows.waitingPID == getpid(), getppid() == parent,
                  AskPass.path(of:owner) == main, channel.state == .active else { return }
            if app.isHidden { app.unhide(nil) }
            prompt.window.makeKeyAndOrderFront(nil)
            app.activate()
            if !app.isActive { app.requestUserAttention(.informationalRequest) }
        }
        prompt.onReady = {
            guard windows.announce() else {
                channel.stop(.unavailable)
                _exit(1)
            }
            if NSWorkspace.shared.frontmostApplication?.processIdentifier == owner {
                app.activate()
            } else if !app.isActive {
                app.requestUserAttention(.informationalRequest)
            }
        }
        prompt.onFinish = { [weak prompt] confirmed in
            windows.withdraw()
            guard let prompt else { _exit(1) }
            guard confirmed else {
                prompt.clear()
                channel.stop(.cancelled)
                _exit(1)
            }
            guard channel.state == .active, AskPass.path(of:owner) == main,
                  prompt.submit(to:parent) else {
                prompt.clear()
                channel.stop(.unavailable)
                _exit(1)
            }
            _exit(0)
        }

        // Do not leave an orphaned password window after the initiating job exits.
        let timer = Timer(timeInterval:1,repeats:true) { _ in
            MainActor.assumeIsolated {
                guard getppid() == parent, AskPass.path(of:owner) == main, channel.state == .active else {
                    windows.withdraw()
                    _exit(1)
                }
            }
        }
        RunLoop.main.add(timer,forMode:.common)
        withExtendedLifetime((prompt,front)) { app.run() }
        prompt.onFinish?(false)
        _exit(1)
    }
}
