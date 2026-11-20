import ApplicationServices
import Cocoa
@testable import DockDoor
import Foundation
import Testing

// Adopted from the ForgeDuet reviewer's round-01 regression (FD review, candidate 1).
@Suite(.serialized)
struct WindowPreviewTapRoutingTests {
    @MainActor private func fixture(minimized: Bool, hidden: Bool = false) -> WindowInfo {
        let app = NSRunningApplication.current
        let ax = AXUIElementCreateApplication(app.processIdentifier)
        return WindowInfo(
            windowProvider: AXFallbackProvider(cgID: CGWindowID.max - 100),
            app: app,
            image: nil,
            axElement: ax,
            appAxElement: ax,
            closeButton: nil,
            lastAccessedTime: Date(),
            isMinimized: minimized,
            isHidden: hidden,
            readsAXTitle: false
        )
    }

    @Test @MainActor func tappingEachWindowStateRoutesToOpenAction() throws {
        try #require(!NSEvent.modifierFlags.contains(.shift))
        for (minimized, hidden) in [(false, false), (true, false), (false, true)] {
            var actions: [WindowAction] = []
            var taps = 0
            let modifier = WindowPreviewInteractionModifier(
                windowInfo: fixture(minimized: minimized, hidden: hidden),
                windowSwitcherActive: true,
                dockPosition: .bottom,
                useCompactMode: false,
                handleWindowAction: { actions.append($0) },
                onTap: { taps += 1 }
            )
            modifier.handleWindowTap()
            #expect(actions == [.openAppWindow])
            #expect(taps == 0)
        }
    }
}
