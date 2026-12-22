import AppKit

/// A single native text field for both the Rename command and quick editing.
final class NameEditor: NSViewController, NSTextFieldDelegate {
    private let field = NSTextField()
    private let onSave: (String) throws -> Void
    private let onClose: () -> Void

    init(
        space: Space, value: String, onSave: @escaping (String) throws -> Void,
        onClose: @escaping () -> Void
    ) {
        self.onSave = onSave
        self.onClose = onClose
        super.init(nibName: nil, bundle: nil)
        title = space.title
        field.stringValue = value
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func loadView() {
        let label = NSTextField(labelWithString: title ?? "")
        field.placeholderString = "名称，留空清除"
        field.setAccessibilityLabel("桌面名称")
        field.usesSingleLineMode = true
        field.delegate = self
        field.target = self
        field.action = #selector(save)
        field.widthAnchor.constraint(equalToConstant: 162).isActive = true

        let submit = NSButton(title: "保存", target: self, action: #selector(save))
        submit.keyEquivalent = "\r"
        let row = NSStackView(views: [label, field, submit])
        row.alignment = .firstBaseline
        row.edgeInsets = NSEdgeInsets(top: 14, left: 14, bottom: 14, right: 14)
        row.setFrameSize(row.fittingSize)
        view = row
        preferredContentSize = row.fittingSize
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        view.window?.makeKey()
        field.selectText(nil)
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
        guard command == #selector(NSResponder.cancelOperation(_:)) else { return false }
        onClose()
        return true
    }

    @objc private func save() {
        do {
            try onSave(field.stringValue)
            onClose()
        } catch {
            NSAlert(error: error).runModal()
        }
    }
}
