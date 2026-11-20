import ApplicationServices
import Cocoa
@testable import DockDoor
import Foundation
import Testing

// MARK: - WindowLiveness Tests

struct WindowLivenessTests {
    private let observedAt: TimeInterval = 1000

    private func isGone(listed: Bool?, windowless: Bool = false, cachedSince: TimeInterval? = 500) -> Bool {
        WindowLiveness.isGone(listed: listed, isWindowless: windowless, cachedSince: cachedSince, observedAt: observedAt)
    }

    @Test func delistedWindowCachedBeforeTheObservationIsGone() {
        #expect(isGone(listed: false))
    }

    /// Minimized, hidden, other-Space, occluded and closed-but-retained windows are all still
    /// listed, so being listed must never count as gone.
    @Test func listedWindowIsNeverGone() {
        #expect(!isGone(listed: true))
    }

    /// FD-DD-B-002: a failed WindowServer query is no answer, not an empty list.
    @Test func unavailableObservationNeverEvicts() {
        #expect(!isGone(listed: nil))
    }

    /// FD-DD-B-001: a window cached while the observation was in flight cannot be judged by it.
    @Test func windowCachedAtOrAfterObservationStartIsNotJudged() {
        #expect(!isGone(listed: false, cachedSince: 1000))
        #expect(!isGone(listed: false, cachedSince: 1000.5))
    }

    @Test func windowWithUnknownCacheEntryTimeIsNotJudged() {
        #expect(!isGone(listed: false, cachedSince: nil))
    }

    @Test func windowlessEntriesAreNeverSwept() {
        #expect(!isGone(listed: false, windowless: true))
    }
}

// MARK: - Cache entry time Tests

@Suite(.serialized)
struct CacheEntryTimeTests {
    @MainActor private func window(_ id: CGWindowID) -> WindowInfo {
        let app = NSRunningApplication.current
        let ax = AXUIElementCreateApplication(app.processIdentifier)
        return WindowInfo(
            windowProvider: AXFallbackProvider(cgID: id),
            app: app,
            image: nil,
            axElement: ax,
            appAxElement: ax,
            closeButton: nil,
            lastAccessedTime: Date(),
            isMinimized: true,
            isHidden: false,
            readsAXTitle: false
        )
    }

    @Test @MainActor func entryTimeFollowsCacheMembership() throws {
        let cache = SpaceWindowCacheManager()
        let pid = NSRunningApplication.current.processIdentifier
        let id = CGWindowID.max - 200

        let before = ProcessInfo.processInfo.systemUptime
        cache.updateCache(pid: pid) { $0.insert(window(id)) }
        let first = try #require(cache.cachedSince(pid: pid, windowID: id))
        #expect(first >= before)

        var renamed = window(id)
        renamed.windowName = "renamed"
        cache.updateCache(pid: pid) { set in
            set = Set(set.filter { $0.id != id })
            set.insert(renamed)
        }
        #expect(cache.cachedSince(pid: pid, windowID: id) == first)

        cache.removeFromCache(pid: pid, windowId: id)
        #expect(cache.cachedSince(pid: pid, windowID: id) == nil)

        cache.writeCache(pid: pid, windowSet: [window(id)])
        let readded = try #require(cache.cachedSince(pid: pid, windowID: id))
        #expect(readded >= first)
        cache.writeCache(pid: pid, windowSet: [])
        #expect(cache.cachedSince(pid: pid, windowID: id) == nil)
    }

    @Test @MainActor func conditionalRemovalSparesAReaddedEntry() throws {
        let cache = SpaceWindowCacheManager()
        let pid = NSRunningApplication.current.processIdentifier
        let id = CGWindowID.max - 201

        cache.writeCache(pid: pid, windowSet: [window(id)])
        let judged = try #require(cache.cachedSince(pid: pid, windowID: id))

        cache.removeFromCache(pid: pid, windowId: id, onlyIfCachedSince: judged - 1)
        #expect(cache.readCache(pid: pid).contains { $0.id == id })

        cache.removeFromCache(pid: pid, windowId: id, onlyIfCachedSince: judged)
        #expect(!cache.readCache(pid: pid).contains { $0.id == id })
    }
}
