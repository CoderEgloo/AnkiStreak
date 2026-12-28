# Contributing

Thanks for taking a look. Themes are the easiest and most welcome contribution — the app is
deliberately small, and most of its surface is theme-shaped.

## Getting set up

Requirements: macOS 14+, Xcode 15+, and [XcodeGen](https://github.com/yonaskolb/XcodeGen)
(`brew install xcodegen`).

```bash
git clone https://github.com/CoderEgloo/AnkiStreak.git
cd AnkiStreak
xcodegen generate          # regenerates AnkiStreak.xcodeproj (it is not in git)
open AnkiStreak.xcodeproj  # ⌘R to run
```

`AnkiStreak.xcodeproj` is generated from `project.yml`, so never commit it and never edit it by
hand — change `project.yml` and regenerate.

Before opening a PR:

```bash
cd Packages/AnkiStreakCore && swift test   # 19 tests
python3 Tools/validate-themes.py           # same checks CI runs
```

`RealCollectionTests` reads your own Anki collection as a smoke test and skips itself when there
isn't one, so it is safe on CI and on a fresh machine.

## Layout

| Path | What lives there |
|---|---|
| `Packages/AnkiStreakCore/` | Pure, testable core: streak maths, SQLite reader, models. No AppKit. |
| `AnkiStreak/Agent/` | Watches the collection, decides when to recompute. |
| `AnkiStreak/Panel/` | The desktop `NSPanel` and the `WKWebView` that renders themes. |
| `AnkiStreak/Settings/` | SwiftUI settings window, including the theme gallery and code editor. |
| `AnkiStreak/Themes/` | `ThemeStore`: installing, duplicating and watching theme folders. |
| `AnkiStreak/Resources/Themes/` | The built-in themes themselves. |
| `Tools/` | `theme-shots.swift` (screenshots), `validate-themes.py` (CI checks). |

Anything that can be tested without AppKit belongs in `AnkiStreakCore`. `StreakEngine` in
particular is pure: it takes timestamps, a rollover hour and a `now`, and returns a `Snapshot`.
Add a test there rather than reaching for the UI.

## Contributing a theme

1. Settings → Themes → **New Theme…**, or copy an existing folder in
   `AnkiStreak/Resources/Themes/`. Read [docs/THEMES.md](docs/THEMES.md) first.
2. Make sure it reads well in all three statuses (`safe`, `atRisk`, `broken` — a broken streak is
   `0`), and that it respects Settings → Panel → *Animate themes*.
3. Copy the folder into `AnkiStreak/Resources/Themes/<id>/`, with `id` matching the folder name.
4. Add the id to `ThemeStore.builtInIDs` in `AnkiStreak/Themes/ThemeStore.swift` — themes are
   installed in that order, so append rather than insert.
5. Render a screenshot: `swift Tools/theme-shots.swift docs/images --theme <id>`.
6. Add a row to the gallery table in `README.md`.
7. `python3 Tools/validate-themes.py`, then open the PR.

A theme that doesn't suit the built-in set is still worth sharing — open an issue with the
`theme` label and a screenshot, and it can be linked from the README.

## Code style

Match what's already there: no external dependencies, no formatter config, comments that explain
*why* rather than restating the code. Swift follows the standard API design guidelines; theme JS is
plain ES5-flavoured browser JavaScript so it stays readable to people who aren't web developers.

## Reporting bugs

Open an issue with your macOS version, the theme in use, and anything the log shows:

```bash
log show --last 10m --predicate 'processImagePath CONTAINS "AnkiStreak"' --style compact
```

## Scope

Things that fit: themes, the streak rule, panel behaviour, reliability around Anki's file lock,
accessibility, performance.

Things that probably don't: syncing to AnkiWeb, writing to the collection (the app opens it
read-only and will stay that way), iOS, Windows.
