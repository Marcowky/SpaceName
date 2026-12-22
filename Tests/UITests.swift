import AppKit

/// Exercise AppKit in-process without switching the user's desktops or opening their names file.
private final class TestReader: SpaceReading {
    var focusedID: UInt64? = 1

    func snapshot() -> Snapshot? {
        guard let focusedID else { return nil }
        let spaces = (1...3).map { ["ManagedSpaceID": $0, "type": 0, "uuid": "test-\($0)"] as [String: Any] }
        let display: [String: Any] = [
            "Display Identifier": "Main", "Current Space": ["ManagedSpaceID": focusedID], "Spaces": spaces,
        ]
        return Snapshot(displays: [display], activeID: focusedID, activeDisplay: nil)
    }
}

@main
@MainActor
struct UITests {
    static func main() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.finishLaunching()
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = NameStore(file: folder.appending(path: "names.json"))
        let long = String(repeating: "设计 👩🏽‍💻", count: 40)
        try store.save("代码", for: "TEST-1")
        try store.save(long, for: "TEST-2")
        let reader = TestReader()
        let delegate = App(reader: reader, store: store)
        delegate.applicationDidFinishLaunching(
            Notification(name: NSApplication.didFinishLaunchingNotification))
        let button = delegate.item!.button!
        func waitUntil(_ condition: () -> Bool, line: UInt = #line) {
            let deadline = Date(timeIntervalSinceNow: 2)
            while !condition(), Date() < deadline {
                RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
            }
            precondition(condition(), "AppKit did not settle", line: line)
        }
        waitUntil { (button.window?.frame.height ?? 0) > 0 }
        let menu = delegate.makeStatusMenu()
        menu.update()
        precondition(button.title == "代码")
        precondition(menu.items[2].state == .on && !menu.items[2].isEnabled)
        let second = menu.items[3]
        let font = menu.font ?? NSFont.menuFont(ofSize: 0)
        precondition(second.title.hasSuffix("…") && second.toolTip == "桌面 2 · \(long)")
        precondition(second.title.size(withAttributes: [.font: font]).width <= StatusLabel.menuTitleWidth)
        precondition(menu.items[4].title == "桌面 3")
        print("PASS  菜单选中状态、只读列表、长标题与完整提示")

        func openEditor() -> (NSTextField, NSButton) {
            let menu = delegate.makeStatusMenu()
            menu.update()
            let rename = menu.items[0]
            precondition(app.sendAction(rename.action!, to: rename.target, from: rename))
            waitUntil { delegate.popover.isShown }
            let row = delegate.popover.contentViewController!.view as! NSStackView
            return (row.arrangedSubviews[1] as! NSTextField, row.arrangedSubviews[2] as! NSButton)
        }
        func press(_ key: String, code: UInt16, in field: NSTextField) {
            let window = field.window!
            window.makeFirstResponder(field)
            let event = NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                windowNumber: window.windowNumber, context: nil, characters: key,
                charactersIgnoringModifiers: key, isARepeat: false, keyCode: code)!
            window.sendEvent(event)
            waitUntil { !delegate.popover.isShown }
        }
        let (cancelled, _) = openEditor()
        cancelled.stringValue = "放弃"
        press("\u{1b}", code: 53, in: cancelled)
        precondition(!delegate.popover.isShown && store.names["TEST-1"] == "代码")
        let (field, submit) = openEditor()
        precondition(field.stringValue == "代码")
        field.stringValue = "  项目  "
        reader.focusedID = 2
        delegate.refresh()
        submit.performClick(nil)
        waitUntil { !delegate.popover.isShown }
        try store.reload()
        precondition(!delegate.popover.isShown && store.names["TEST-1"] == "项目")
        precondition(store.names["TEST-2"] == long && button.toolTip?.contains(long) == true)
        precondition(delegate.makeStatusMenu().items[3].state == .on)
        print("PASS  真实编辑框、Esc 取消、模拟切屏后点击保存仍写入原桌面")

        let (cleared, _) = openEditor()
        precondition(cleared.stringValue == long)
        cleared.stringValue = ""
        press("\r", code: 36, in: cleared)
        try store.reload()
        precondition(!delegate.popover.isShown && store.names["TEST-2"] == nil && button.title.isEmpty)
        reader.focusedID = nil
        delegate.refresh()
        let unavailable = delegate.makeStatusMenu()
        unavailable.update()
        precondition(!unavailable.items[0].isEnabled && unavailable.items[0].action == nil)
        reader.focusedID = 1
        delegate.refresh()
        precondition(button.title == "项目")
        print("PASS  Return 清除、识别失败禁用重命名与自动恢复")
    }
}
