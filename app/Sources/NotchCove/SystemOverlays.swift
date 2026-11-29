import AppKit

/// System UI that's using the top of the screen, where an opening shelf would
/// get in the way: Mission Control (its Spaces bar sits right under the notch)
/// and menus open in other apps (sliding from menu to menu crosses the notch).
/// Read from the window list, which needs no permission for window levels,
/// owners and bounds.
@MainActor
enum SystemOverlays {
    /// Polled drags ask up to 30×/s; the window list takes a millisecond or so.
    private static var cache: (time: TimeInterval, blocks: Bool)?

    /// Whether the shelf should stay closed rather than open on a hover or drag.
    static var blockShelf: Bool {
        let now = ProcessInfo.processInfo.systemUptime
        if let cache, now - cache.time < 0.25 { return cache.blocks }
        let blocks = check()
        cache = (now, blocks)
        return blocks
    }

    private static let popUpMenuLevel = Int(CGWindowLevelForKey(.popUpMenuWindow))
    private static let dockLevel = Int(CGWindowLevelForKey(.dockWindow))

    private static func check() -> Bool {
        guard let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
            as? [[String: Any]] else { return false }
        let ownPID = ProcessInfo.processInfo.processIdentifier
        let dockPID = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first?.processIdentifier
        let screenHeight = NotchMetrics.hostScreen?.frame.height ?? .greatestFiniteMagnitude

        for window in windows {
            guard let pid = window[kCGWindowOwnerPID as String] as? pid_t, pid != ownPID else { continue }
            let layer = window[kCGWindowLayer as String] as? Int ?? 0
            // A menu from another app's menu bar or status item.
            if layer == popUpMenuLevel { return true }
            // Mission Control (and Launchpad): the Dock covers the screen. The
            // Dock bar itself sits on the same level but is never that tall.
            if layer == dockLevel, pid == dockPID,
               let bounds = window[kCGWindowBounds as String] as? NSDictionary,
               let rect = CGRect(dictionaryRepresentation: bounds),
               rect.height >= screenHeight * 0.9 {
                return true
            }
        }
        return false
    }
}
