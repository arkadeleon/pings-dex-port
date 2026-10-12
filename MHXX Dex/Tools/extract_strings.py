#!/usr/bin/env python3
"""Convert the exe's `Language/Language.*.resources` files into the `Dex` String Catalog.

The catalog is generated, so it is kept separate from `Localizable.xcstrings`, where Xcode collects
strings the app itself introduces. Look strings up with `tableName: "Dex"`.

Keys are the original resource names without the `Lang_` prefix (e.g. `Lang_AddTalisman` ->
`AddTalisman`). A trailing `%` becomes `Percent` so keys never look like format specifiers, and
keys whose generated Swift symbols would clash with reserved names are renamed (`RENAMED_KEYS`).
No-break spaces become normal spaces. Every entry carries the original key as its comment, and
English is the source language.

Usage (from the dex folder, `MHXX Dex/`):
    python3 -I Tools/extract_strings.py Windows/Language "Xcode/MHXX Dex/Resources/Dex.xcstrings"
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from dotnet_resources import read_resources  # noqa: E402

# Windows culture -> Apple localization identifier
LANGUAGES = {
    "en-US": "en",
    "zh-CN": "zh-Hans",
    "zh-TW": "zh-Hant",
    "ja-JP": "ja",
    "ko-KR": "ko",
    "de-DE": "de",
    "fr-FR": "fr",
    "it-IT": "it",
    "es-ES": "es",
}


# Keys Xcode rejects because their generated Swift symbols clash with reserved names.
RENAMED_KEYS = {"Type": "TypeLabel"}


def catalog_key(resource_name: str) -> str:
    key = resource_name.removeprefix("Lang_")
    key = RENAMED_KEYS.get(key, key)
    if key.endswith("%"):
        key = key[:-1] + "Percent"
    return key


def main(language_dir: str, out_path: str) -> None:
    tables = {}
    for culture, lang in LANGUAGES.items():
        path = os.path.join(language_dir, f"Language.{culture}.resources")
        tables[lang] = read_resources(open(path, "rb").read())

    names = sorted(tables["en"])
    for lang, table in tables.items():
        if sorted(table) != names:
            sys.exit(f"error: {lang} keys differ from en")

    strings = {}
    for name in names:
        localizations = {}
        for lang, table in tables.items():
            value = table[name]
            if not isinstance(value, str):
                sys.exit(f"error: {lang}/{name} is not a string")
            # WinForms labels used no-break spaces to stop wrapping; let SwiftUI wrap normally.
            value = value.replace("\u00a0", " ")
            localizations[lang] = {"stringUnit": {"state": "translated", "value": value}}
        key = catalog_key(name)
        if key in strings:
            sys.exit(f"error: duplicate key {key}")
        strings[key] = {
            "comment": f"Original resource key: {name}",
            "extractionState": "manual",
            "localizations": localizations,
        }

    catalog = {"sourceLanguage": "en", "strings": strings, "version": "1.0"}
    with open(out_path, "w", encoding="utf-8") as f:
        json.dump(catalog, f, ensure_ascii=False, indent=2, sort_keys=True)
        f.write("\n")
    print(f"wrote {len(strings)} keys x {len(tables)} languages to {out_path}")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
