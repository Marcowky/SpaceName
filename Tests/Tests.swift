import Foundation

@main
struct Tests {
    static func desktop(_ id: Int, _ uuid: String, type: Int = 0) -> [String: Any] {
        ["ManagedSpaceID": id, "uuid": uuid, "type": type]
    }

    static func display(_ name: String, _ current: Int, _ entries: [[String: Any]]) -> [String: Any] {
        ["Display Identifier": name, "Current Space": ["ManagedSpaceID": current], "Spaces": entries]
    }

    static func main() throws {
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
        precondition(temp.title == "桌面 7" && temp.key == "TEMP")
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
        precondition(focus([display("Main", 1, [["ManagedSpaceID": 1, "type": 0]])], 1) == nil)
        precondition(focus([display("Main", 5, [one, desktop(8, "a")])], 5) == nil)
        precondition(focus([], nil) == nil)
        print("PASS  跨屏连续编号、6+1 布局、合屏、重排、全屏、缺失及重复标识")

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
