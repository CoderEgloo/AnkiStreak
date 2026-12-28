#!/usr/bin/env python3
"""Check every bundled theme folder before it ships.

Mirrors the rules ThemeManifest.validate() enforces at runtime, plus a few
packaging rules, so a broken theme fails in CI instead of silently vanishing
from the gallery. Run from the repository root:

    python3 Tools/validate-themes.py
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
THEMES = ROOT / "AnkiStreak/Resources/Themes"
SDK = ROOT / "AnkiStreak/Resources/theme-sdk"

ID_RE = re.compile(r"^[a-z0-9][a-z0-9-]{0,63}$")
KNOB_TYPES = {"color", "number", "text", "multiline", "select", "emojiList", "image", "bool"}
REQUIRED_FILES = ["theme.json", "index.html"]

errors: list[str] = []
checked = 0


def fail(theme: str, msg: str) -> None:
    errors.append(f"{theme}: {msg}")


for folder in sorted(p for p in THEMES.iterdir() if p.is_dir() and not p.name.startswith(".")):
    name = folder.name
    # _starter is the template for "New Theme"; it is validated but not shipped as a theme.
    for required in REQUIRED_FILES:
        if not (folder / required).exists():
            fail(name, f"missing {required}")
    manifest_path = folder / "theme.json"
    if not manifest_path.exists():
        continue
    checked += 1
    try:
        m = json.loads(manifest_path.read_text())
    except json.JSONDecodeError as e:
        fail(name, f"theme.json is not valid JSON ({e})")
        continue

    theme_id = m.get("id")
    if not isinstance(theme_id, str) or not ID_RE.match(theme_id):
        fail(name, f"id {theme_id!r} must be lowercase letters, digits and dashes")
    elif not name.startswith("_") and theme_id != name:
        fail(name, f"id {theme_id!r} does not match the folder name")

    if not m.get("name"):
        fail(name, "missing name")

    size = m.get("size") or {}
    w, h = size.get("width"), size.get("height")
    if not isinstance(w, (int, float)) or not isinstance(h, (int, float)):
        fail(name, "size must have numeric width and height")
    elif not (40 <= w <= 4000 and 20 <= h <= 4000):
        fail(name, f"size {w}x{h} is outside 40x20 - 4000x4000")

    seen = set()
    for knob in m.get("knobs", []):
        key = knob.get("key")
        if not key:
            fail(name, "a knob has no key")
            continue
        if key in seen:
            fail(name, f'knob "{key}" is defined twice')
        seen.add(key)
        ktype = knob.get("type")
        if ktype not in KNOB_TYPES:
            fail(name, f'knob "{key}" has unknown type {ktype!r}')
        if ktype == "select" and not knob.get("options"):
            fail(name, f'select knob "{key}" needs an options list')
        if ktype == "number":
            for bound in ("min", "max", "step"):
                if bound in knob and not isinstance(knob[bound], (int, float)):
                    fail(name, f'knob "{key}" has non-numeric {bound}')

    html = (folder / "index.html").read_text() if (folder / "index.html").exists() else ""
    for ref in re.findall(r'(?:src|href)="([^"]+)"', html):
        if ref.startswith(("http://", "https://", "//")):
            fail(name, f"index.html loads a remote resource ({ref}); themes must work offline")
        elif ref.startswith("../_sdk/"):
            if not (SDK / ref.removeprefix("../_sdk/")).exists():
                fail(name, f"index.html references {ref}, which is not in theme-sdk/")
        elif not ref.startswith(("data:", "#")) and not (folder / ref).exists():
            fail(name, f"index.html references {ref}, which does not exist")

print(f"Validated {checked} theme(s) in {THEMES.relative_to(ROOT)}")
if errors:
    print("\nProblems found:", file=sys.stderr)
    for e in errors:
        print(f"  - {e}", file=sys.stderr)
    sys.exit(1)
print("All themes OK")
