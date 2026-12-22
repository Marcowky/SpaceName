import AppKit

protocol SpaceReading {
    var focusedID: UInt64? { get }
    func snapshot() -> Snapshot?
}

/// All private SkyLight bindings live here. No desktop/window control functions
/// are loaded. Keep the library open for the lifetime of the process.
final class SpaceReader: SpaceReading {
    private typealias Connection = @convention(c) () -> Int32
    private typealias CopyObject = @convention(c) (Int32) -> Unmanaged<CFTypeRef>?
    private typealias ActiveSpace = @convention(c) (Int32) -> UInt64

    private let connection: Connection?
    private let displays: CopyObject?
    private let activeSpace: ActiveSpace?
    private let activeDisplay: CopyObject?
    let missingSymbols: [String]
    private(set) var failure: String?

    init() {
        let handle = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY)
        var missing: [String] = []
        func load<T>(_ name: String) -> T? {
            guard let handle, let address = dlsym(handle, name) else {
                missing.append(name)
                return nil
            }
            return unsafeBitCast(address, to: T.self)
        }
        connection = load("CGSMainConnectionID")
        displays = load("CGSCopyManagedDisplaySpaces")
        activeSpace = load("CGSGetActiveSpace")
        activeDisplay = load("CGSCopyActiveMenuBarDisplayIdentifier")
        missingSymbols = missing
    }

    var focusedID: UInt64? {
        guard let id = connection?() else { return nil }
        return activeSpace?(id)
    }

    func snapshot() -> Snapshot? {
        failure = nil
        guard let connection, let displays else {
            failure = "当前系统缺少读取桌面所需的 SkyLight 接口。"
            return nil
        }
        let id = connection()
        guard let rows = displays(id)?.takeRetainedValue() as? [[String: Any]], !rows.isEmpty else {
            failure = "未读到显示器布局，请在已登录的 macOS 图形会话中运行。"
            return nil
        }
        let display = activeDisplay?(id)?.takeRetainedValue() as? String
        let snapshot = Snapshot(displays: rows, activeID: activeSpace?(id), activeDisplay: display)
        if snapshot == nil {
            failure = "桌面布局或焦点无法确认。请在切屏结束后重试，若持续失败请检查系统兼容性。"
        }
        return snapshot
    }

    @MainActor
    static func displayName(_ id: String) -> String? {
        if id == "Main" { return NSScreen.screens.first?.localizedName }
        for screen in NSScreen.screens {
            guard
                let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
                let uuid = CGDisplayCreateUUIDFromDisplayID(number.uint32Value)?.takeRetainedValue()
            else { continue }
            if CFUUIDCreateString(nil, uuid) as String == id { return screen.localizedName }
        }
        return nil
    }
}
