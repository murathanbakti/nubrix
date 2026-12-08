import Darwin

/// The Claude Code process a session runs in, as reported by the hook (`X-Nubrix-PID`).
/// `start` is the process start time in microseconds; it tells a reused pid apart.
struct AgentProcess: Equatable {
    let pid: pid_t
    let start: UInt64?
}

enum AgentProcessLookup: Equatable {
    case running(AgentProcess)
    case gone
    case unknown
}

struct AgentProcessProbe: Sendable {
    var lookup: @Sendable (pid_t) -> AgentProcessLookup

    static let system = AgentProcessProbe { systemLookup($0) }

    func track(_ pid: pid_t, current: AgentProcess?) -> AgentProcess? {
        if let current, current.pid == pid { return current }
        switch lookup(pid) {
        case .running(let process): return process
        case .gone: return AgentProcess(pid: pid, start: nil)
        case .unknown: return nil
        }
    }

    func hasExited(_ process: AgentProcess) -> Bool {
        switch lookup(process.pid) {
        case .gone:
            return true
        case .running(let now):
            guard let then = process.start, let started = now.start else { return false }
            return started != then
        case .unknown:
            return false
        }
    }

    static func systemLookup(_ pid: pid_t) -> AgentProcessLookup {
        guard pid > 1 else { return .unknown }
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        if sysctl(&mib, u_int(mib.count), &info, &size, nil, 0) == 0 {
            guard size > 0 else { return .gone }
            guard info.kp_eproc.e_ucred.cr_uid == getuid() else { return .unknown }
            let started = info.kp_proc.p_un.__p_starttime
            let micros = UInt64(max(0, started.tv_sec)) * 1_000_000 + UInt64(max(0, started.tv_usec))
            return .running(AgentProcess(pid: pid, start: micros))
        }
        if kill(pid, 0) != 0, errno == ESRCH { return .gone }
        return .unknown
    }
}
