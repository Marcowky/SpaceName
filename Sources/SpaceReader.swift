import AppKit

/// All private SkyLight bindings live here. No desktop/window control functions
/// are loaded. Keep the library open for the lifetime of the process.
final class SpaceReader {
    private typealias Connection = @convention(c) () -> Int32
    private typealias ManagedDisplays = @convention(c) (Int32) -> Unmanaged<CFArray>?
    private typealias ActiveSpace = @convention(c) (Int32) -> UInt64
    private typealias ActiveDisplay = @convention(c) (Int32) -> Unmanaged<CFString>?

    private let connection: Connection?
    private let displays: ManagedDisplays?
    private let activeSpace: ActiveSpace?
    private let activeDisplay: ActiveDisplay?

    init() {
        let handle = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY)
        func load<T>(_ name: String) -> T? {
            guard let handle, let address = dlsym(handle, name) else { return nil }
            return unsafeBitCast(address, to: T.self)
        }
        connection = load("CGSMainConnectionID")
        displays = load("CGSCopyManagedDisplaySpaces")
        activeSpace = load("CGSGetActiveSpace")
        activeDisplay = load("CGSCopyActiveMenuBarDisplayIdentifier")
    }

    var focusedID: UInt64? {
        guard let id = connection?() else { return nil }
        return activeSpace?(id)
    }

    func snapshot() -> Snapshot? {
        guard let id = connection?(),
            let rows = displays?(id)?.takeRetainedValue() as? [[String: Any]]
        else { return nil }
        let display = activeDisplay?(id)?.takeRetainedValue() as String?
        return Snapshot(displays: rows, activeID: activeSpace?(id), activeDisplay: display)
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
