@testable import DockDoor
import Foundation
import Testing

// MARK: - WindowLiveness Tests

struct WindowLivenessTests {
    private let snapshotTakenAt = Date(timeIntervalSinceReferenceDate: 1000)

    private func isGone(listed: Bool, windowless: Bool = false, createdAt: TimeInterval = 500) -> Bool {
        WindowLiveness.isGone(
            listed: listed,
            isWindowless: windowless,
            creationTime: Date(timeIntervalSinceReferenceDate: createdAt),
            snapshotTakenAt: snapshotTakenAt
        )
    }

    @Test func windowMissingFromWindowServerIsGone() {
        #expect(isGone(listed: false))
    }

    /// Minimized, hidden, other-Space, occluded and closed-but-retained windows are all still
    /// listed, so being listed must never count as gone.
    @Test func listedWindowIsNeverGone() {
        #expect(!isGone(listed: true))
    }

    @Test func windowNewerThanTheSnapshotIsNotJudged() {
        #expect(!isGone(listed: false, createdAt: 1500))
    }

    @Test func windowCreatedAtSnapshotTimeIsJudged() {
        #expect(isGone(listed: false, createdAt: 1000))
    }

    @Test func windowlessEntriesAreNeverSwept() {
        #expect(!isGone(listed: false, windowless: true))
    }
}
