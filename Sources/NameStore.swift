import Foundation

/// Persist only explicit edits. A disconnected display or a transient empty
/// snapshot must never be interpreted as a request to delete a name.
final class NameStore {
    static var defaultFile: URL {
        URL.applicationSupportDirectory.appending(path: "SpaceName/names.json")
    }

    private let file: URL
    private(set) var names: [String: String] = [:]

    init(file: URL = NameStore.defaultFile) {
        self.file = file
    }

    func reload() throws {
        do {
            names = try JSONDecoder().decode([String: String].self, from: Data(contentsOf: file))
        } catch CocoaError.fileReadNoSuchFile {
            names = [:]
        }
    }

    func save(_ text: String, for key: String) throws {
        // Read first to preserve other edits and refuse to overwrite malformed JSON.
        try reload()
        var updated = names
        let value = text.components(separatedBy: .newlines).joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        updated[key] = value.isEmpty ? nil : value
        guard updated != names else { return }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(updated)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try data.write(to: file, options: .atomic)
        names = updated
    }
}
