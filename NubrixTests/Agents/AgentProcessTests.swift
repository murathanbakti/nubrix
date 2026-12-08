import Defaults
import XCTest
@testable import Nubrix

final class AgentProcessProbeTests: XCTestCase {
    private func probe(_ result: AgentProcessLookup) -> AgentProcessProbe {
        AgentProcessProbe { _ in result }
    }

    func testSystemLookupFindsOwnProcess() {
        guard case .running(let process) = AgentProcessProbe.systemLookup(getpid()) else {
            return XCTFail("own process not found")
        }
        XCTAssertEqual(process.pid, getpid())
        XCTAssertNotNil(process.start)
    }

    func testSystemLookupSeesAnotherProcessExit() throws {
        let child = Process()
        child.executableURL = URL(fileURLWithPath: "/bin/sleep")
        child.arguments = ["30"]
        try child.run()
        let pid = child.processIdentifier
        guard case .running(let process) = AgentProcessProbe.systemLookup(pid) else {
            child.terminate()
            return XCTFail("running child not found")
        }
        XCTAssertEqual(process.pid, pid)
        XCTAssertNotNil(process.start)
        XCTAssertFalse(AgentProcessProbe.system.hasExited(process))

        child.terminate()
        child.waitUntilExit()
        XCTAssertEqual(AgentProcessProbe.systemLookup(pid), .gone)
        XCTAssertTrue(AgentProcessProbe.system.hasExited(process))
    }

    func testSystemLookupIgnoresLaunchdAndInvalidPids() {
        XCTAssertEqual(AgentProcessProbe.systemLookup(1), .unknown)
        XCTAssertEqual(AgentProcessProbe.systemLookup(0), .unknown)
        XCTAssertEqual(AgentProcessProbe.systemLookup(-4), .unknown)
    }

    func testTrackKeepsTheSameProcessWithoutLookup() {
        let current = AgentProcess(pid: 42, start: 7)
        let probe = AgentProcessProbe { _ in
            XCTFail("no lookup expected for the same pid")
            return .unknown
        }
        XCTAssertEqual(probe.track(42, current: current), current)
    }

    func testTrackRecordsANewProcess() {
        let next = AgentProcess(pid: 43, start: 9)
        XCTAssertEqual(probe(.running(next)).track(43, current: AgentProcess(pid: 42, start: 7)), next)
        XCTAssertEqual(probe(.running(next)).track(43, current: nil), next)
    }

    func testTrackGoneKeepsThePidSoTheSweepEndsIt() {
        XCTAssertEqual(probe(.gone).track(43, current: nil), AgentProcess(pid: 43, start: nil))
    }

    func testTrackUnknownForgetsTheProcess() {
        XCTAssertNil(probe(.unknown).track(43, current: AgentProcess(pid: 42, start: 7)))
    }

    func testHasExited() {
        let process = AgentProcess(pid: 42, start: 7)
        XCTAssertTrue(probe(.gone).hasExited(process))
        XCTAssertFalse(probe(.running(process)).hasExited(process))
        XCTAssertTrue(probe(.running(AgentProcess(pid: 42, start: 8))).hasExited(process), "reused pid")
        XCTAssertFalse(probe(.running(AgentProcess(pid: 42, start: nil))).hasExited(process))
        XCTAssertFalse(probe(.running(process)).hasExited(AgentProcess(pid: 42, start: nil)))
        XCTAssertFalse(probe(.unknown).hasExited(process))
    }
}

final class AgentRouteProcessIDTests: XCTestCase {
    private let token = String(repeating: "a", count: 64)

    private func processID(_ header: String?) -> pid_t? {
        var headers = ["authorization": "Bearer \(token)"]
        if let header { headers["x-nubrix-pid"] = header }
        let body = Data(#"{"hook_event_name":"Stop","session_id":"s","cwd":"/tmp"}"#.utf8)
        let request = HTTPRequest(method: "POST", path: AgentRoute.hookPath, headers: headers, body: body)
        guard case .hook(let event) = AgentRoute.resolve(request, token: token).action else {
            XCTFail("no hook event")
            return nil
        }
        return event.processID
    }

    func testAcceptsAPid() {
        XCTAssertEqual(processID("4242"), 4242)
        XCTAssertEqual(processID("2"), 2)
    }

    func testRejectsMissingOrInvalidPids() {
        XCTAssertNil(processID(nil))
        for value in ["", "0", "1", "-5", "+5", " 12", "12 ", "12a", "0x1F", "\u{0663}", "12345678901", "4294967296"] {
            XCTAssertNil(processID(value), "accepted \(value.debugDescription)")
        }
    }
}

@MainActor
final class AgentSessionStoreProcessTests: XCTestCase {
    private final class Table: @unchecked Sendable {
        private let lock = NSLock()
        private var results: [pid_t: AgentProcessLookup] = [:]

        subscript(pid: pid_t) -> AgentProcessLookup {
            get { lock.withLock { results[pid] ?? .unknown } }
            set { lock.withLock { results[pid] = newValue } }
        }
    }

    private var savedEnabled = false
    private var savedActivity: Date?
    private var ledgerURL: URL!
    private var table: Table!
    private var store: AgentSessionStore!

    override func setUp() async throws {
        savedEnabled = Defaults[.claudeEnabled]
        savedActivity = Defaults[.claudeLastActivity]
        Defaults[.claudeEnabled] = true
        ledgerURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("nubrix-test-ledger-\(UUID().uuidString).json")
        let table = Table()
        self.table = table
        store = AgentSessionStore(ledgerURL: ledgerURL, processProbe: AgentProcessProbe { table[$0] })
    }

    override func tearDown() async throws {
        for session in store.sessions { send("SessionEnd", session: session.id) }
        store.deactivate()
        store = nil
        Defaults[.claudeLastActivity] = savedActivity
        Defaults[.claudeEnabled] = savedEnabled
        try? FileManager.default.removeItem(at: ledgerURL)
    }

    private func send(_ name: String, session: String, pid: pid_t? = nil) {
        let json = #"{"hook_event_name":"\#(name)","session_id":"\#(session)","cwd":"/tmp/vlogkit","tool_name":"Bash"}"#
        guard var event = AgentHookEvent(json: Data(json.utf8)) else { return XCTFail("bad event") }
        event.processID = pid
        store.apply(event)
    }

    func testWorkingSessionEndsWhenItsProcessExits() {
        table[500] = .running(AgentProcess(pid: 500, start: 1))
        send("PreToolUse", session: "a", pid: 500)
        XCTAssertEqual(store.session("a")?.process, AgentProcess(pid: 500, start: 1))
        XCTAssertEqual(store.activeCount, 1)

        store.pruneExitedProcesses()
        XCTAssertNotNil(store.session("a"), "process still running")

        table[500] = .gone
        store.pruneExitedProcesses()
        XCTAssertNil(store.session("a"))
        XCTAssertEqual(store.activeCount, 0)
    }

    func testReusedPidEndsTheSession() {
        table[501] = .running(AgentProcess(pid: 501, start: 1))
        send("PreToolUse", session: "b", pid: 501)
        table[501] = .running(AgentProcess(pid: 501, start: 2))
        store.pruneExitedProcesses()
        XCTAssertNil(store.session("b"))
    }

    func testEventsWithoutAPidKeepTheKnownProcess() {
        table[502] = .running(AgentProcess(pid: 502, start: 1))
        send("PreToolUse", session: "c", pid: 502)
        send("PostToolUse", session: "c")
        XCTAssertEqual(store.session("c")?.process?.pid, 502)
    }

    func testSessionWithoutAPidIsNeverPruned() {
        send("PreToolUse", session: "d")
        XCTAssertNil(store.session("d")?.process)
        store.pruneExitedProcesses()
        XCTAssertNotNil(store.session("d"))
    }

    func testUnknownProcessIsNeverPruned() {
        table[503] = .unknown
        send("PreToolUse", session: "e", pid: 503)
        XCTAssertNil(store.session("e")?.process)
        store.pruneExitedProcesses()
        XCTAssertNotNil(store.session("e"))
    }

    func testResumedSessionFollowsTheNewProcess() {
        table[504] = .running(AgentProcess(pid: 504, start: 1))
        send("PreToolUse", session: "f", pid: 504)
        table[504] = .gone
        table[505] = .running(AgentProcess(pid: 505, start: 3))
        send("PreToolUse", session: "f", pid: 505)
        store.pruneExitedProcesses()
        XCTAssertEqual(store.session("f")?.process?.pid, 505)
    }
}
