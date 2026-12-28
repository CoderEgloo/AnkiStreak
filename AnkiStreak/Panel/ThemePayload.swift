import Foundation
import AnkiStreakCore

/// Builds the JSON object exposed to themes as `window.streak`.
enum ThemePayload {
    static func json(snapshot: Snapshot, theme: Theme?, knobs: [String: KnobValue], panel: PanelSettings) -> String {
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        var obj: [String: Any] = [:]
        if let data = try? enc.encode(snapshot),
           let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            obj = dict
        }
        // Image knobs are stored as upload file names; hand the theme a usable file URL.
        var config: [String: Any] = [:]
        for (k, v) in knobs {
            switch v {
            case .string(let s):
                if let knob = theme?.manifest.knobs.first(where: { $0.key == k }), knob.type == .image, !s.isEmpty {
                    config[k] = ThemeStore.uploadURL(s).absoluteString
                } else { config[k] = s }
            case .number(let n): config[k] = n
            case .bool(let b): config[k] = b
            case .stringList(let l): config[k] = l
            case .null: config[k] = NSNull()
            }
        }
        obj["config"] = config
        obj["theme"] = ["id": theme?.manifest.id ?? "", "name": theme?.manifest.name ?? ""]
        obj["panel"] = ["width": theme?.manifest.size.width ?? 0, "height": theme?.manifest.size.height ?? 0,
                        "locked": panel.locked, "layer": panel.layer.rawValue, "animated": panel.animations]
        obj["todayDate"] = snapshot.history.last?.date ?? ""
        let data = (try? JSONSerialization.data(withJSONObject: obj)) ?? Data("{}".utf8)
        return String(decoding: data, as: UTF8.self)
    }

    /// Sets `window.streak`, toggles the `streak-static` class (which pauses every CSS animation via an
    /// injected stylesheet) and notifies the theme.
    static func script(payloadJSON: String) -> String {
        """
        window.streak = \(payloadJSON);
        (function () {
          var root = document.documentElement;
          if (!document.getElementById('streak-static-style')) {
            var st = document.createElement('style');
            st.id = 'streak-static-style';
            st.textContent = 'html.streak-static *, html.streak-static *::before, html.streak-static *::after { animation-play-state: paused !important; transition: none !important; }';
            root.appendChild(st);
          }
          var animated = !(window.streak && window.streak.panel && window.streak.panel.animated === false);
          root.classList.toggle('streak-static', !animated);
        })();
        try { window.dispatchEvent(new CustomEvent('streak:update', { detail: window.streak })); } catch (e) {}
        """
    }
}
