import AppKit
import ServiceManagement

/// One editor per opening. The caller binds the save closure to a single UUID.
final class NameEditor: NSViewController, NSTextFieldDelegate {
    private let name = NSTextField()
    private let login = NSButton(checkboxWithTitle: "登录时启动", target: nil, action: nil)
    private let space: Space?
    private let onSave: (String) throws -> Void
    private let onClose: () -> Void

    init(space: Space?, value: String, onSave: @escaping (String) throws -> Void,
         onClose: @escaping () -> Void) {
        self.space = space
        self.onSave = onSave
        self.onClose = onClose
        super.init(nibName: nil, bundle: nil)
        name.stringValue = value
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func loadView() {
        let symbol = space?.isFullscreen == true ? "arrow.up.left.and.arrow.down.right" : "rectangle.on.rectangle"
        let icon = NSImageView(image: NSImage(systemSymbolName: symbol, accessibilityDescription: nil)!)
        icon.symbolConfiguration = .init(pointSize: 20, weight: .medium)
        icon.contentTintColor = .controlAccentColor
        let title = NSTextField(labelWithString: space?.title ?? "暂时无法识别桌面")
        title.font = .systemFont(ofSize: 15, weight: .semibold)
        let subtitle = NSTextField(labelWithString: space.map {
            SpaceReader.displayName($0.displayID) ?? "当前显示器"
        } ?? "请稍后重试，已保存的名称会保留")
        subtitle.font = .systemFont(ofSize: 11)
        subtitle.textColor = .secondaryLabelColor
        subtitle.lineBreakMode = .byTruncatingTail
        subtitle.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let heading = NSStackView(views: [title, subtitle])
        heading.orientation = .vertical
        heading.alignment = .leading
        heading.spacing = 2
        let header = NSStackView(views: [icon, heading])
        header.spacing = 12

        name.placeholderString = "输入名称，留空可清除"
        name.setAccessibilityLabel("桌面名称")
        name.usesSingleLineMode = true
        name.lineBreakMode = .byTruncatingTail
        name.bezelStyle = .roundedBezel
        name.controlSize = .large
        name.font = .systemFont(ofSize: 14)
        name.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        name.delegate = self
        name.target = self
        name.action = #selector(save)
        name.isEnabled = space != nil
        let submit = NSButton(title: "保存", target: self, action: #selector(save))
        submit.controlSize = .large
        submit.keyEquivalent = "\r"
        submit.isEnabled = space != nil
        let input = NSStackView(views: [name, submit])

        let divider = NSBox()
        divider.boxType = .separator
        login.controlSize = .small
        login.font = .systemFont(ofSize: 12)
        login.target = self
        login.action = #selector(changeLogin)
        updateLogin()
        let quit = NSButton(title: "退出 SpaceName", target: self, action: #selector(terminate))
        quit.isBordered = false
        quit.font = .systemFont(ofSize: 12)
        quit.contentTintColor = .secondaryLabelColor
        let footer = NSStackView(views: [login, NSView(), quit])

        let rows = NSStackView(views: [header, input, divider, footer])
        rows.orientation = .vertical
        rows.alignment = .leading
        rows.spacing = 14
        rows.translatesAutoresizingMaskIntoConstraints = false
        let root = NSView()
        root.addSubview(rows)
        NSLayoutConstraint.activate([
            rows.topAnchor.constraint(equalTo: root.topAnchor, constant: 17),
            rows.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 18),
            rows.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -18),
            rows.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -15),
            rows.widthAnchor.constraint(equalToConstant: 292),
            header.widthAnchor.constraint(lessThanOrEqualTo: rows.widthAnchor),
            input.widthAnchor.constraint(equalTo: rows.widthAnchor),
            divider.widthAnchor.constraint(equalTo: rows.widthAnchor),
            footer.widthAnchor.constraint(equalTo: rows.widthAnchor)
        ])
        root.setFrameSize(root.fittingSize)
        view = root
        preferredContentSize = root.fittingSize
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        if space != nil {
            view.window?.makeKey()
            name.selectText(nil)
        }
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
        guard command == #selector(NSResponder.cancelOperation(_:)) else { return false }
        onClose()
        return true
    }

    @objc private func save() {
        guard space != nil else { return }
        do {
            try onSave(name.stringValue)
            onClose()
        } catch {
            showError("未能保存名称", error)
        }
    }

    private func updateLogin() {
        switch SMAppService.mainApp.status {
        case .enabled: login.state = .on
        case .requiresApproval: login.state = .mixed
        default: login.state = .off
        }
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
            showError("未能更改登录项", error)
        }
        updateLogin()
    }

    private func showError(_ title: String, _ error: Error) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = error.localizedDescription
        alert.runModal()
    }

    @objc private func terminate() {
        NSApp.terminate(nil)
    }
}
