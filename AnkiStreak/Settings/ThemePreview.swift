import SwiftUI
import AnkiStreakCore

/// Live preview of a theme, pixel-identical to the desktop panel (same ThemeWebView + payload).
struct ThemePreview: NSViewRepresentable {
    @EnvironmentObject var state: AppState
    let theme: Theme?
    var interactive = true
    var previewState: PreviewState = .now
    /// Render a still frame, for thumbnails.
    var still = false

    func makeNSView(context: Context) -> ThemeWebView {
        let v = ThemeWebView(interactive: interactive)
        context.coordinator.loadedID = nil
        return v
    }

    func updateNSView(_ view: ThemeWebView, context: Context) {
        let knobs = theme.map { state.knobValues(for: $0) } ?? [:]
        var panel = state.settings.panel
        if still { panel.animations = false }
        let payload = ThemePayload.json(snapshot: state.snapshot.previewing(previewState), theme: theme, knobs: knobs, panel: panel)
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

/// Preview at the size the panel really has, on a checkerboard so transparency is visible.
/// Panels too big for the space are scaled down.
struct FramedThemePreview: View {
    @EnvironmentObject var state: AppState
    let theme: Theme?
    var previewState: PreviewState = .now
    var maxHeight: CGFloat = 240

    var body: some View {
        let size = state.settings.panel.sizeOverride ?? theme?.manifest.size ?? PanelSize(width: 240, height: 120)
        GeometryReader { geo in
            let scale = min(1, (geo.size.width - 32) / size.width, maxHeight / size.height)
            ZStack {
                Checkerboard().opacity(0.35)
                ThemePreview(theme: theme, previewState: previewState)
                    .frame(width: size.width, height: size.height)
                    .shadow(color: .black.opacity((theme?.manifest.shadow ?? true) ? 0.35 : 0), radius: 10, y: 4)
                    .scaleEffect(max(scale, 0.05))
                    .frame(width: size.width * max(scale, 0.05), height: size.height * max(scale, 0.05))
                if scale < 1 {
                    Text("Shown at \(Int(scale * 100))%")
                        .font(.caption).padding(.horizontal, 6).padding(.vertical, 2)
                        .background(.regularMaterial, in: Capsule())
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing).padding(6)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .frame(height: min(size.height, maxHeight) + 40)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(.quaternary))
    }
}

struct PreviewStatePicker: View {
    @Binding var selection: PreviewState
    var body: some View {
        Picker("Preview", selection: $selection) {
            ForEach(PreviewState.allCases, id: \.self) { Text($0.label).tag($0) }
        }
        .pickerStyle(.segmented).labelsHidden()
        .help("See how the theme looks in each state. This doesn't change your panel.")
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
