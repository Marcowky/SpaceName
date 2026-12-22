import AppKit

@main
@MainActor
final class App: NSObject, NSApplicationDelegate {
    private let reader = SpaceReader()
    private let store = NameStore()
    private let popover = NSPopover()
    private var item: NSStatusItem?
    private var current: Space?
    private var ticks = 0
    private var timer: Timer?

    static func main() {
        let app = NSApplication.shared
        let delegate = App()
        if CommandLine.arguments.contains("--diagnose") {
            delegate.diagnose()
            return
        }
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
            button.action = #selector(edit)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.imagePosition = .imageLeading
            button.font = .menuBarFont(ofSize: 13)
        }
        popover.behavior = .transient
        popover.animates = false
        reloadNames()
        refresh()

        let workspace = NSWorkspace.shared.notificationCenter
        for event in [NSWorkspace.activeSpaceDidChangeNotification,
                      NSWorkspace.didActivateApplicationNotification,
                      NSWorkspace.didWakeNotification] {
            workspace.addObserver(self, selector: #selector(changed), name: event, object: nil)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(changed),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)

        // Moving focus between displays within the same app can be silent.
        // Poll only the ID, with a slower full refresh for Mission Control reorders.
        let timer = Timer(timeInterval: 1, target: self, selector: #selector(checkFocus),
                          userInfo: nil, repeats: true)
        timer.tolerance = 0.2
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !popover.isShown { edit() }
        return false
    }

    @objc private func changed() {
        refresh()
        // WindowServer may announce the change before its new layout is readable.
        NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(refresh), object: nil)
        perform(#selector(refresh), with: nil, afterDelay: 0.35)
    }

    @objc private func checkFocus() {
        ticks += 1
        if ticks >= 6 || current == nil || reader.focusedID != current?.id { refresh() }
    }

    @objc private func refresh() {
        ticks = 0
        let next = reader.snapshot()?.focused
        guard current != next || item?.button?.image == nil else { return }
        current = next
        drawStatus()
    }

    private func drawStatus() {
        guard let button = item?.button else { return }
        let label = current.flatMap { store.names[$0.key] } ?? ""
        let symbol: String
        if let current {
            symbol = current.isFullscreen ? "arrow.up.left.and.arrow.down.right" : "\(current.number).square"
        } else {
            symbol = "questionmark.square"
        }
        let icon = NSImage(systemSymbolName: symbol, accessibilityDescription: current?.title)
            ?? NSImage(systemSymbolName: "rectangle.on.rectangle", accessibilityDescription: nil)
        button.image = icon?.withSymbolConfiguration(.init(pointSize: 14, weight: .medium))
        let short = label.count > 16 ? String(label.prefix(15)) + "…" : label
        button.title = short.isEmpty ? "" : " " + short
        button.imagePosition = short.isEmpty ? .imageOnly : .imageLeading
        let title = current?.title ?? "暂时无法识别桌面"
        let description = label.isEmpty ? title : "\(title) · \(label)"
        button.toolTip = "SpaceName · \(description)\n点按编辑名称"
        button.setAccessibilityLabel("SpaceName · \(description)")
    }

    @objc private func edit() {
        guard let button = item?.button else { return }
        if popover.isShown {
            popover.performClose(nil)
            return
        }
        reloadNames()
        current = reader.snapshot()?.focused
        drawStatus()
        let target = current
        let editor = NameEditor(space: target, value: target.flatMap { store.names[$0.key] } ?? "",
            onSave: { [weak self] text in
                guard let self, let target else { return }
                try self.store.save(text, for: target.key)
                self.drawStatus()
            }, onClose: { [weak self] in self?.popover.performClose(nil) })
        popover.contentViewController = editor
        NSApp.activate()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    private func reloadNames() {
        do { try store.reload() }
        catch { NSLog("SpaceName: %@", error.localizedDescription) }
    }

    // Accessory apps still need an Edit menu to handle standard text shortcuts.
    private func installEditingMenu() {
        let menu = NSMenu()
        let edit = NSMenu(title: "编辑")
        let commands: [(String, Selector, String)] = [
            ("撤销", Selector(("undo:")), "z"), ("重做", Selector(("redo:")), "Z"),
            ("剪切", #selector(NSText.cut(_:)), "x"), ("复制", #selector(NSText.copy(_:)), "c"),
            ("粘贴", #selector(NSText.paste(_:)), "v"), ("全选", #selector(NSText.selectAll(_:)), "a")
        ]
        for (text, action, key) in commands {
            edit.addItem(withTitle: text, action: action, keyEquivalent: key)
        }
        menu.addItem(NSMenuItem())
        menu.addItem(withTitle: "编辑", action: nil, keyEquivalent: "").submenu = edit
        NSApp.mainMenu = menu
    }

    private func diagnose() {
        guard let snapshot = reader.snapshot() else {
            print("无法读取当前桌面，请在已登录的 macOS 图形会话中运行。")
            exit(1)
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
