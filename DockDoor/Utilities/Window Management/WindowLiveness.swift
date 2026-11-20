import Cocoa

// Read-time backstop for cache evictions that were missed (a dropped destroy validation,
// a write-back racing termination). Only delisting is trusted: minimized, hidden,
// other-Space, occluded and closed-but-retained windows all stay in the WindowServer
// list, so being listed proves nothing, but not being listed means the window is gone.
enum WindowLiveness {
    private static let snapshotLock = NSLock()
    private static var lastSnapshot: Snapshot?
    private static let snapshotLifespan: TimeInterval = 0.15

    /// - Parameters:
    ///   - listed: nil when the WindowServer gave no answer.
    ///   - cachedSince: system uptime when the window entered the cache; nil if unknown.
    ///   - observedAt: system uptime captured before the WindowServer was queried.
    static func isGone(listed: Bool?, isWindowless: Bool, cachedSince: TimeInterval?, observedAt: TimeInterval) -> Bool {
        // Absence only speaks for windows already cached when the observation started.
        guard let listed, !isWindowless, let cachedSince, cachedSince < observedAt else { return false }
        return !listed
    }

    /// Reuses a recent snapshot so bursts of reads do not each pay for a window list.
    static func snapshot() -> Snapshot {
        snapshotLock.lock()
        defer { snapshotLock.unlock() }
        if let lastSnapshot, ProcessInfo.processInfo.systemUptime - lastSnapshot.observedAt <= snapshotLifespan {
            return lastSnapshot
        }
        let fresh = Snapshot()
        lastSnapshot = fresh
        return fresh
    }

    struct Snapshot {
        let observedAt: TimeInterval
        private let listedWindowIDs: Set<CGWindowID>?

        init() {
            observedAt = ProcessInfo.processInfo.systemUptime
            let entries = CGWindowListCopyWindowInfo([.excludeDesktopElements], kCGNullWindowID) as? [[String: AnyObject]]
            listedWindowIDs = entries.map { Set($0.compactMap { ($0[kCGWindowNumber as String] as? NSNumber)?.uint32Value }) }
        }

        func isGone(_ window: WindowInfo, cachedSince: TimeInterval?) -> Bool {
            WindowLiveness.isGone(
                listed: listedWindowIDs.map { $0.contains(window.id) },
                isWindowless: window.isWindowlessApp,
                cachedSince: cachedSince,
                observedAt: observedAt
            )
        }
    }
}
