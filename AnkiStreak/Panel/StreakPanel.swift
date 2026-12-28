import AppKit
import AnkiStreakCore

/// Borderless, non-activating panel pinned to the desktop.
final class StreakPanel: NSPanel {
    init(contentRect: NSRect) {
        super.init(contentRect: contentRect, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isMovable = false
        isMovableByWindowBackground = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        titleVisibility = .hidden
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        isExcludedFromWindowsMenu = true
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func apply(layer: PanelLayer) {
        switch layer {
        case .desktop:
            // Just above desktop icons, below every ordinary window. Survives Show Desktop / Mission Control.
            // Not shown on full-screen Spaces, same as system widgets.
            level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
            collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        case .alwaysOnTop:
            // Floats over everything, including full-screen apps.
            level = .floating
            collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        }
    }
}

/// Content view that owns mouse handling: click → settings, drag → move (or offer to unlock), right-click → menu.
final class PanelContentView: NSView {
    var isLocked = true
    var onClick: () -> Void = {}
    var onDragEnded: (NSPoint) -> Void = { _ in }
    var onLockedDrag: (NSEvent) -> Void = { _ in }
    var contextMenuProvider: () -> NSMenu = { NSMenu() }

    private var dragStartMouse: NSPoint = .zero
    private var dragStartOrigin: NSPoint = .zero
    private var dragged = false

    override var acceptsFirstResponder: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        dragStartMouse = NSEvent.mouseLocation
        dragStartOrigin = window?.frame.origin ?? .zero
        dragged = false
    }

    override func mouseDragged(with event: NSEvent) {
        let now = NSEvent.mouseLocation
        let dx = now.x - dragStartMouse.x, dy = now.y - dragStartMouse.y
        if !dragged, abs(dx) < 3, abs(dy) < 3 { return }
        dragged = true
        guard !isLocked, let window else { return }
        window.setFrameOrigin(NSPoint(x: dragStartOrigin.x + dx, y: dragStartOrigin.y + dy))
    }

    override func mouseUp(with event: NSEvent) {
        if dragged, isLocked { onLockedDrag(event) }
        else if dragged, let window { onDragEnded(window.frame.origin) }
        else if event.clickCount >= 1 { onClick() }
        dragged = false
    }

    override func rightMouseDown(with event: NSEvent) {
        let menu = contextMenuProvider()
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    override func resetCursorRects() {
        if !isLocked { addCursorRect(bounds, cursor: .openHand) }
    }
}
