import CoreFoundation
import Foundation

/// The position is for presentation only. Neither the display nor the position
/// participates in the key, so moving a desktop does not rename it.
struct Space: Equatable {
    let id: UInt64
    let uuid: String
    let displayID: String
    let number: Int
    let isFullscreen: Bool

    var key: String { uuid.isEmpty ? "id:\(id)" : uuid }
    var title: String { isFullscreen ? "全屏空间" : "桌面 \(number)" }
    var symbolName: String { isFullscreen ? "arrow.up.left.and.arrow.down.right" : "\(number).square" }

    func menuTitle(name: String?) -> String {
        guard let name, !name.isEmpty else { return title }
        return "\(title) · \(name)"
    }
}

struct Snapshot {
    let spaces: [Space]
    let focused: Space
    var desktops: [Space] { spaces.filter { !$0.isFullscreen } }

    /// A display can temporarily have no current space while macOS rearranges
    /// monitors. Never guess a destination for edits during that interval.
    init?(displays: [[String: Any]], activeID: UInt64?, activeDisplay: String?) {
        var all: [Space] = []
        var visible: [Space] = []
        var displayIDs = Set<String>()
        // Mission Control numbers regular desktops across displays in the
        // order returned by WindowServer. Fullscreen spaces take no number.
        var number = 0
        for display in displays {
            guard let displayID = display["Display Identifier"] as? String,
                !displayID.isEmpty, displayIDs.insert(displayID).inserted,
                let entries = display["Spaces"] as? [[String: Any]]
            else { return nil }
            let currentID = (display["Current Space"] as? [String: Any]).flatMap(Self.id)
            for entry in entries {
                // Refuse partial layouts instead of silently skipping a numbered desktop.
                guard let type = Self.integer(entry["type"]), let id = Self.id(entry),
                    entry["uuid"] == nil || entry["uuid"] is NSNull || entry["uuid"] is String
                else { return nil }
                let uuid = (entry["uuid"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if type == 0 { number += 1 }
                let space = Space(
                    id: id, uuid: uuid.uppercased(), displayID: displayID,
                    number: number, isFullscreen: type != 0)
                all.append(space)
                if id == currentID { visible.append(space) }
            }
        }
        guard Set(all.map(\.key)).count == all.count,
            Set(all.map(\.id)).count == all.count
        else { return nil }

        // The focused ID also disambiguates macOS's "Main" display alias.
        if let activeID, activeID != 0 {
            guard let match = visible.first(where: { $0.id == activeID }) else { return nil }
            focused = match
        } else if let match = visible.first(where: { $0.displayID == activeDisplay }) {
            focused = match
        } else if visible.count == 1, displays.count == 1 {
            focused = visible[0]
        } else {
            return nil
        }
        spaces = all
    }

    private static func id(_ entry: [String: Any]) -> UInt64? {
        guard let value = integer(entry["ManagedSpaceID"] ?? entry["id64"]), value > 0 else { return nil }
        return value
    }

    private static func integer(_ value: Any?) -> UInt64? {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else { return nil }
        return UInt64(exactly: number)
    }
}
