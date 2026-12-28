import SwiftUI
import AnkiStreakCore

/// Live preview of a theme, pixel-identical to the desktop panel (same ThemeWebView + payload).
struct ThemePreview: NSViewRepresentable {
    @EnvironmentObject var state: AppState
    let theme: Theme?
    var interactive = true

    func makeNSView(context: Context) -> ThemeWebView {
        let v = ThemeWebView(interactive: interactive)
        context.coordinator.loadedID = nil
        return v
    }

    func updateNSView(_ view: ThemeWebView, context: Context) {
        let knobs = theme.map { state.knobValues(for: $0) } ?? [:]
        let payload = ThemePayload.json(snapshot: state.snapshot, theme: theme, knobs: knobs, panel: state.settings.panel)
        let counter = state.themes.changeCounter
        if context.coordinator.loadedID != theme?.id || context.coordinator.counter != counter {
            context.coordinator.loadedID = theme?.id
            context.coordinator.counter = counter
            view.load(theme: theme, payloadJSON: payload)
        } else if context.coordinator.payload != payload {
            view.update(payloadJSON: payload)
        }
        context.coordinator.payload = payload
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator {
        var loadedID: String?
        var counter = -1
        var payload = ""
    }
}

/// Preview framed at the theme's native size on a checkerboard so transparency is visible.
struct FramedThemePreview: View {
    @EnvironmentObject var state: AppState
    let theme: Theme?

    var body: some View {
        let size = theme?.manifest.size ?? PanelSize(width: 240, height: 120)
        ZStack {
            Checkerboard().opacity(0.35)
            ThemePreview(theme: theme)
                .frame(width: size.width, height: size.height)
                .shadow(color: .black.opacity((theme?.manifest.shadow ?? true) ? 0.35 : 0), radius: 10, y: 4)
        }
        .frame(maxWidth: .infinity)
        .frame(height: max(size.height + 48, 160))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(.quaternary))
    }
}

struct Checkerboard: View {
    var body: some View {
        Canvas { ctx, size in
            let s: CGFloat = 10
            var y: CGFloat = 0
            while y < size.height {
                var x: CGFloat = 0
                while x < size.width {
                    let dark = (Int(x / s) + Int(y / s)) % 2 == 0
                    ctx.fill(Path(CGRect(x: x, y: y, width: s, height: s)), with: .color(dark ? .gray.opacity(0.35) : .gray.opacity(0.12)))
                    x += s
                }
                y += s
            }
        }
    }
}
