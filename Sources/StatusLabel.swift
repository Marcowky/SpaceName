import AppKit

enum StatusLabel {
    // Only the name is limited. AppKit still lays out the icon and its spacing.
    static let maxWidth: CGFloat = 112

    static func text(for name: String, font: NSFont) -> String {
        func fits(_ text: String) -> Bool {
            text.size(withAttributes: [.font: font]).width <= maxWidth
        }

        if fits(name) { return name }

        // Keep grapheme clusters intact and measure the ellipsis with the prefix.
        var prefix = ""
        for character in name {
            let next = prefix + String(character)
            guard fits(next + "…") else { break }
            prefix = next
        }
        return prefix + "…"
    }
}
