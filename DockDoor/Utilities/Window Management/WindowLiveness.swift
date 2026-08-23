import Cocoa

// Read-time backstop for cache evictions that were missed (a dropped destroy validation,
// a write-back racing termination). Only delisting is trusted: minimized, hidden,
// other-Space, occluded and closed-but-retained windows all stay in the WindowServer
// list, so being listed proves nothing, but not being listed means the window is gone.
enum WindowLiveness {
    private static let snapshotLock = NSLock()
    private static var lastSnapshot: Snapshot?
    private static let snapshotLifespan: TimeInterval = 0.15

    static func isGone(listed: Bool, isWindowless: Bool, creationTime: Date, snapshotTakenAt: Date) -> Bool {
        // A window created after the snapshot was taken cannot be judged against it.
        !listed && !isWindowless && creationTime <= snapshotTakenAt
    }

    /// Reuses a recent snapshot so bursts of reads do not each pay for a window list.
    static func snapshot() -> Snapshot {
        snapshotLock.lock()
        defer { snapshotLock.unlock() }
        if let lastSnapshot, Date().timeIntervalSince(lastSnapshot.takenAt) <= snapshotLifespan {
            return lastSnapshot
        }
        let fresh = Snapshot()
        lastSnapshot = fresh
        return fresh
    }

    struct Snapshot {
        let takenAt: Date
        private let listedWindowIDs: Set<CGWindowID>

        init() {
            let entries = (CGWindowListCopyWindowInfo([.excludeDesktopElements], kCGNullWindowID) as? [[String: AnyObject]]) ?? []
            listedWindowIDs = Set(entries.compactMap { ($0[kCGWindowNumber as String] as? NSNumber)?.uint32Value })
            takenAt = Date()
        }

        func isGone(_ window: WindowInfo) -> Bool {
            WindowLiveness.isGone(
                listed: listedWindowIDs.contains(window.id),
                isWindowless: window.isWindowlessApp,
                creationTime: window.creationTime,
                snapshotTakenAt: takenAt
            )
        }
    }
}
