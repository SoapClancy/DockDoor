import AppKit
@testable import DockDoor
import Testing

@MainActor
struct TestHostLaunchTests {
    @Test func hostDetectsTestLaunch() {
        #expect(AppDelegate.isRunningUnitTests)
    }

    @Test func delegateStaysInstalledInTestHost() {
        #expect(NSApp.delegate is AppDelegate)
    }
}
