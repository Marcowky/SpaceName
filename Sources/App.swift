import AppKit
import ServiceManagement

#if !UI_TESTS
    @main
#endif
@MainActor
final class App: NSObject, NSApplicationDelegate {
    private let reader: any SpaceReading
    private let store: NameStore
    let popover = NSPopover()
    private(set) var item: NSStatusItem?
    private var snapshot: Snapshot?
    private var current: Space? { snapshot?.focused }
    private var focusTimer: Timer?
    private var ticks = 0

    // MARK: - Application lifecycle

    init(reader: any SpaceReading, store: NameStore) {
        self.reader = reader
        self.store = store
    }

    static func main() {
        let app = NSApplication.shared
        let reader = SpaceReader()
        let store = NameStore()
        if CommandLine.arguments.contains("--diagnose") {
            diagnose(reader: reader, store: store)
            return
        }
        let delegate = App(reader: reader, store: store)
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        installEditingMenu()
        let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item = status
        if let button = status.button {
            button.target = self
            button.action = #selector(showMenu)
            button.sendAction(on: [.leftMouseDown, .rightMouseUp])
        }
        popover.behavior = .transient
        popover.animates = false
        reloadNames()
        refresh()
        observeSpaceChanges()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !popover.isShown { edit(reader.snapshot()?.focused) }
        return false
    }

    // MARK: - Desktop changes

    private func observeSpaceChanges() {
        let workspace = NSWorkspace.shared.notificationCenter
        for event in [
            NSWorkspace.activeSpaceDidChangeNotification,
            NSWorkspace.didActivateApplicationNotification,
            NSWorkspace.didWakeNotification,
            NSWorkspace.screensDidSleepNotification,
            NSWorkspace.screensDidWakeNotification,
        ] {
            workspace.addObserver(self, selector: #selector(changed(_:)), name: event, object: nil)
        }
        NotificationCenter.default.addObserver(
            self, selector: #selector(changed(_:)),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)

        // Moving focus between displays within the same app can be silent.
        // Poll only the ID, with a slower full refresh for Mission Control reorders.
        let timer = Timer(
            timeInterval: 1, target: self, selector: #selector(checkFocus(_:)),
            userInfo: nil, repeats: true)
        timer.tolerance = 0.2
        RunLoop.main.add(timer, forMode: .common)
        focusTimer = timer
    }

    @objc private func changed(_ notification: Notification) {
        // WindowServer may announce the change before its new layout is readable.
        NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(refresh), object: nil)
        if notification.name == NSWorkspace.screensDidSleepNotification {
            focusTimer?.fireDate = .distantFuture
            return
        }
        if notification.name == NSWorkspace.screensDidWakeNotification {
            focusTimer?.fireDate = Date(timeIntervalSinceNow: 1)
        }
        refresh()
        perform(#selector(refresh), with: nil, afterDelay: 0.35)
    }

    @objc private func checkFocus(_ timer: Timer) {
        ticks += 1
        if ticks >= 6 || current == nil || reader.focusedID != current?.id { refresh() }
    }

    @objc func refresh() {
        ticks = 0
        let previous = current
        snapshot = reader.snapshot()
        guard previous != current || item?.button?.image == nil else { return }
        drawStatus()
    }

    // MARK: - Menu bar

    private func drawStatus() {
        guard let button = item?.button else { return }
        let label = current.flatMap { store.names[$0.key] } ?? ""
        let symbol = current?.symbolName ?? "questionmark.square"
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: current?.title)
        let short = StatusLabel.text(for: label, font: button.font ?? .menuBarFont(ofSize: 0))
        let title = current?.title ?? "暂时无法识别桌面"
        // SF Symbols only covers a limited range of numbers.
        if button.image == nil {
            button.title = short.isEmpty ? title : "\(title) \(short)"
        } else {
            button.title = short
        }
        button.imagePosition = button.title.isEmpty ? .imageOnly : .imageLeading
        let description = current?.menuTitle(name: label) ?? title
        button.toolTip =
            current == nil ? "SpaceName · \(description)" : "SpaceName · \(description)\n右键点按以重命名"
        button.setAccessibilityLabel("SpaceName · \(description)")
    }

    @objc private func showMenu() {
        guard let item, let button = item.button else { return }
        if popover.isShown {
            popover.performClose(nil)
            return
        }
        refresh()
        if let event = NSApp.currentEvent,
            event.type == .rightMouseUp || event.modifierFlags.contains(.control)
        {
            edit(current)
            return
        }

        // Attach only while tracking so secondary clicks still go straight to editing.
        item.menu = makeStatusMenu()
        button.performClick(nil)
        item.menu = nil
    }

    func makeStatusMenu() -> NSMenu {
        let menu = NSMenu()
        let title = current.map { "重命名\($0.title)…" } ?? "暂时无法识别桌面"
        let rename = menu.addItem(withTitle: title, action: #selector(renameSpace(_:)), keyEquivalent: "r")
        rename.target = self
        rename.representedObject = current
        if current == nil { rename.action = nil }

        if let desktops = snapshot?.desktops, !desktops.isEmpty {
            menu.addItem(.separator())
            let font = menu.font ?? NSFont.menuFont(ofSize: 0)
            for space in desktops {
                let full = space.menuTitle(name: store.names[space.key])
                let short = StatusLabel.text(for: full, font: font, limit: StatusLabel.menuTitleWidth)
                let entry = menu.addItem(withTitle: short, action: nil, keyEquivalent: "")
                if short != full {
                    entry.toolTip = full
                    entry.setAccessibilityLabel(full)
                }
                if space == current { entry.state = .on }
            }
        }

        menu.addItem(.separator())
        let login = menu.addItem(withTitle: "登录时启动", action: #selector(changeLogin), keyEquivalent: "")
        login.target = self
        switch SMAppService.mainApp.status {
        case .enabled: login.state = .on
        case .requiresApproval: login.title = "在系统设置中允许登录时启动…"
        default: break
        }
        menu.addItem(
            withTitle: "退出 SpaceName", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        return menu
    }

    @objc private func changeLogin() {
        let service = SMAppService.mainApp
        do {
            switch service.status {
            case .enabled: try service.unregister()
            case .requiresApproval: SMAppService.openSystemSettingsLoginItems()
            default:
                try service.register()
                if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
            }
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    // MARK: - Name editing

    @objc private func renameSpace(_ sender: NSMenuItem) {
        edit(sender.representedObject as? Space)
    }

    private func edit(_ target: Space?) {
        guard let button = item?.button, let target else { return }
        reloadNames()
        drawStatus()
        let editor = NameEditor(
            space: target, value: store.names[target.key] ?? "",
            onSave: { [weak self] text in
                guard let self else { return }
                try self.store.save(text, for: target.key)
                self.drawStatus()
            }, onClose: { [weak self] in self?.popover.performClose(nil) })
        popover.contentViewController = editor
        NSApp.activate()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    private func reloadNames() {
        do { try store.reload() } catch { NSLog("SpaceName: %@", error.localizedDescription) }
    }

    // Accessory apps still need an Edit menu to handle standard text shortcuts.
    private func installEditingMenu() {
        let menu = NSMenu()
        let edit = NSMenu(title: "编辑")
        let commands: [(String, Selector, String)] = [
            ("撤销", Selector(("undo:")), "z"), ("重做", Selector(("redo:")), "Z"),
            ("剪切", #selector(NSText.cut(_:)), "x"), ("复制", #selector(NSText.copy(_:)), "c"),
            ("粘贴", #selector(NSText.paste(_:)), "v"), ("全选", #selector(NSText.selectAll(_:)), "a"),
        ]
        for (text, action, key) in commands {
            edit.addItem(withTitle: text, action: action, keyEquivalent: key)
        }
        menu.addItem(NSMenuItem())
        menu.addItem(withTitle: "编辑", action: nil, keyEquivalent: "").submenu = edit
        NSApp.mainMenu = menu
    }

    // MARK: - Diagnostics

    private static func diagnose(reader: SpaceReader, store: NameStore) {
        print("macOS \(ProcessInfo.processInfo.operatingSystemVersionString)")
        if !reader.missingSymbols.isEmpty {
            print("SkyLight 缺少接口：\(reader.missingSymbols.joined(separator: ", "))")
        }
        guard let snapshot = reader.snapshot() else {
            print(reader.failure ?? "无法识别桌面。")
            exit(1)
        }
        if snapshot.spaces.contains(where: { $0.uuid.isEmpty }) {
            print("部分空间没有 UUID，使用数字 ID，跨会话可能变化。")
        }
        for space in snapshot.spaces {
            let screen = SpaceReader.displayName(space.displayID) ?? space.displayID
            print(space == snapshot.focused ? "*" : "-", screen, space.title, space.key)
        }
        do {
            try store.reload()
            print("已保存 \(store.names.count) 个名称")
        } catch {
            print(error.localizedDescription)
            exit(2)
        }
    }
}
