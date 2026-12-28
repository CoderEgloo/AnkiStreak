import AppKit
import Combine
import AnkiStreakCore

/// Keeps `state.snapshot` fresh. Reads the collection only when Anki is not running.
@MainActor
final class StreakAgent {
    private let state: AppState
    private var cancellables = Set<AnyCancellable>()
    private var dirWatcher: DirectoryWatcher?
    private var periodicTimer: Timer?
    private var rolloverTimer: Timer?
    private var debounce: DispatchWorkItem?
    private let readQueue = DispatchQueue(label: "com.egloo.ankistreak.reader", qos: .utility)
    private var reading = false
    private var pending = false

    init(state: AppState) { self.state = state }

    func start() {
        let nc = NSWorkspace.shared.notificationCenter
        nc.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) { [weak self] n in
            guard let app = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  AnkiReader.ankiBundleIDs.contains(app.bundleIdentifier ?? "") else { return }
            // Anki checkpoints and releases its lock on quit; give it a moment.
            Task { @MainActor in self?.refresh(reason: "anki quit", delay: 1.5) }
        }
        nc.addObserver(forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main) { [weak self] n in
            guard let app = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  AnkiReader.ankiBundleIDs.contains(app.bundleIdentifier ?? "") else { return }
            Task { @MainActor in self?.markAnkiRunning(true) }
        }
        nc.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refresh(reason: "wake", delay: 2) }
        }

        state.$settings
            .map(\.streak)
            .removeDuplicates()
            .dropFirst()
            .receive(on: DispatchQueue.main) // @Published emits before assignment; read state after it lands
            .sink { [weak self] _ in
                self?.installWatcher()
                self?.refresh(reason: "settings", delay: 0.2)
            }
            .store(in: &cancellables)

        periodicTimer = Timer.scheduledTimer(withTimeInterval: 30 * 60, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh(reason: "periodic") }
        }

        installWatcher()
        scheduleRolloverTick()
        refresh(reason: "launch")
    }

    var isAnkiRunning: Bool {
        AnkiReader.ankiBundleIDs.contains { !NSRunningApplication.runningApplications(withBundleIdentifier: $0).isEmpty }
    }

    private func markAnkiRunning(_ running: Bool) {
        if state.snapshot.ankiRunning != running {
            state.snapshot.ankiRunning = running
            try? SettingsStore.saveSnapshot(state.snapshot)
        }
    }

    func refresh(reason: String, delay: TimeInterval = 0) {
        debounce?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.performRefresh(reason: reason) }
        debounce = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func performRefresh(reason: String) {
        if isAnkiRunning {
            NSLog("AnkiStreak: skip read (%@) — Anki is running", reason)
            markAnkiRunning(true)
            // Can't read now, but don't keep reporting a missing file once the path has been fixed.
            if state.lastReadError != nil, FileManager.default.fileExists(atPath: state.settings.streak.collectionPath) {
                state.lastReadError = nil
                state.snapshot.error = nil
            }
            return
        }
        if reading { pending = true; return }
        reading = true

        let path = state.settings.streak.collectionPath
        let minReviews = state.settings.streak.minReviews
        readQueue.async { [weak self] in
            let result: Swift.Result<Snapshot, Error> = Swift.Result {
                let r = try AnkiReader.read(collectionPath: path)
                return StreakEngine.compute(.init(reviewTimestampsMs: r.reviewTimestampsMs,
                                                  rollover: r.rollover, minReviews: minReviews))
            }
            Task { @MainActor in
                guard let self else { return }
                self.reading = false
                switch result {
                case .success(var snap):
                    snap.ankiRunning = false
                    self.state.snapshot = snap
                    self.state.lastReadError = nil
                    try? SettingsStore.saveSnapshot(snap)
                    NSLog("AnkiStreak: refreshed (%@) streak=%d today=%d", reason, snap.streak, snap.todayReviews)
                case .failure(let error):
                    self.state.lastReadError = error.localizedDescription
                    self.state.snapshot.ankiRunning = false
                    self.state.snapshot.dbReadable = false
                    self.state.snapshot.error = error.localizedDescription
                    NSLog("AnkiStreak: read failed (%@): %@", reason, error.localizedDescription)
                }
                self.scheduleRolloverTick()
                if self.pending { self.pending = false; self.refresh(reason: "pending") }
            }
        }
    }

    private func installWatcher() {
        dirWatcher = nil
        let dir = URL(fileURLWithPath: state.settings.streak.collectionPath).deletingLastPathComponent()
        dirWatcher = DirectoryWatcher(url: dir) { [weak self] in
            Task { @MainActor in self?.refresh(reason: "file change", delay: 2) }
        }
    }

    /// At the next Anki-day rollover the status can flip (safe → atRisk → broken) with no file
    /// change, so recompute then.
    private func scheduleRolloverTick() {
        rolloverTimer?.invalidate()
        let rollover = state.snapshot.rollover
        let cal = Calendar.current
        let now = Date()
        var comps = cal.dateComponents([.year, .month, .day], from: now)
        comps.hour = rollover; comps.minute = 0; comps.second = 5
        guard var next = cal.date(from: comps) else { return }
        if next <= now { next = cal.date(byAdding: .day, value: 1, to: next) ?? next }
        rolloverTimer = Timer(fire: next, interval: 0, repeats: false) { [weak self] _ in
            Task { @MainActor in self?.refresh(reason: "rollover") }
        }
        RunLoop.main.add(rolloverTimer!, forMode: .common)
    }
}

/// Fires when a directory's contents change (file create/rename/write of children).
final class DirectoryWatcher {
    private let source: DispatchSourceFileSystemObject?
    private let fd: Int32

    init?(url: URL, handler: @escaping () -> Void) {
        fd = open(url.path, O_EVTONLY)
        guard fd >= 0 else { return nil }
        let src = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: [.write, .rename, .attrib],
                                                            queue: DispatchQueue.global(qos: .utility))
        src.setEventHandler(handler: handler)
        let fd = self.fd
        src.setCancelHandler { close(fd) }
        src.resume()
        source = src
    }

    deinit { source?.cancel() }
}
