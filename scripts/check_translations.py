#!/usr/bin/env python3
"""Checks the Indonesian translation (godot/locale/id.po) against the game's text.

English source strings are the keys. The check fails when
  1. a player-facing string in the code, scenes or data has no translation,
  2. a translation has other % placeholders than its source,
  3. a composed string (with a % placeholder) is not wrapped in Loc.t(),
  4. id.po has an entry that nothing uses.

Usage: python scripts/check_translations.py [--list]
"""
from __future__ import annotations

import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
GODOT = ROOT / "godot"
PO = GODOT / "locale" / "id.po"

# Scripts that show text to the player. The rest only holds rules and ids.
CODE = [
    *sorted((GODOT / "src/ui").rglob("*.gd")),
    GODOT / "src/combat/CombatLoop.gd",
    GODOT / "src/systems/HintSystem.gd",
    GODOT / "src/systems/OfflineProgress.gd",
    GODOT / "src/core/SaveManager.gd",
    GODOT / "src/net/SupabaseClient.gd",
]
SCENES = sorted((GODOT / "src/ui").glob("*.tscn"))
# Titles and descriptions. "name" fields are proper names (zones, monsters,
# weapons, skills, ranks, Rift rules, Ember nodes): the same in every language.
DATA_KEYS = {"title", "desc"}

# Literals that look like text but are not translated.
IGNORE = {
    "IDLE SLAYER", "WARRIOR", "Email",
    # Each language is named in its own language
    "BAHASA: INDONESIA", "LANGUAGE: ENGLISH",
    # Proper names used as fallbacks
    "Wood", "Slayer", "Monster", "Stone Warden", "SUNLIT MEADOW",
    "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic",
    # Server error codes and internal ids that are compared, not shown as prose
    "ERR", "INSUFFICIENT_DIAMONDS", "ALREADY_CLAIMED", "WEEK_CHANGED", "STAGE_TOO_LOW",
    "TOO_SOON", "STALE_RUN", "LEVEL_CHANGED", "INSUFFICIENT_EMBERS", "BAD_JSON",
}
# Scripts that mix rules and text: only the lines that show something count.
OUTPUT_ONLY = {"CombatLoop.gd", "SaveManager.gd", "SupabaseClient.gd"}
OUTPUT_LINE = re.compile(r"toast_message|spawn_text|enemy_name =|prefix =|_set_status|mode_label")
# Placeholder text in scenes that code replaces before the first frame.
SCENE_IGNORE = re.compile(r"^(SUNLIT MEADOW \| |WAVE 0|HP 250|MP 100|Lv\.1 |LOCAL_ONLY \||IDLE ACTION RPG|[\d./]+s?$|$)")

LITERAL = re.compile(r'(?<![&^\w$])"((?:[^"\\]|\\.)*)"')
PLACEHOLDER = re.compile(r"%(?:\+?[\d.]*[sdf]|%)")
# Units and game terms that Indonesian players read as they are.
TERMS = set("Lv HP MP EXP ATK DPS DMG CD STG ASC ID MAX MIN AUTO MAN BOSS HERO SKILL RANK SFX BGM RIFT OFFLINE "
            "Stage STAGE Tier Gold Dia Shd SHD Ember Embers TIP X OK G S P C U R E L M x m s e K B LV".split())


def strip_comment(line: str) -> str:
    out, quoted, i = [], False, 0
    while i < len(line):
        c = line[i]
        if c == "\\" and quoted:
            out.append(line[i:i + 2])
            i += 2
            continue
        if c == '"':
            quoted = not quoted
        if c == "#" and not quoted:
            break
        out.append(c)
        i += 1
    return "".join(out)


def is_text(s: str) -> bool:
    """Prose, a label or a button: not a path, id, key or bare unit."""
    if s in IGNORE or s.startswith(("res://", "user://", "/root", "/rest", "/auth", "http", "Body/", "TopHUD/")):
        return False
    words = [w for w in re.split(r"[\s|:()+\-/,!*#>.]+", PLACEHOLDER.sub(" ", s)) if re.search(r"[A-Za-z]", w)]
    if not words or all(w in TERMS or re.fullmatch(r"\d+(\.\d+)?[xKe]?\d*", w) for w in words):
        return False
    return " " in s or bool(re.match(r"^[^a-z]*$", s)) or "%" in s or bool(re.match(r"^[A-Z][a-z]+$", s)) or "\\n" in s


def code_strings():
    """Yields (file, line number, literal, is it a direct argument of Loc.t)."""
    for path in CODE:
        for n, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            line = strip_comment(raw)
            if re.search(r"\b(push_warning|push_error|print|printerr|assert|get_node\w*|has_node|has_method|has_signal)\(", line) or "NOTRANSLATE" in raw:
                continue
            if path.name in OUTPUT_ONLY and not OUTPUT_LINE.search(line):
                continue
            for m in LITERAL.finditer(line):
                yield path, n, m.group(1), line[:m.start()].endswith("Loc.t(")


def scene_strings():
    for path in SCENES:
        for n, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            m = re.match(r'^text = "(.*)"$', line)
            if m and not SCENE_IGNORE.match(m.group(1)):
                yield path, n, m.group(1)


def data_strings():
    def walk(o):
        if isinstance(o, dict):
            for k, v in o.items():
                if k in DATA_KEYS and isinstance(v, str):
                    yield v
                yield from walk(v)
        elif isinstance(o, list):
            for v in o:
                yield from walk(v)
    for path in sorted((GODOT / "data").glob("*.json")):
        for s in walk(json.loads(path.read_text(encoding="utf-8"))):
            yield path, 0, s


def read_po(path: pathlib.Path) -> dict[str, str]:
    entries: dict[str, str] = {}
    for m in re.finditer(r'^msgid "(.*)"\nmsgstr "(.*)"$', path.read_text(encoding="utf-8"), re.M):
        if m.group(1):
            assert m.group(1) not in entries, f"duplicate msgid: {m.group(1)}"
            entries[m.group(1)] = m.group(2)
    return entries


def main() -> int:
    needed: dict[str, str] = {}
    errors: list[str] = []
    for path, n, s, wrapped in code_strings():
        if not is_text(s):
            continue
        where = f"{path.relative_to(ROOT).as_posix()}:{n}"
        needed.setdefault(s, where)
        if PLACEHOLDER.search(s) and not wrapped and not s.startswith("- "):
            errors.append(f"{where}: composed text is not in Loc.t(): {s}")
    for path, n, s in [*scene_strings(), *data_strings()]:
        if is_text(s):
            needed.setdefault(s, f"{path.relative_to(ROOT).as_posix()}:{n}")
    if "--list" in sys.argv:
        for s, where in needed.items():
            print(f"{where.split('/')[-1]}\t{s}")
        return 0
    po = read_po(PO)
    for s, where in needed.items():
        if not po.get(s):
            errors.append(f"{where}: no translation for: {s}")
        elif PLACEHOLDER.findall(s) != PLACEHOLDER.findall(po[s]):
            errors.append(f"id.po: placeholders differ: {s} -> {po[s]}")
    errors += [f"id.po: unused entry: {s}" for s in po if s not in needed]
    for e in errors:
        print("ERROR " + e)
    print(f"TRANSLATIONS {'FAILED' if errors else 'OK'}: {len(needed)} strings, {len(errors)} errors")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    sys.exit(main())
