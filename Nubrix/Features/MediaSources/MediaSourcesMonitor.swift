import AppKit
import Combine
import Defaults
import SwiftUI

/// Lists the apps with media other than the one the Home player shows, and controls the ones that can be scripted.
///
/// MediaRemote only answers an entitled process, so the list comes from `nubrix-media-sources.pl`
/// running in `/usr/bin/perl`, the same way `NowPlayingController` runs the adapter. The helper runs
/// only while the Now Playing source is the active music source and Show other media sources is on.
///
/// MediaRemote sends every command to the app that is Now Playing, whatever player it is given, so
/// the other sources are controlled with AppleScript, and only apps with a known scripting route get controls.
@MainActor
final class MediaSourcesMonitor: ObservableObject {
    static let shared = MediaSourcesMonitor()

    nonisolated static let maxRows = 3
    nonisolated static let rowHeight: CGFloat = 26
    nonisolated static let rowSpacing: CGFloat = 4
    nonisolated static let listTopPadding: CGFloat = 4

    /// Height the Home tab adds for `rows` rows under the player.
    nonisolated static func listHeight(rows: Int) -> CGFloat {
        guard rows > 0 else { return 0 }
        return listTopPadding + CGFloat(rows) * rowHeight + CGFloat(rows - 1) * rowSpacing
    }

    private static let maxRestartDelay: TimeInterval = 30
    /// A helper that ran this long before it died restarts after the shortest delay again.
    private static let healthyRunTime: TimeInterval = 30

    /// Sources the Home player does not show, playing ones first, at most `maxRows`.
    @Published private(set) var otherSources: [MediaSource] = []

    private var sources: [MediaSource] = []
    private var nowPlayingActive = false
    private var process: Process?
    private var launchedAt = Date.distantPast
    /// Bumped whenever a helper is launched or stopped, so output and exits of an old one are ignored.
    private var generation = 0
    private var restartDelay: TimeInterval = 1
    private var restartTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()

    private init() {
        Defaults.publisher(.showOtherMediaSources, options: [])
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.sync() }
            .store(in: &cancellables)
        // The source the player shows can change before the helper's `isNowPlaying` catches up.
        Publishers.CombineLatest(MusicManager.shared.$songTitle, MusicManager.shared.$bundleIdentifier)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _, _ in self?.publish() }
            .store(in: &cancellables)
    }

    var listHeight: CGFloat { Self.listHeight(rows: otherSources.count) }

    private var shouldRun: Bool {
        nowPlayingActive && Defaults[.mediaControlEnabled] && Defaults[.showOtherMediaSources]
    }

    /// Called by `MusicManager` when the active music source changes.
    func setNowPlayingActive(_ active: Bool) {
        nowPlayingActive = active
        sync()
    }

    /// Stops the helper for good, waiting briefly for it to exit. For app termination.
    func shutdown() {
        nowPlayingActive = false
        cancellables.removeAll()
        restartTask?.cancel()
        restartTask = nil
        stopProcess(waitForExit: true)
    }

    /// `tell` targets of the apps whose playback can be controlled while another app is Now Playing.
    /// Each must also be listed in the `temporary-exception.apple-events` entitlement.
    private static let scriptTargets: [String: String] = [
        "com.apple.Music": "application \"Music\"",
        "com.spotify.client": "application \"Spotify\"",
        "com.sertacozercan.Kaset": "application id \"com.sertacozercan.Kaset\"",
    ]

    func canControl(_ source: MediaSource) -> Bool {
        Self.scriptTargets[source.appBundleIdentifier] != nil
    }

    /// Sends `action` to the source's app. The stream reports the new state.
    func control(_ source: MediaSource, _ action: MediaSourceAction) {
        guard let target = Self.scriptTargets[source.appBundleIdentifier] else { return }
        let script = "tell \(target) to \(action.rawValue)"
        Task.detached(priority: .userInitiated) {
            do {
                try await AppleScriptHelper.executeVoid(script)
            } catch {
                NSLog("MediaSources: \(script) failed: \(error)")
            }
        }
    }

    func activate(_ source: MediaSource) {
        let app = source.pid.flatMap { NSRunningApplication(processIdentifier: $0) }
            ?? NSRunningApplication.runningApplications(withBundleIdentifier: source.appBundleIdentifier).first
        if let app {
            app.activate()
        } else if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: source.appBundleIdentifier) {
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
        }
    }

    // MARK: - Helper process

    private static func helperPaths() -> (URL, String)? {
        guard
            let scriptURL = Bundle.main.url(forResource: "nubrix-media-sources", withExtension: "pl"),
            let frameworkPath = Bundle.main.privateFrameworksPath?.appending("/MediaRemoteAdapter.framework")
        else {
            NSLog("MediaSources: nubrix-media-sources.pl or MediaRemoteAdapter.framework is missing from the bundle")
            return nil
        }
        return (scriptURL, frameworkPath)
    }

    private func sync() {
        if shouldRun {
            if process == nil, restartTask == nil { launch() }
        } else {
            restartTask?.cancel()
            restartTask = nil
            restartDelay = 1
            stopProcess(waitForExit: false)
        }
    }

    private func launch() {
        guard case let (scriptURL, frameworkPath)? = Self.helperPaths() else { return }
        generation += 1
        let generation = generation
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        process.arguments = [scriptURL.path, frameworkPath, "stream"]
        process.terminationHandler = { [weak self] _ in
            Task { @MainActor in self?.processDidExit(generation: generation) }
        }
        self.process = process
        launchedAt = Date()

        let pipeHandler = JSONLinesPipeHandler()
        Task { [weak self] in
            process.standardOutput = await pipeHandler.getPipe()
            guard let self, self.generation == generation else {
                await pipeHandler.close()
                return
            }
            do {
                try process.run()
            } catch {
                NSLog("MediaSources: could not launch nubrix-media-sources.pl: \(error)")
                await pipeHandler.close()
                self.processDidExit(generation: generation)
                return
            }
            // Ends at end of file, after the helper exits; closing earlier would leave the read waiting forever.
            await pipeHandler.readJSONLines(as: MediaSourcesSnapshot.self) { [weak self] snapshot in
                await self?.apply(snapshot, generation: generation)
            }
            await pipeHandler.close()
        }
    }

    private func apply(_ snapshot: MediaSourcesSnapshot, generation: Int) {
        guard generation == self.generation else { return }
        sources = snapshot.sources
        publish()
    }

    private func processDidExit(generation: Int) {
        guard generation == self.generation, process != nil else { return }
        process = nil
        clearSources()
        guard shouldRun else { return }
        if Date().timeIntervalSince(launchedAt) >= Self.healthyRunTime { restartDelay = 1 }
        let delay = restartDelay
        restartDelay = min(restartDelay * 2, Self.maxRestartDelay)
        restartTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard let self, !Task.isCancelled else { return }
            self.restartTask = nil
            self.sync()
        }
    }

    private func stopProcess(waitForExit: Bool) {
        generation += 1
        clearSources()
        guard let process else { return }
        self.process = nil
        guard process.isRunning else { return }
        let pid = process.processIdentifier
        process.terminate()
        guard waitForExit else { return }
        let deadline = Date().addingTimeInterval(0.5)
        while process.isRunning, Date() < deadline {
            usleep(10_000)
        }
        if process.isRunning {
            kill(pid, SIGKILL)
        }
    }

    private func clearSources() {
        sources = []
        publish()
    }

    private func publish() {
        let music = MusicManager.shared
        let shownTitle = music.songTitle
        let shownApp = music.bundleIdentifier
        let visible = sources.enumerated()
            .filter { _, source in
                !source.isNowPlaying
                    && !(source.title == shownTitle
                        && (source.appBundleIdentifier == shownApp || source.bundleIdentifier == shownApp))
            }
            .sorted { a, b in
                a.element.isPlaying != b.element.isPlaying ? a.element.isPlaying : a.offset < b.offset
            }
            .prefix(Self.maxRows)
            .map(\.element)
        guard visible != otherSources else { return }
        withAnimation(.smooth) { otherSources = visible }
    }
}
