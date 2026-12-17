#!/usr/bin/env python3
"""Add or update keys in an Xcode String Catalog (.xcstrings).

Usage: scripts/xcstrings_set.py <catalog.xcstrings> <strings.json>

strings.json maps each key to its translations:
  {"login.title": {"en": "Sign In", "fr": "Connexion", "de": "...", "it": "...", "es": "..."}}

The catalog keeps Xcode's own formatting (key order, empty entries, no final newline),
so editing it here and saving it in Xcode do not reformat each other.
"""
import json
import re
import sys


def xcode_dumps(catalog):
    text = json.dumps(catalog, indent=2, ensure_ascii=False, separators=(",", " : "))
    # Xcode writes empty objects as "{\n\n<indent>}"
    return re.sub(r'(\n(\s*)"(?:[^"\\]|\\.)*" : )\{\}', lambda m: f"{m.group(1)}{{\n\n{m.group(2)}}}", text)


def main(catalog_path, strings_path):
    with open(catalog_path, encoding="utf-8") as f:
        original = f.read()
    catalog = json.loads(original)
    with open(strings_path, encoding="utf-8") as f:
        updates = json.load(f)
    for key, values in updates.items():
        entry = catalog["strings"].setdefault(key, {})
        localizations = entry.setdefault("localizations", {})
        for lang, value in values.items():
            localizations[lang] = {"stringUnit": {"state": "translated", "value": value}}
    text = xcode_dumps(catalog)
    if original.endswith("\n"):
        text += "\n"
    with open(catalog_path, "w", encoding="utf-8") as f:
        f.write(text)


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
