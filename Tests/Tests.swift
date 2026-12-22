import AppKit

@main
struct Tests {
    static func desktop(_ id: Int, _ uuid: String, type: Int = 0) -> [String: Any] {
        ["ManagedSpaceID": id, "uuid": uuid, "type": type]
    }

    static func display(_ name: String, _ current: Int, _ entries: [[String: Any]]) -> [String: Any] {
        ["Display Identifier": name, "Current Space": ["ManagedSpaceID": current], "Spaces": entries]
    }

    static func testStatusLabel() {
        let font = NSFont.menuBarFont(ofSize: 0)
        func width(_ text: String) -> CGFloat {
            text.size(withAttributes: [.font: font]).width
        }
        for name in ["", "temp", "项目管理", String(repeating: "i", count: 18)] {
            precondition(StatusLabel.text(for: name, font: font) == name)
        }
        for unit in ["W", "桌面", "👩🏽‍💻", "e\u{301}", "项目 A"] {
            let name = String(repeating: unit, count: 40)
            let text = StatusLabel.text(for: name, font: font)
            let prefix = text.dropLast()
            precondition(text.last == "…" && prefix == name.prefix(prefix.count))
            precondition(width(text) <= StatusLabel.maxWidth)
            precondition(width(String(name.prefix(prefix.count + 1)) + "…") > StatusLabel.maxWidth)
        }
        print("PASS  菜单栏名称宽度、窄字符、中文、组合字符、Emoji 和省略号")
    }

    static func main() throws {
        testStatusLabel()
        let one = desktop(5, "a")
        let two = desktop(8, "b")
        let full = desktop(9, "c", type: 4)
        let dual = [display("internal", 5, [one]), display("dell", 8, [two, full])]
        func focus(_ rows: [[String: Any]], _ id: UInt64?, _ display: String? = nil) -> Space? {
            Snapshot(displays: rows, activeID: id, activeDisplay: display)?.focused
        }
        let first = focus(dual, 5)!
        let second = focus(dual, 8)!
        precondition(first.number == 1 && second.number == 2 && first.key != second.key)
        precondition(focus(dual, nil, "dell") == second)
        precondition(focus(dual, nil) == nil && focus(dual, 999) == nil)

        // Six regular desktops and a fullscreen app precede the other display.
        let main = display("Main", 1, (1...6).map { desktop($0, "main-\($0)") } + [full])
        let external = display("external", 80, [desktop(80, "temp")])
        let temp = focus([main, external], 80)!
        precondition(temp.title == "桌面 7" && temp.symbolName == "7.square" && temp.key == "TEMP")
        precondition(focus([main, external], nil, "external") == temp)
        let reordered = focus([external, main], 80)!
        precondition(reordered.number == 1 && reordered.key == temp.key)
        precondition(focus([external, main], 1)?.number == 2)
        var changing = main
        changing.removeValue(forKey: "Current Space")
        precondition(focus([changing, external], 80) == temp)
        let third = display("third", 81, [desktop(81, "test")])
        precondition(focus([main, external, third], 81)?.number == 8)

        let merged = [display("internal", 8, [one, full, two])]
        let moved = focus(merged, 8)!
        precondition(moved.key == second.key && moved.number == 2)
        precondition(focus([display("internal", 8, [two, one])], 8)?.key == moved.key)
        precondition(focus([display("dell", 9, [one, full])], 9)?.isFullscreen == true)
        precondition(focus([display("Main", 1, [desktop(1, "")])], 1)?.key == "id:1")
        precondition(focus([display("Main", 5, [one, desktop(8, "a")])], 5) == nil)
        precondition(focus([], nil) == nil)
        print("PASS  跨屏连续编号、6+1 布局、合屏、重排、全屏、缺失及重复标识")

        let missing: [String: Any] = ["ManagedSpaceID": 6, "type": 0]
        let rows = [display("Main", 8, [one, missing, full, two])]
        let partial = Snapshot(displays: rows, activeID: 8, activeDisplay: nil)!
        precondition(partial.desktops.map(\.number) == [1, 2, 3])
        precondition(partial.desktops.map(\.key) == ["A", "id:6", "B"])
        precondition(focus([display("Main", 6, [missing])], 6)?.key == "id:6")
        let alternate: [String: Any] = ["id64": 6, "type": 0, "uuid": NSNull()]
        precondition(focus([display("Main", 6, [alternate])], 0)?.key == "id:6")
        for invalid in [0, -1, true, 3.5, "7", NSNull()] as [Any] {
            let bad: [String: Any] = ["ManagedSpaceID": invalid, "type": 0]
            precondition(focus([display("Main", 5, [one, bad, two])], 5) == nil)
        }
        precondition(focus([display("Main", 5, [one, desktop(5, "other")])], 5) == nil)
        precondition(focus([display("Main", 5, [one]), display("Main", 8, [two])], nil, "Main") == nil)
        precondition(focus([display("Main", 5, [one, ["type": 0]])], 5) == nil)
        precondition(focus([display("Main", 5, [one, ["ManagedSpaceID": 3, "type": false]])], 5) == nil)
        precondition(
            focus([display("Main", 5, [one, ["ManagedSpaceID": 3, "type": 0, "uuid": 7]])], 5) == nil)
        print("PASS  UUID 缺失时连续编号、备用 ID、无效布局与歧义焦点保护")

        let layout = Snapshot(displays: [main, external], activeID: 1, activeDisplay: nil)!
        precondition(layout.desktops.map(\.number) == Array(1...7))
        precondition(temp.menuTitle(name: "写作") == "桌面 7 · 写作")
        precondition(temp.menuTitle(name: nil) == "桌面 7" && temp.menuTitle(name: "") == "桌面 7")
        let combined = Snapshot(displays: merged, activeID: 8, activeDisplay: nil)!
        precondition(combined.desktops.map(\.key) == [first.key, second.key])
        print("PASS  菜单标题、跨屏顺序、过滤全屏空间")

        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "names.json")
        let store = NameStore(file: file)
        try store.reload()
        precondition(store.names.isEmpty)
        try store.save("  日常 🌿  ", for: first.key)
        try store.save("research", for: second.key)
        let reopened = NameStore(file: file)
        try reopened.reload()
        precondition(reopened.names[moved.key] == "research" && reopened.names[first.key] == "日常 🌿")
        try reopened.save("  ", for: first.key)
        try store.save("产品\n设计", for: second.key)
        try reopened.reload()
        precondition(reopened.names.count == 1 && reopened.names[second.key] == "产品 设计")
        print("PASS  首次运行、中文、表情、清空、持久化、保留其他编辑")

        let bad = Data("{broken".utf8)
        try bad.write(to: file)
        do {
            try reopened.save("unexpected", for: first.key)
            fatalError("Corrupted file overwritten")
        } catch is DecodingError {}
        let contents = try Data(contentsOf: file)
        precondition(contents == bad && reopened.names[second.key] == "产品 设计")
        print("PASS  损坏文件保护")
    }
}
