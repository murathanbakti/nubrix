import XCTest
@testable import Nubrix

final class InboxTabReachabilityTests: XCTestCase {
    func testGitHubAndNotchctlNeedTheDevTab() {
        let withoutDev: [NotchViews] = [.home, .agents, .controls]
        XCTAssertFalse(InboxSource.github.isReachable(visibleTabs: withoutDev))
        XCTAssertFalse(InboxSource.notchctl.isReachable(visibleTabs: withoutDev))
        XCTAssertTrue(InboxSource.github.isReachable(visibleTabs: withoutDev + [.dev]))
        XCTAssertTrue(InboxSource.notchctl.isReachable(visibleTabs: withoutDev + [.dev]))
    }

    func testClaudeAndSystemNeedTheirTabs() {
        XCTAssertFalse(InboxSource.claude.isReachable(visibleTabs: [.home]))
        XCTAssertTrue(InboxSource.claude.isReachable(visibleTabs: [.home, .agents]))
        XCTAssertFalse(InboxSource.system.isReachable(visibleTabs: [.home]))
        XCTAssertTrue(InboxSource.system.isReachable(visibleTabs: [.notifications]))
    }

    func testNubrixNoticesAreAlwaysKept() {
        XCTAssertTrue(InboxSource.nubrix.isReachable(visibleTabs: []))
        XCTAssertTrue(InboxSource.nubrix.isReachable(visibleTabs: [.agents]))
    }
}
