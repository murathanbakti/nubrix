import Darwin
import Foundation

enum AntigravityExecutableLocator {
    static func candidates(home: String) -> [String] {
        [
            home + "/.local/bin/agy",
            "/opt/homebrew/bin/agy",
            "/usr/local/bin/agy",
            home + "/.antigravity/bin/agy",
            home + "/.gemini/antigravity/bin/agy"
        ]
    }

    static func locate(home: String? = ClaudeExecutableLocator.realHome(), uid: uid_t = getuid()) -> URL? {
        guard let home else { return nil }
        for path in candidates(home: home) {
            if let url = ClaudeExecutableLocator.validated(path, uid: uid) { return url }
        }
        return nil
    }
}

enum AntigravityPlanUsageParser {
    static let maxLimits = 16
    private static let minValidEpoch: TimeInterval = 86_400

    static func parse(_ data: Data, stderr: Data = Data(), now: Date = Date()) -> ProbeResult {
        if let root = extractJSONObject(data) {
            if let errorMessage = errorText(in: root), let mapped = classifyErrorText(errorMessage) {
                return .failure(mapped)
            }
            let parsed = interpret(root, now: now)
            if parsed.error == nil || parsed.error == .notSubscriber {
                return parsed
            }
        }
        if let combined = combinedText(data, stderr), let mapped = classifyErrorText(combined) {
            return .failure(mapped)
        }
        return .failure(.failed)
    }

    static func classifyErrorText(_ text: String) -> ProbeError? {
        let lower = text.lowercased()
        if lower.contains("please sign in") || lower.contains("not signed in")
            || lower.contains("agy login") || lower.contains("sign in to view")
            || lower.contains("unauthenticated") || lower.contains("authentication required") {
            return .signedOut
        }
        if lower.contains("api key") || lower.contains("no metered quota")
            || lower.contains("pay-as-you-go") || lower.contains("not available") {
            return .notSubscriber
        }
        if lower.contains("unknown command") || lower.contains("flag provided but not defined") {
            return .unsupported
        }
        return nil
    }

    private static func combinedText(_ stdout: Data, _ stderr: Data) -> String? {
        let parts = [stdout, stderr].compactMap { data -> String? in
            guard !data.isEmpty, let text = String(data: data, encoding: .utf8) else { return nil }
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        return parts.isEmpty ? nil : parts.joined(separator: "\n")
    }

    private static func extractJSONObject(_ data: Data) -> [String: Any]? {
        if let direct = ClaudePlanUsageProbe.jsonObject(data) {
            return direct
        }
        let lines = data.split(separator: 0x0A, omittingEmptySubsequences: true)
        for line in lines.reversed() where line.first == 0x7B {
            if let object = (try? JSONSerialization.jsonObject(with: Data(line))) as? [String: Any] {
                return object
            }
        }
        return nil
    }

    private static func errorText(in root: [String: Any]) -> String? {
        if let err = root["error"] as? String, !err.isEmpty { return err }
        if let errObj = root["error"] as? [String: Any], let msg = errObj["message"] as? String, !msg.isEmpty { return msg }
        if let command = root["command"] as? [String: Any], let err = command["error"] as? String, !err.isEmpty { return err }
        return nil
    }

    private static func interpret(_ root: [String: Any], now: Date) -> ProbeResult {
        let command = root["command"] as? [String: Any]
        let container = (command?["data"] as? [String: Any])
            ?? (root["data"] as? [String: Any])
            ?? root

        var rawEntries: [(bucket: [String: Any], groupName: String, bucketID: String?)] = []
        var sawStructuredContainer = false

        if let groups = container["groups"] as? [[String: Any]] {
            sawStructuredContainer = true
            for group in groups {
                let name = firstString(group, keys: ["name", "displayName", "display_name", "title", "description"]) ?? ""
                let buckets = (group["buckets"] as? [[String: Any]])
                    ?? (group["limits"] as? [[String: Any]])
                    ?? (group["quotas"] as? [[String: Any]])
                    ?? []
                for bucket in buckets {
                    rawEntries.append((bucket, name, nil))
                }
            }
        }

        if rawEntries.isEmpty,
           let buckets = (container["buckets"] as? [[String: Any]])
            ?? (container["limits"] as? [[String: Any]])
            ?? (container["quotas"] as? [[String: Any]]) {
            sawStructuredContainer = true
            for bucket in buckets {
                let name = firstString(bucket, keys: ["group", "groupName", "group_name"]) ?? ""
                rawEntries.append((bucket, name, nil))
            }
        }

        if rawEntries.isEmpty,
           let quotaMap = (container["quota"] as? [String: Any]) ?? (root["quota"] as? [String: Any]) {
            sawStructuredContainer = true
            for key in quotaMap.keys.sorted() {
                if let entry = quotaMap[key] as? [String: Any] {
                    rawEntries.append((entry, "", key))
                }
            }
        }

        var limits: [ProbeLimit] = []
        var hasSession = false
        var hasWeekly = false

        for entry in rawEntries.prefix(maxLimits * 2) {
            guard limits.count < maxLimits else { break }
            guard let built = buildLimit(entry.bucket, groupName: entry.groupName, fallbackID: entry.bucketID,
                                         now: now, hasSession: &hasSession, hasWeekly: &hasWeekly) else { continue }
            limits.append(built)
        }

        if !limits.isEmpty {
            return ProbeResult(limits: limits, fetchedAt: now.timeIntervalSince1970, error: nil)
        }
        return sawStructuredContainer ? .failure(.notSubscriber) : .failure(.failed)
    }

    private static func buildLimit(_ entry: [String: Any], groupName: String, fallbackID: String?, now: Date,
                                   hasSession: inout Bool, hasWeekly: inout Bool) -> ProbeLimit? {
        if let disabled = entry["disabled"] as? Bool, disabled { return nil }
        guard let usedPercent = extractUsedPercent(entry) else { return nil }

        let id = (firstString(entry, keys: ["id", "bucket_id", "bucketId", "key"]) ?? fallbackID ?? "").lowercased()
        let window = (firstString(entry, keys: ["window", "period", "duration", "kind"]) ?? "").lowercased()
        let name = firstString(entry, keys: ["name", "displayName", "display_name", "label", "title"]) ?? ""
        let lowerName = name.lowercased()
        let lowerGroup = groupName.lowercased()

        let isThirdParty = id.contains("3p") || id.contains("claude") || id.contains("gpt")
            || lowerGroup.contains("claude") || lowerGroup.contains("gpt")
            || lowerGroup.contains("third") || lowerGroup.contains("partner")
            || lowerName.contains("claude") || lowerName.contains("gpt")

        let isGemini = !isThirdParty && (id.contains("gemini") || lowerGroup.contains("gemini")
            || lowerName.contains("gemini") || lowerGroup.isEmpty)

        let isFiveHour = window == "5h" || window == "five_hour" || window == "5_hour" || window == "session"
            || id.contains("5h") || id.contains("five_hour") || id.contains("five-hour") || id.contains("session")
            || lowerName.contains("5-hour") || lowerName.contains("5 hour") || lowerName.contains("five hour")

        let isWeekly = window == "weekly" || window == "7d" || window == "week" || window == "weekly_all"
            || id.contains("weekly") || id.contains("7d") || id.contains("week")
            || lowerName.contains("weekly") || lowerName.contains("7-day") || lowerName.contains("7 day")

        let kind: String
        let group: String
        let scopeModel: String?

        if isGemini && isFiveHour && !hasSession {
            kind = "session"
            group = "gemini"
            scopeModel = nil
            hasSession = true
        } else if isGemini && isWeekly && !hasWeekly {
            kind = "weekly_all"
            group = "gemini"
            scopeModel = nil
            hasWeekly = true
        } else if isGemini && !isFiveHour && !isWeekly && !hasWeekly {
            kind = "weekly_all"
            group = "gemini"
            scopeModel = nil
            hasWeekly = true
        } else {
            kind = "weekly_scoped"
            group = isThirdParty ? "third_party" : "gemini"
            scopeModel = conciseScopeLabel(groupName: groupName, bucketName: name, id: id, isThirdParty: isThirdParty, isFiveHour: isFiveHour)
        }

        let resetsAt = extractResetsAt(entry, now: now)
        let severity: String
        if usedPercent >= 95 {
            severity = "critical"
        } else if usedPercent >= 80 {
            severity = "warning"
        } else {
            severity = "normal"
        }

        return ProbeLimit(
            kind: kind,
            group: group,
            percent: min(100, max(0, usedPercent)),
            resetsAt: resetsAt,
            isActive: usedPercent > 0 || resetsAt != nil,
            severity: severity,
            scopeModel: scopeModel
        )
    }

    private static func extractUsedPercent(_ entry: [String: Any]) -> Double? {
        if let remaining = finiteDouble(entry, keys: ["remaining_fraction", "remainingFraction"]) {
            let clamped = min(1, max(0, remaining))
            return (1 - clamped) * 100
        }
        if let used = finiteDouble(entry, keys: ["used_fraction", "usedFraction"]) {
            let clamped = min(1, max(0, used))
            return clamped * 100
        }
        if let remaining = finiteDouble(entry, keys: ["remaining_percent", "remainingPercent", "remaining_percentage"]) {
            let clamped = min(100, max(0, remaining))
            return 100 - clamped
        }
        if let used = finiteDouble(entry, keys: ["used_percent", "usedPercent", "used_percentage", "percent"]) {
            return min(100, max(0, used))
        }
        return nil
    }

    private static func extractResetsAt(_ entry: [String: Any], now: Date) -> Double? {
        for key in ["reset_time", "resetTime", "resets_at", "resetsAt"] {
            if let text = entry[key] as? String, !text.isEmpty,
               let parsed = ClaudePlanUsageParser.date(text),
               parsed.timeIntervalSince1970 > minValidEpoch {
                return parsed.timeIntervalSince1970
            }
            if let number = entry[key] as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() {
                let raw = number.doubleValue
                if raw.isFinite, raw > minValidEpoch {
                    return raw > 100_000_000_000 ? raw / 1000 : raw
                }
            }
        }
        if let seconds = finiteDouble(entry, keys: ["reset_in_seconds", "resetInSeconds"]), seconds > 0 {
            return now.timeIntervalSince1970 + seconds
        }
        return nil
    }

    private static func conciseScopeLabel(groupName: String, bucketName: String, id: String, isThirdParty: Bool, isFiveHour: Bool) -> String {
        if isThirdParty {
            return isFiveHour ? "3P (5h)" : "Claude/GPT"
        }
        let raw = !groupName.isEmpty ? groupName : (!bucketName.isEmpty ? bucketName : id)
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: " ._-+/&"))
        let cleaned = String(String.UnicodeScalarView(raw.unicodeScalars.filter { allowed.contains($0) }.prefix(32)))
            .trimmingCharacters(in: .whitespaces)
        return cleaned.isEmpty ? "Other" : cleaned
    }

    private static func firstString(_ dict: [String: Any], keys: [String]) -> String? {
        for key in keys {
            if let value = dict[key] as? String {
                let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { return trimmed }
            }
        }
        return nil
    }

    private static func finiteDouble(_ dict: [String: Any], keys: [String]) -> Double? {
        for key in keys {
            if let number = dict[key] as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() {
                let value = number.doubleValue
                if value.isFinite { return value }
            }
        }
        return nil
    }
}

enum AntigravityPlanUsageProbe {
    static let arguments = ["usage", "--json"]
    static let loginStatusArguments = ["login", "--status"]
    static let timeout: TimeInterval = 25
    static let authTimeout: TimeInterval = 12
    static let outputCap = 524_288
    static let errorCap = 65_536

    private static let gate = NSLock()
    private static var running = false

    static func fetch() -> ProbeResult {
        gate.lock()
        if running {
            gate.unlock()
            return .failure(.failed)
        }
        running = true
        gate.unlock()
        defer {
            gate.lock()
            running = false
            gate.unlock()
        }

        guard let home = ClaudeExecutableLocator.realHome() else { return .failure(.notInstalled) }
        guard let executable = AntigravityExecutableLocator.locate(home: home) else {
            return .failure(.notInstalled)
        }
        guard let directory = ClaudePlanUsageProbe.makeScratchDirectory() else { return .failure(.failed) }
        defer { try? FileManager.default.removeItem(at: directory) }

        let environment = [
            "HOME": home,
            "USER": NSUserName(),
            "LOGNAME": NSUserName(),
            "PATH": ClaudePlanUsageProbe.searchPath + ":" + home + "/.local/bin",
            "LANG": "en_US.UTF-8"
        ]

        let run = executeViaLaunchd(executable: executable, arguments: arguments, environment: environment,
                                    directory: directory, timeout: timeout)
        if !run.launched {
            return executeDirect(executable: executable, environment: environment, directory: directory)
        }
        let parsed = AntigravityPlanUsageParser.parse(run.stdout, stderr: run.stderr)
        if parsed.error == nil { return parsed }
        if parsed.error == .signedOut || parsed.error == .notSubscriber || parsed.error == .unsupported {
            return parsed
        }
        if run.timedOut { return .failure(.timeout) }
        if isSignedOut(executable: executable, environment: environment, directory: directory) {
            return .failure(.signedOut)
        }
        return parsed
    }

    private struct LaunchdRun {
        var launched = false
        var timedOut = false
        var exitCode: Int32?
        var stdout = Data()
        var stderr = Data()
    }

    private static func executeViaLaunchd(executable: URL, arguments: [String], environment: [String: String],
                                          directory: URL, timeout: TimeInterval, name: String = "agy") -> LaunchdRun {
        var run = LaunchdRun()
        let label = "dev.nubrix.agy-probe." + ClaudePlanUsageProbe.randomHex()
        let stdoutPath = directory.appendingPathComponent("\(name).out").path
        let stderrPath = directory.appendingPathComponent("\(name).err").path
        let exitPath = directory.appendingPathComponent("\(name).exit").path
        let exitTmpPath = directory.appendingPathComponent("\(name).exit.tmp").path

        let script = """
        cd "$1" && shift
        out="$1"; err="$2"; exit_tmp="$3"; exit_final="$4"
        shift 4
        "$@" >"$out" 2>"$err"
        rc=$?
        printf "%d" "$rc" >"$exit_tmp" && mv "$exit_tmp" "$exit_final"
        """

        var submit = [
            "submit", "-l", label, "-o", "/dev/null", "-e", "/dev/null", "--",
            "/bin/sh", "-c", script, "sh",
            directory.path, stdoutPath, stderrPath, exitTmpPath, exitPath,
            "/usr/bin/env", "-i"
        ]
        submit += environment.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }
        submit.append(executable.path)
        submit += arguments

        guard ProbeSpawner.runToCompletion(path: "/bin/launchctl", arguments: submit, directory: directory.path) == 0 else {
            _ = ProbeSpawner.runToCompletion(path: "/bin/launchctl", arguments: ["remove", label], directory: directory.path)
            return run
        }
        run.launched = true
        defer { ClaudePlanUsageProbe.removeJob(label, directory: directory.path) }

        let deadline = ProbeSpawner.monotonic() + timeout
        while true {
            Thread.sleep(forTimeInterval: 0.2)
            let exitData = ClaudePlanUsageProbe.readFile(exitPath, cap: 32)
            if !exitData.isEmpty {
                let codeText = String(data: exitData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                run.exitCode = Int32(codeText)
                run.stdout = ClaudePlanUsageProbe.readFile(stdoutPath, cap: outputCap)
                run.stderr = ClaudePlanUsageProbe.readFile(stderrPath, cap: errorCap)
                break
            }
            if ProbeSpawner.monotonic() >= deadline {
                run.timedOut = true
                run.stdout = ClaudePlanUsageProbe.readFile(stdoutPath, cap: outputCap)
                run.stderr = ClaudePlanUsageProbe.readFile(stderrPath, cap: errorCap)
                break
            }
        }
        return run
    }

    private static func executeDirect(executable: URL, environment: [String: String], directory: URL) -> ProbeResult {
        let run = ClaudePlanUsageProbe.execute(executable: executable, arguments: arguments, environment: environment,
                                               directory: directory, timeout: timeout, cap: outputCap)
        guard run.launched else { return .failure(.failed) }
        let parsed = AntigravityPlanUsageParser.parse(run.data)
        if parsed.error == nil { return parsed }
        if run.timedOut { return .failure(.timeout) }
        return parsed
    }

    private static func isSignedOut(executable: URL, environment: [String: String], directory: URL) -> Bool {
        let run = executeViaLaunchd(executable: executable, arguments: loginStatusArguments, environment: environment,
                                    directory: directory, timeout: authTimeout, name: "agy-auth")
        guard run.launched, !run.timedOut else { return false }
        if let code = run.exitCode { return code != 0 }
        if let text = String(data: run.stderr, encoding: .utf8) ?? String(data: run.stdout, encoding: .utf8),
           AntigravityPlanUsageParser.classifyErrorText(text) == .signedOut {
            return true
        }
        return false
    }
}
