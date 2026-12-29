import AppKit
import Combine
import Defaults
import Foundation
import IOKit.ps

struct XPCAntigravityPlanFetcher: ClaudePlanFetching {
    func fetch() async -> ClaudePlanFetchResult {
        await withTaskGroup(of: ClaudePlanFetchResult.self) { group in
            group.addTask { await XPCHelperClient.shared.fetchAntigravityPlanUsage() }
            group.addTask {
                try? await Task.sleep(for: .seconds(ClaudePlanPolicy.requestTimeout))
                return .failure(.timeout)
            }
            let first = await group.next() ?? .failure(.failed)
            group.cancelAll()
            return first
        }
    }
}

enum AntigravityUsageResolver {
    static func summary(plan: ClaudePlanSnapshot?, now: Date) -> ClaudeUsageSummary? {
        guard let plan else { return nil }
        let officialFive = ClaudeUsageResolver.planValue(plan.session, fetchedAt: plan.fetchedAt, now: now)
        let officialSeven = ClaudeUsageResolver.planValue(plan.weekly, fetchedAt: plan.fetchedAt, now: now)
        let scoped = plan.limits
            .filter { $0.kind == ClaudePlanLimit.scopedKind && $0.scopeModel != nil && $0.percent.isFinite && $0.percent > 0 }
            .map { limit -> ClaudeUsageScoped in
                let passed = limit.resetsAt.map { $0 <= now } ?? false
                return ClaudeUsageScoped(
                    name: limit.scopeModel ?? "",
                    percent: passed ? 0 : max(0, limit.percent),
                    resetsAt: limit.resetsAt,
                    didReset: passed
                )
            }
        guard officialFive != nil || officialSeven != nil || !scoped.isEmpty else { return nil }
        let fiveRow = row(officialFive)
        let sevenRow = row(officialSeven)
        return ClaudeUsageSummary(
            fiveHour: fiveRow,
            sevenDay: sevenRow,
            daily: [],
            scoped: scoped,
            planFetchedAt: plan.fetchedAt
        )
    }

    private static func row(_ official: ClaudeUsageResolver.OfficialValue?) -> ClaudeUsageRow {
        if let official {
            return ClaudeUsageRow(
                source: .official,
                percent: official.percent,
                resetsAt: official.resetsAt,
                totals: .zero,
                relative: nil,
                origin: .plan,
                updatedAt: official.updatedAt,
                didReset: official.didReset
            )
        }
        return ClaudeUsageRow(source: .estimate, percent: nil, resetsAt: nil, totals: .zero, relative: nil)
    }
}

enum AntigravityUsageText {
    static func tooltip(_ summary: ClaudeUsageSummary, now: Date, locale: Locale, calendar: Calendar = .current) -> String {
        let tr = ClaudeUsageText.isTurkish(locale)
        let used = tr ? " kullanıldı" : " used"

        func officialLine(_ name: String, percent: Double, reset: Date?, didReset: Bool) -> String {
            var text = name + ": " + ClaudeUsageText.percent(percent, locale: locale) + used
            if let caption = ClaudeUsageText.resetCaption(reset, didReset: didReset, now: now, locale: locale, calendar: calendar) {
                text += " · " + caption
            }
            return text
        }

        var lines: [String] = []
        if summary.fiveHour.source == .official, let percent = summary.fiveHour.percent {
            lines.append(officialLine(ClaudeUsageText.session(locale), percent: percent,
                                      reset: summary.fiveHour.resetsAt, didReset: summary.fiveHour.didReset))
        }
        if summary.sevenDay.source == .official, let percent = summary.sevenDay.percent {
            lines.append(officialLine(ClaudeUsageText.week(locale), percent: percent,
                                      reset: summary.sevenDay.resetsAt, didReset: summary.sevenDay.didReset))
        }
        for scoped in summary.scoped {
            lines.append(officialLine(scoped.name, percent: scoped.percent, reset: scoped.resetsAt, didReset: scoped.didReset))
        }
        if let fetched = summary.planFetchedAt {
            let when = ClaudeUsageText.clock(fetched, locale: locale, calendar: calendar)
            lines.append(tr ? "Resmi kullanım: Gemini Antigravity (agy usage) · güncelleme \(when)"
                            : "Official usage from Gemini Antigravity (agy usage) · updated \(when)")
            if summary.isPlanStale(now: now) {
                lines.append(tr ? "Veri 30 dakikadan eski; yenilenemedi."
                                : "Data is older than 30 minutes; refresh is not succeeding.")
            }
        }
        return lines.joined(separator: "\n")
    }

    static func statusText(for failure: ClaudePlanFailure?, locale: Locale = .current) -> String? {
        guard let failure else { return nil }
        let tr = ClaudeUsageText.isTurkish(locale)
        switch failure {
        case .notInstalled:
            return tr ? "Antigravity CLI (agy) bulunamadı" : "Antigravity CLI (agy) not found"
        case .signedOut:
            return tr ? "Giriş gerekli: agy login" : "Sign-in needed: agy login"
        case .notSubscriber:
            return tr ? "Bu planda kota bilgisi yok" : "No metered quota for this plan"
        case .unsupported:
            return tr ? "Kota için Antigravity CLI'yi güncelleyin" : "Update Antigravity CLI (agy) to see quota"
        case .timeout:
            return tr ? "agy yanıt vermedi (zaman aşımı)" : "agy timed out"
        case .failed:
            return tr ? "Antigravity kullanımı alınamadı" : "Could not read Antigravity usage"
        }
    }
}

@MainActor
final class AntigravityPlanUsageStore: ObservableObject {
    static let shared = AntigravityPlanUsageStore()

    @Published private(set) var snapshot: ClaudePlanSnapshot?
    @Published private(set) var failure: ClaudePlanFailure?
    @Published private(set) var isRefreshing = false

    private let fetcher: ClaudePlanFetching
    private let lastActivity: @MainActor () -> Date?
    private var fetchedAt: Date?
    private var lastAttempt: Date?
    private var failures = 0
    private var inFlight = false
    private var started = false
    private var wantsStart = false
    private var sleeping = false
    private var locked = false
    private var loop: Task<Void, Never>?
    private var tracker: ClaudePlanAlertTracker
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []
    private var powerSource: CFRunLoopSource?
    private var lastOnBattery = false
    private var settingCancellable: AnyCancellable?

    init(fetcher: ClaudePlanFetching = XPCAntigravityPlanFetcher(),
         lastActivity: @escaping @MainActor () -> Date? = { Defaults[.antigravityLastActivity] }) {
        self.fetcher = fetcher
        self.lastActivity = lastActivity
        tracker = ClaudePlanAlertTracker(fired: Set(Defaults[.antigravityPlanAlertKeys]))
        settingCancellable = Defaults.publisher(.antigravityUsageEnabled, options: [])
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.settingChanged() }
    }

    deinit {
        for (center, token) in observers { center.removeObserver(token) }
        if let powerSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), powerSource, .defaultMode) }
    }

    var isEnabled: Bool { Defaults[.antigravityUsageEnabled] }
    var isPaused: Bool { sleeping || locked }

    var statusText: String? {
        guard snapshot == nil, let failure else { return nil }
        switch failure {
        case .timeout, .failed: return nil
        default: return AntigravityUsageText.statusText(for: failure)
        }
    }

    var current: ClaudePlanSnapshot? {
        guard isEnabled, let snapshot else { return nil }
        return ClaudePlanSnapshot(limits: snapshot.limits, fetchedAt: fetchedAt ?? snapshot.fetchedAt)
    }

    var showsHomeCard: Bool {
        guard isEnabled, Defaults[.homeShowAntigravityUsage] else { return false }
        return snapshot != nil || failure == .signedOut
    }

    func summary(now: Date = Date()) -> ClaudeUsageSummary? {
        guard isEnabled else { return nil }
        return AntigravityUsageResolver.summary(plan: current, now: now)
    }

    private static var onBattery: Bool {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let type = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() as String? else { return false }
        return type == kIOPSBatteryPowerValue
    }

    func start() {
        guard !started else { return }
        wantsStart = true
        guard isEnabled else { return }
        beginIfNeeded(initialDelay: 4)
    }

    func noteActivity() {
        let now = Date()
        if Defaults[.antigravityLastActivity].map({ now.timeIntervalSince($0) >= 60 }) ?? true {
            Defaults[.antigravityLastActivity] = now
        }
        guard started, isEnabled, !isPaused, shouldRefreshNow(now: now) else { return }
        restartLoop(initialDelay: 2)
    }

    func notchOpened() {
        let now = Date()
        guard started, isEnabled, !isPaused else { return }
        guard shouldRefreshNow(now: now) else { return }
        restartLoop(initialDelay: 0)
    }

    func refreshNow() {
        guard isEnabled else { return }
        failures = 0
        if !started {
            wantsStart = true
            beginIfNeeded(initialDelay: 0)
        } else {
            restartLoop(initialDelay: 0)
        }
    }

    func settingChanged() {
        if isEnabled {
            failures = 0
            if wantsStart && !started {
                beginIfNeeded(initialDelay: 0)
            } else if started {
                restartLoop(initialDelay: 0)
            }
        } else {
            loop?.cancel()
            loop = nil
            if snapshot != nil { snapshot = nil }
            if failure != nil { failure = nil }
            fetchedAt = nil
            Defaults[.antigravityPlanUsageCache] = nil
        }
    }

    func setPaused(sleeping: Bool? = nil, locked: Bool? = nil) {
        let before = isPaused
        if let sleeping { self.sleeping = sleeping }
        if let locked { self.locked = locked }
        if isPaused {
            loop?.cancel()
            loop = nil
        } else if before {
            rescheduleLoop()
        }
    }

    private func beginIfNeeded(initialDelay: TimeInterval) {
        guard !started else { return }
        started = true
        restoreCache()
        registerObservers()
        registerPowerSource()
        restartLoop(initialDelay: initialDelay)
    }

    private func shouldRefreshNow(now: Date) -> Bool {
        let base = effectiveBase(now: now)
        return ClaudePlanPolicy.shouldRefreshOnOpen(
            lastAttempt: lastAttempt,
            lastSuccess: fetchedAt,
            failures: failures,
            base: base,
            hardFailure: failure?.isHard == true,
            now: now
        )
    }

    private func effectiveBase(now: Date) -> TimeInterval {
        let base: TimeInterval
        if let activity = lastActivity(), now.timeIntervalSince(activity) <= ClaudePlanPolicy.activityWindow {
            base = ClaudePlanPolicy.activeInterval
        } else {
            base = ClaudePlanPolicy.idleInterval
        }
        if ProcessInfo.processInfo.isLowPowerModeEnabled { return base * ClaudePlanPolicy.lowPowerFactor }
        return Self.onBattery ? base * ClaudePlanPolicy.batteryFactor : base
    }

    private func timerDelay(now: Date) -> TimeInterval {
        if failure?.isHard == true { return ClaudePlanPolicy.hardRetryInterval }
        let base = effectiveBase(now: now)
        return min(ClaudePlanPolicy.maxDelay, ClaudePlanPolicy.delay(base: base, failures: failures))
    }

    private func powerStateChanged() {
        rescheduleLoop()
    }

    private func powerSourceChanged() {
        let onBattery = Self.onBattery
        guard onBattery != lastOnBattery else { return }
        lastOnBattery = onBattery
        rescheduleLoop()
    }

    private func registerPowerSource() {
        lastOnBattery = Self.onBattery
        let context = Unmanaged.passUnretained(self).toOpaque()
        guard let source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            let store = Unmanaged<AntigravityPlanUsageStore>.fromOpaque(context).takeUnretainedValue()
            Task { @MainActor in store.powerSourceChanged() }
        }, context)?.takeRetainedValue() else { return }
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
        powerSource = source
    }

    private func rescheduleLoop() {
        let now = Date()
        guard started, isEnabled, !isPaused else { return }
        let delay = timerDelay(now: now)
        restartLoop(initialDelay: ClaudePlanPolicy.resumeWait(lastAttempt: lastAttempt, delay: delay, now: now, minimum: 5))
    }

    private func restartLoop(initialDelay: TimeInterval) {
        loop?.cancel()
        guard started, isEnabled, !isPaused else { return }
        loop = Task { [weak self] in
            if initialDelay > 0 { try? await Task.sleep(for: .seconds(initialDelay)) }
            while !Task.isCancelled {
                guard let self, self.isEnabled, !self.isPaused else { return }
                await self.refresh()
                if Task.isCancelled { return }
                let delay = self.timerDelay(now: Date())
                try? await Task.sleep(for: .seconds(delay))
            }
        }
    }

    func refresh() async {
        guard !inFlight, isEnabled else { return }
        inFlight = true
        isRefreshing = true
        lastAttempt = Date()
        let result = await fetcher.fetch()
        inFlight = false
        isRefreshing = false
        guard isEnabled else { return }
        handle(result, now: Date())
    }

    func handle(_ result: ClaudePlanFetchResult, now: Date) {
        switch result {
        case .success(let fresh):
            failures = 0
            if failure != nil { failure = nil }
            fetchedAt = fresh.fetchedAt
            if snapshot?.limits != fresh.limits { snapshot = fresh }
            persist(fresh)
            deliver(tracker.newAlerts(for: fresh, now: now))
            Defaults[.antigravityPlanAlertKeys] = tracker.fired.sorted()
        case .failure(let reason):
            failures = min(failures + 1, 8)
            if failure != reason { failure = reason }
            if reason == .signedOut || reason == .notInstalled || reason == .notSubscriber {
                if snapshot != nil { snapshot = nil }
                fetchedAt = nil
                Defaults[.antigravityPlanUsageCache] = nil
            }
        }
    }

    private func deliver(_ alerts: [ClaudePlanAlert]) {
        for alert in alerts {
            NubrixInbox.shared.planUsage(alert, provider: "Gemini")
            AgentSessionStore.shared.showPlanUsageBanner(alert, provider: "Gemini")
        }
    }

    private func persist(_ snapshot: ClaudePlanSnapshot) {
        Defaults[.antigravityPlanUsageCache] = try? JSONEncoder().encode(snapshot)
    }

    private func restoreCache() {
        guard isEnabled, let data = Defaults[.antigravityPlanUsageCache], data.count <= ClaudePlanFetchResult.maxEnvelopeBytes,
              let cached = try? JSONDecoder().decode(ClaudePlanSnapshot.self, from: data) else { return }
        snapshot = cached
        fetchedAt = cached.fetchedAt
    }

    private func registerObservers() {
        let workspace = NSWorkspace.shared.notificationCenter
        let distributed = DistributedNotificationCenter.default()
        func watch(_ center: NotificationCenter, _ name: Notification.Name,
                   _ action: @escaping @MainActor @Sendable (AntigravityPlanUsageStore) -> Void) {
            let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in if let self { action(self) } }
            }
            observers.append((center, token))
        }
        watch(.default, .NSProcessInfoPowerStateDidChange) { $0.powerStateChanged() }
        watch(workspace, NSWorkspace.willSleepNotification) { $0.setPaused(sleeping: true) }
        watch(workspace, NSWorkspace.didWakeNotification) { $0.setPaused(sleeping: false) }
        watch(workspace, NSWorkspace.screensDidSleepNotification) { $0.setPaused(sleeping: true) }
        watch(workspace, NSWorkspace.screensDidWakeNotification) { $0.setPaused(sleeping: false) }
        watch(workspace, NSWorkspace.sessionDidResignActiveNotification) { $0.setPaused(locked: true) }
        watch(workspace, NSWorkspace.sessionDidBecomeActiveNotification) { $0.setPaused(locked: false) }
        watch(distributed, Notification.Name("com.apple.screenIsLocked")) { $0.setPaused(locked: true) }
        watch(distributed, Notification.Name("com.apple.screenIsUnlocked")) { $0.setPaused(locked: false) }
    }
}
