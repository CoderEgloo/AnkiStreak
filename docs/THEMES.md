# Writing a theme

A theme is a folder of plain HTML/CSS/JS rendered in the panel's `WKWebView`. No build step, no
framework, no network access.

```
my-theme/
  theme.json      manifest: name, size, knobs (the options shown in Settings)
  index.html      the page rendered in the panel (transparent background)
  style.css
  script.js
```

Themes live in `~/Library/Application Support/AnkiStreak/Themes/`. The built-in ones are copied
there and are yours to edit. App updates replace a built-in theme only if you haven't changed it;
*Restore Original…* in Settings brings an edited one back and puts your version in the Trash.

**Quickest start:** Settings → Themes → **New Theme…** creates a commented starter you can edit in
the **Theme Code** window or in your own editor — the panel reloads automatically when a file changes.
Right-click the preview in that window → *Inspect Element* opens Web Inspector.

To iterate in a browser instead, open `index.html` directly: `streak-mock.js` fills in sample data
and cycles through the three statuses.

## theme.json

```json
{
  "id": "my-theme",                 // lowercase letters, digits, dashes; must match the folder name
  "name": "My Theme",
  "author": "you",
  "version": 1,
  "size": { "width": 260, "height": 130 },
  "shadow": true,                   // window shadow (turn off for transparent themes)
  "knobs": [
    { "key": "accent",    "type": "color",     "label": "Accent",   "default": "#ff9f0a" },
    { "key": "caption",   "type": "text",      "label": "Caption",  "default": "day streak" },
    { "key": "art",       "type": "multiline", "label": "ASCII art", "default": "…" },
    { "key": "speed",     "type": "number",    "label": "Speed",    "default": 1, "min": 0, "max": 3, "step": 0.1 },
    { "key": "glow",      "type": "bool",      "label": "Glow",     "default": true },
    { "key": "style",     "type": "select",    "label": "Style",    "default": "a", "options": ["a", "b"] },
    { "key": "emojis",    "type": "emojiList", "label": "Emojis",   "default": ["🔥", "📚"] },
    { "key": "bgImage",   "type": "image",     "label": "Background image" },
    { "key": "bgOverlay", "type": "number",    "label": "Image darken", "default": 0.4, "min": 0, "max": 1 }
  ]
}
```

Knob types: `color`, `number` (min/max/step), `text`, `multiline`, `select` (options), `bool`,
`emojiList`, `image`.

Knobs render automatically in Settings → Themes, grouped into text, colors, layout and background,
and arrive in your page as `window.streak.config`.
An `image` knob arrives as a `file://` URL — the app copies the picture the user chooses into
`Themes/_uploads/` and downsizes it.

## Data available to the page

```js
window.streak = {
  streak: 12,             // current streak in days
  longestStreak: 31,
  todayReviews: 42,
  totalReviews: 4821,
  lastStudied: "2026-12-27",
  status: "safe",         // "safe" | "atRisk" | "broken"
  dbReadable: true,       // false until a collection has been read, or when the last read failed
  error: "…",             // only present when the last read failed; the numbers are then the last good ones
  ankiRunning: false,     // true while Anki has the collection locked
  computedAt: "2026-12-27T01:41:08Z",
  rollover: 4,            // Anki day starts at this hour
  minReviews: 1,
  history: [{ date: "2026-09-27", count: 0 }, …],   // last 91 Anki days, oldest first
  todayDate: "2026-12-27",
  config: { accent: "#ff9f0a", … },                  // your knobs
  theme: { id, name },
  panel: { width, height, locked, layer, animated }
}
```

`window.streak` is set before your scripts run, and a `streak:update` event fires on `window`
whenever anything changes (new data, a knob edited, the panel locked):

```js
function render(s) { document.getElementById('num').textContent = s.streak; /* … */ }
render(window.streak);
window.addEventListener('streak:update', e => render(e.detail));
```

## The SDK

`../_sdk/common.js` provides:

| Function | Does |
|---|---|
| `StreakUtil.on(render)` | Calls `render(window.streak)` now and on every `streak:update`. |
| `StreakUtil.applyBackground(el, config)` | Sets `--bg-image` / `--bg-overlay` and a `has-bg-image` class from the standard `bgImage` / `bgOverlay` knobs. |
| `StreakUtil.statusLine(s)` | A short human sentence for the current status, including the time left when at risk. |
| `StreakUtil.statusClass(s)` | `safe`, `atRisk`, `broken`, or `unavailable` when the collection can't be read. Use it as a class. |
| `StreakUtil.number(s)` | The streak as text, or `–` if nothing has ever been read. |
| `StreakUtil.timeLeft(s)` | Time until the Anki day ends (`4h`, `25 min`), or `null`. |
| `StreakUtil.fit(el, boxes)` | Shrinks the text of `el`, down to half size, until nothing overflows the given boxes. |

`../_sdk/streak-mock.js` defines sample data **only** when `window.streak` is missing, so including
it lets you open `index.html` in any browser. It reads your `theme.json` defaults so the mock looks
like the real thing.

## Rules of the panel

- The page background must be transparent (`html, body { background: transparent }`) — draw your
  own rounded rectangle, so the panel has a shape.
- The panel is **not interactive**: clicks go to the app (open Settings, drag the panel), not to
  your page. Don't build buttons.
- **Respect the static toggle.** Settings → Panel → *Animate themes* off adds a `streak-static`
  class to `<html>` that pauses all CSS animations and sets `window.streak.panel.animated = false`.
  If you run a `requestAnimationFrame` loop, stop it and draw one still frame — see `matrix/script.js`.
- Pause animation when `document.hidden` is true, to be kind to the battery.
- No network requests and no bundled dependencies beyond `../_sdk/` — themes must work offline.
- Fonts: system fonts only, unless you ship a font file in your theme folder and `@font-face` it.
- Handle every state: `safe`, `atRisk`, `broken` (`streak === 0`), Anki open, and `unavailable`. The
  buttons under the preview in Settings show each one. `atRisk` should be obvious at a glance.
- Leave room for long streaks. Try 4 digits, and use `StreakUtil.fit` if the number can overflow.
- Keep text at 11px or larger, with at least 4.5:1 contrast.

## Screenshots

```bash
swift Tools/theme-shots.swift docs/images --theme my-theme
```

Renders the theme at its manifest size against a fixed sample snapshot (12-day streak, 42 reviews
today) and writes `docs/images/my-theme.png`. Drop `--theme` to re-render every theme.
Add `--state atRisk|broken|open|error` or `--streak 1284` to check the other states (write those to
another folder).
