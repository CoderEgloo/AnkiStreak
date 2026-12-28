# AnkiStreak

A small desktop panel for macOS that shows your [Anki](https://apps.ankiweb.net) study streak,
read straight from `collection.anki2`. Themes are plain HTML/CSS/JS, so the panel can be anything
from a minimal number to animated Matrix rain — and you can write your own.

<p align="center">
  <img src="docs/images/synthwave.png" width="300" alt="Synthwave theme">
  <img src="docs/images/ascii-art.png" width="340" alt="ASCII Art theme">
</p>

- No Dock icon, no menu bar item. The panel sits on the desktop — above the wallpaper, below your
  windows — on every Space, and stays put through Mission Control and Show Desktop.
- **Click the panel** to open Settings. **Right-click** to switch themes, open Anki,
  refresh, unlock its position or quit.
- Nothing is ever written to your Anki collection; it is opened read-only.
- No network access, no telemetry, no account.

## Install

No notarized release yet — build it yourself. Requirements:

- macOS 14+ and Xcode 15+
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)
- [Anki](https://apps.ankiweb.net) with the
  [Review Heatmap](https://ankiweb.net/shared/info/1771074083) add-on installed (code `1771074083`)

```bash
git clone https://github.com/CoderEgloo/AnkiStreak.git
cd AnkiStreak
xcodegen generate
xcodebuild -project AnkiStreak.xcodeproj -scheme AnkiStreak -configuration Release -derivedDataPath build build
cp -R build/Build/Products/Release/AnkiStreak.app /Applications/
open /Applications/AnkiStreak.app
```

The app is ad-hoc signed, so no Apple ID or developer account is needed. On first launch it opens
Settings and finds your collection automatically; turn on *Launch at login* in Settings → Panel to
keep it around.

## Themes

Twelve ship with the app. Every one of them is a folder you can open and edit.

| | | |
|---|---|---|
| <img src="docs/images/ascii-art.png" width="240" alt="ASCII Art"><br>**ASCII Art** — paste in any art | <img src="docs/images/heatmap.png" width="240" alt="Heatmap"><br>**Heatmap** — 13 weeks of activity | <img src="docs/images/calendar.png" width="180" alt="Calendar"><br>**Calendar** — this month, marked |
| <img src="docs/images/chain.png" width="240" alt="Chain"><br>**Chain** — don't break it | <img src="docs/images/synthwave.png" width="240" alt="Synthwave"><br>**Synthwave** — neon horizon | <img src="docs/images/matrix.png" width="240" alt="Matrix"><br>**Matrix** — canvas code rain |
| <img src="docs/images/nixie.png" width="240" alt="Nixie Tubes"><br>**Nixie Tubes** — glowing glass | <img src="docs/images/e-ink.png" width="240" alt="E-Ink"><br>**E-Ink** — grayscale and still | <img src="docs/images/editorial.png" width="240" alt="Editorial"><br>**Editorial** — front page |
| <img src="docs/images/ocean.png" width="240" alt="Ocean"><br>**Ocean** — animated waves | <img src="docs/images/emoji-diagonal.png" width="240" alt="Emoji Diagonal"><br>**Emoji Diagonal** — your emoji | <img src="docs/images/minimal.png" width="200" alt="Minimal"><br>**Minimal** — just the number |

Each theme exposes its own options in Settings — colors, captions, emoji, animation speed, and a
background image you can upload. Settings → Panel → *Animate themes* renders every theme as a
still, for a quiet desktop.

**Writing your own:** Settings → Themes → **New Theme…** gives you a commented starter and opens it
in the built-in code editor (**Edit Code** gets you back there). See **[docs/THEMES.md](docs/THEMES.md)** for the data your
page receives and the rules of the panel.

## How the streak is computed

- Every row in Anki's `revlog` is a review, except manual reschedules and resets (`type` 4 and 5).
- Reviews are bucketed into **Anki days** using the rollover hour read from your collection
  (default 4 AM), so a 2 AM session counts toward the previous day, just like Anki's own stats.
- A day *qualifies* when it has at least *N* reviews (Settings → Streak, default 1).
- The streak is the run of consecutive qualifying days ending today. If you haven't studied yet
  today, yesterday keeps it alive (status **at risk**) until the next rollover.

**Anki locks its collection while it is open**, so the panel refreshes when you quit Anki. It also
re-checks every 30 minutes, at rollover, on wake, and when the file changes. While Anki is open the
panel shows the last known numbers, and themes can show an "Anki open" hint.

## Files

```
~/Library/Application Support/AnkiStreak/
  settings.json     everything you set in Settings
  snapshot.json     last computed numbers
  Themes/
    <theme>/        built-in themes (copied here; editable, and updated with the app until you edit them)
    _uploads/       background images you've chosen
    _sdk/           streak-mock.js + common.js for theme development
    _starter/       the template behind "New Theme…"
```

Uninstalling is `rm -rf` on that folder plus the app.

## Development

```bash
cd Packages/AnkiStreakCore && swift test   # streak engine + manifest tests
python3 Tools/validate-themes.py           # the checks CI runs on themes
swift Tools/theme-shots.swift docs/images  # re-render every theme screenshot
```

`AnkiStreak.xcodeproj` is generated from `project.yml` and is not in git. See
[CONTRIBUTING.md](CONTRIBUTING.md) for the layout and how to submit a theme.

## License

MIT — see [LICENSE](LICENSE).

Not affiliated with Anki or AnkiWeb. The default ASCII artwork is by Cheryl Patrick.
