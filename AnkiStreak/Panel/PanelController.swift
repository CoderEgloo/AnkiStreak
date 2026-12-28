import AppKit
import Combine
import AnkiStreakCore

@MainActor
final class PanelController {
    private let state: AppState
    private let onOpenSettings: () -> Void
    private let onRefresh: () -> Void

    private let panel: StreakPanel
    private let content = PanelContentView()
    private let webView = ThemeWebView(interactive: false)
    private var cancellables = Set<AnyCancellable>()
    private var loadedThemeID: String?
    private var loadedChangeCounter = -1

    init(state: AppState, onOpenSettings: @escaping () -> Void, onRefresh: @escaping () -> Void) {
        self.state = state
        self.onOpenSettings = onOpenSettings
        self.onRefresh = onRefresh
        panel = StreakPanel(contentRect: NSRect(x: 0, y: 0, width: 240, height: 120))

        panel.contentView = content
        webView.frame = content.bounds
        webView.autoresizingMask = [.width, .height]
        content.addSubview(webView)

        content.onClick = { [weak self] in self?.onOpenSettings() }
        content.onDragEnded = { [weak self] origin in self?.storeOffsets(forOrigin: origin) }
        content.contextMenuProvider = { [weak self] in self?.buildMenu() ?? NSMenu() }

        // @Published emits *before* the property is assigned, so hop to the next runloop turn
        // (receive(on:)) before reading state.* — otherwise we'd render the previous values.
        state.$settings.map(\.panel).removeDuplicates().receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.applyLayout(); self?.pushPayload() }
            .store(in: &cancellables)
        state.$settings.map { ($0.themeID, $0.knobs) }
            .removeDuplicates(by: { $0.0 == $1.0 && $0.1 == $1.1 }).receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.reloadThemeIfNeeded(); self?.pushPayload() }
            .store(in: &cancellables)
        state.$snapshot.removeDuplicates().receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.pushPayload() }
            .store(in: &cancellables)
        state.themes.$changeCounter.dropFirst().receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.reloadThemeIfNeeded(force: true) }
            .store(in: &cancellables)
        state.themes.$themes.dropFirst().receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.reloadThemeIfNeeded(); self?.applyLayout() }
            .store(in: &cancellables)

        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.applyLayout() }
        }
    }

    func show() {
        reloadThemeIfNeeded(force: true)
        applyLayout()
        panel.orderFrontRegardless()
    }

    // MARK: Layout

    private var themeSize: NSSize {
        if let o = state.settings.panel.sizeOverride { return NSSize(width: o.width, height: o.height) }
        let s = state.activeTheme?.manifest.size ?? PanelSize(width: 240, height: 120)
        return NSSize(width: s.width, height: s.height)
    }

    private func targetScreen() -> NSScreen? {
        let ps = state.settings.panel
        if let id = ps.displayID,
           let s = NSScreen.screens.first(where: { $0.displayID == id }) { return s }
        return NSScreen.main ?? NSScreen.screens.first
    }

    func applyLayout() {
        let ps = state.settings.panel
        guard let screen = targetScreen() else { return }
        let size = themeSize
        let vf = screen.visibleFrame
        var origin = NSPoint.zero
        switch ps.anchor {
        case .topLeft:     origin = NSPoint(x: vf.minX + ps.offsetX, y: vf.maxY - ps.offsetY - size.height)
        case .topRight:    origin = NSPoint(x: vf.maxX - ps.offsetX - size.width, y: vf.maxY - ps.offsetY - size.height)
        case .bottomLeft:  origin = NSPoint(x: vf.minX + ps.offsetX, y: vf.minY + ps.offsetY)
        case .bottomRight: origin = NSPoint(x: vf.maxX - ps.offsetX - size.width, y: vf.minY + ps.offsetY)
        }
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
        webView.frame = content.bounds
        panel.apply(layer: ps.layer)
        panel.alphaValue = ps.opacity
        panel.hasShadow = state.activeTheme?.manifest.shadow ?? true
        content.isLocked = ps.locked
        panel.invalidateCursorRects(for: content)
    }

    /// Convert a dragged window origin back into anchor-relative offsets and persist them.
    private func storeOffsets(forOrigin origin: NSPoint) {
        guard let screen = targetScreen() else { return }
        let vf = screen.visibleFrame
        let size = panel.frame.size
        var ps = state.settings.panel
        switch ps.anchor {
        case .topLeft:     ps.offsetX = origin.x - vf.minX;                ps.offsetY = vf.maxY - origin.y - size.height
        case .topRight:    ps.offsetX = vf.maxX - origin.x - size.width;   ps.offsetY = vf.maxY - origin.y - size.height
        case .bottomLeft:  ps.offsetX = origin.x - vf.minX;                ps.offsetY = origin.y - vf.minY
        case .bottomRight: ps.offsetX = vf.maxX - origin.x - size.width;   ps.offsetY = origin.y - vf.minY
        }
        ps.offsetX = (ps.offsetX).rounded(); ps.offsetY = (ps.offsetY).rounded()
        state.settings.panel = ps
    }

    // MARK: Theme + data

    private func currentPayload() -> String {
        let theme = state.activeTheme
        let knobs = theme.map { state.knobValues(for: $0) } ?? [:]
        return ThemePayload.json(snapshot: state.snapshot, theme: theme, knobs: knobs, panel: state.settings.panel)
    }

    private func reloadThemeIfNeeded(force: Bool = false) {
        let theme = state.activeTheme
        let counter = state.themes.changeCounter
        guard force || theme?.id != loadedThemeID || counter != loadedChangeCounter else { return }
        loadedThemeID = theme?.id
        loadedChangeCounter = counter
        webView.load(theme: theme, payloadJSON: currentPayload())
        applyLayout()
    }

    private func pushPayload() {
        webView.update(payloadJSON: currentPayload())
    }

    // MARK: Menu

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(withTitle: "Open Settings…", action: #selector(menuSettings), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Refresh Now", action: #selector(menuRefresh), keyEquivalent: "").target = self
        menu.addItem(.separator())
        let lock = menu.addItem(withTitle: state.settings.panel.locked ? "Unlock Position" : "Lock Position",
                                action: #selector(menuToggleLock), keyEquivalent: "")
        lock.target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit AnkiStreak", action: #selector(menuQuit), keyEquivalent: "").target = self
        return menu
    }

    @objc private func menuSettings() { onOpenSettings() }
    @objc private func menuRefresh() { onRefresh() }
    @objc private func menuToggleLock() { state.settings.panel.locked.toggle() }
    @objc private func menuQuit() { state.saveNow(); NSApp.terminate(nil) }
}

extension NSScreen {
    var displayID: UInt32? {
        deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? UInt32
    }
    var displayName: String { localizedName }
}
