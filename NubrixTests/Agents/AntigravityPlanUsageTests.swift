import Defaults
import XCTest
@testable import Nubrix

private struct FakePlanFetcher: ClaudePlanFetching {
    let result: ClaudePlanFetchResult
    func fetch() async -> ClaudePlanFetchResult { result }
}

@MainActor
final class AntigravityPlanUsageTests: XCTestCase {
    private var savedEnabled = true
    private var savedHome = true
    private var savedCache: Data?
    private var savedAlerts: [String] = []

    override func setUp() async throws {
        savedEnabled = Defaults[.antigravityUsageEnabled]
        savedHome = Defaults[.homeShowAntigravityUsage]
        savedCache = Defaults[.antigravityPlanUsageCache]
        savedAlerts = Defaults[.antigravityPlanAlertKeys]
        Defaults[.antigravityUsageEnabled] = true
        Defaults[.homeShowAntigravityUsage] = true
        Defaults[.antigravityPlanUsageCache] = nil
        Defaults[.antigravityPlanAlertKeys] = []
    }

    override func tearDown() async throws {
        Defaults[.antigravityUsageEnabled] = savedEnabled
        Defaults[.homeShowAntigravityUsage] = savedHome
        Defaults[.antigravityPlanUsageCache] = savedCache
        Defaults[.antigravityPlanAlertKeys] = savedAlerts
    }

    func testResolverBuildsFiveHourWeeklyAndScopedSummary() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let snapshot = ClaudePlanSnapshot(
            limits: [
                ClaudePlanLimit(kind: ClaudePlanLimit.sessionKind, group: "gemini", percent: 32, resetsAt: now.addingTimeInterval(3600)),
                ClaudePlanLimit(kind: ClaudePlanLimit.weeklyKind, group: "gemini", percent: 18, resetsAt: now.addingTimeInterval(86400 * 3)),
                ClaudePlanLimit(kind: ClaudePlanLimit.scopedKind, group: "third_party", percent: 55, resetsAt: now.addingTimeInterval(86400), scopeModel: "Claude/GPT")
            ],
            fetchedAt: now
        )

        let summary = AntigravityUsageResolver.summary(plan: snapshot, now: now)
        XCTAssertNotNil(summary)
        XCTAssertEqual(summary?.fiveHour.source, .official)
        XCTAssertEqual(summary?.fiveHour.percent, 32)
        XCTAssertEqual(summary?.sevenDay.source, .official)
        XCTAssertEqual(summary?.sevenDay.percent, 18)
        XCTAssertEqual(summary?.primaryScoped?.name, "Claude/GPT")
        XCTAssertEqual(summary?.primaryScoped?.percent, 55)
    }

    func testResolverHandlesWeeklyOnlyPlanAndPastReset() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let snapshot = ClaudePlanSnapshot(
            limits: [
                ClaudePlanLimit(kind: ClaudePlanLimit.weeklyKind, group: "gemini", percent: 64, resetsAt: now.addingTimeInterval(-60))
            ],
            fetchedAt: now.addingTimeInterval(-120)
        )

        let summary = AntigravityUsageResolver.summary(plan: snapshot, now: now)
        XCTAssertNotNil(summary)
        XCTAssertEqual(summary?.fiveHour.source, .estimate)
        XCTAssertEqual(summary?.sevenDay.source, .official)
        XCTAssertEqual(summary?.sevenDay.percent, 0)
        XCTAssertTrue(summary?.sevenDay.didReset == true)
    }

    func testStoreTracksSuccessSignedOutAndNotInstalledVisibility() async {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let snapshot = ClaudePlanSnapshot(
            limits: [
                ClaudePlanLimit(kind: ClaudePlanLimit.sessionKind, group: "gemini", percent: 25, resetsAt: now.addingTimeInterval(3600)),
                ClaudePlanLimit(kind: ClaudePlanLimit.weeklyKind, group: "gemini", percent: 12, resetsAt: now.addingTimeInterval(86400 * 5))
            ],
            fetchedAt: now
        )

        let store = AntigravityPlanUsageStore(fetcher: FakePlanFetcher(result: .success(snapshot)))
        await store.refresh()
        XCTAssertEqual(store.snapshot?.limits.count, 2)
        XCTAssertNil(store.failure)
        XCTAssertTrue(store.showsHomeCard)

        store.handle(.failure(.signedOut), now: now)
        XCTAssertNil(store.snapshot)
        XCTAssertEqual(store.failure, .signedOut)
        XCTAssertTrue(store.showsHomeCard)

        store.handle(.failure(.notInstalled), now: now)
        XCTAssertNil(store.snapshot)
        XCTAssertEqual(store.failure, .notInstalled)
        XCTAssertFalse(store.showsHomeCard)
    }

    func testLocalizedStatusAndTooltipStrings() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let snapshot = ClaudePlanSnapshot(
            limits: [
                ClaudePlanLimit(kind: ClaudePlanLimit.sessionKind, group: "gemini", percent: 40, resetsAt: now.addingTimeInterval(3600))
            ],
            fetchedAt: now
        )
        let summary = AntigravityUsageResolver.summary(plan: snapshot, now: now)!

        let trTooltip = AntigravityUsageText.tooltip(summary, now: now, locale: Locale(identifier: "tr_TR"))
        XCTAssertTrue(trTooltip.contains("Oturum"))
        XCTAssertTrue(trTooltip.contains("Gemini Antigravity"))

        let enTooltip = AntigravityUsageText.tooltip(summary, now: now, locale: Locale(identifier: "en_US"))
        XCTAssertTrue(enTooltip.contains("Session"))
        XCTAssertTrue(enTooltip.contains("Gemini Antigravity"))

        let signedOutTR = AntigravitySettings.statusText(enabled: true, isRefreshing: false, summary: nil, failure: .signedOut, locale: Locale(identifier: "tr_TR"))
        XCTAssertTrue(signedOutTR.contains("agy login"))
    }
}
