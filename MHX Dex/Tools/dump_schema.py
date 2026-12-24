#!/usr/bin/env python3
"""Dump a markdown schema reference for the decrypted SQLite database.

Usage (from the dex folder, `MHX Dex/`):
    python3 -I Tools/dump_schema.py "Xcode/MHX Dex/Resources/mhx.sqlite" Tools/schema.md
"""
import re
import sqlite3
import sys

LANG_COL = re.compile(r"^(.+)_([0-8])$")


def collapse_lang_cols(cols):
    groups = {}
    order = []
    for name, typ in cols:
        m = LANG_COL.match(name)
        if m:
            base, idx = m.group(1), int(m.group(2))
            if base not in groups:
                groups[base] = (set(), typ)
                order.append(("lang", base))
            groups[base][0].add(idx)
        else:
            order.append(("col", (name, typ)))

    out = []
    for kind, val in order:
        if kind == "col":
            name, typ = val
            out.append(f"`{name}` ({typ})" if typ else f"`{name}`")
        else:
            idxs, typ = groups[val]
            span = "0..8" if idxs == set(range(9)) else ",".join(map(str, sorted(idxs)))
            out.append(f"`{val}_{{{span}}}` ({typ})" if typ else f"`{val}_{{{span}}}`")
    return out


def main(db_path: str, out_path: str) -> None:
    con = sqlite3.connect(f"file:{db_path}?mode=ro", uri=True)
    tables = [
        r[0] for r in con.execute(
            "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name"
        )
    ]

    lines = [
        "# Database Schema",
        "",
        f"{len(tables)} tables. Columns suffixed `_0`…`_8` are localized text "
        "(0=English, 1=Chinese Simplified, 2=Chinese Traditional, 3=Japanese, 4=Korean, "
        "5=German, 6=French, 7=Italian, 8=Spanish).",
        "",
    ]

    empty_lang = []
    for t in tables:
        info = con.execute(f'PRAGMA table_info("{t}")').fetchall()
        cols = [(r[1], r[2]) for r in info]
        n = con.execute(f'SELECT COUNT(*) FROM "{t}"').fetchone()[0]
        if n > 0:
            for col, _ in cols:
                if LANG_COL.match(col):
                    non_empty = con.execute(
                        f'SELECT COUNT(*) FROM "{t}" WHERE "{col}" IS NOT NULL AND TRIM("{col}") != ""'
                    ).fetchone()[0]
                    if non_empty == 0:
                        empty_lang.append(f"`{t}.{col}`")

        lines.append(f"## `{t}` ({n:,} rows)")
        lines.append("")
        lines.append(", ".join(collapse_lang_cols(cols)))
        lines.append("")

    if empty_lang:
        lines.insert(4, f"Empty language columns ({len(empty_lang)}): " + ", ".join(empty_lang))
        lines.insert(5, "")
    else:
        lines.insert(4, "Empty language columns: none.")
        lines.insert(5, "")

    with open(out_path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))
    print(f"wrote {len(tables)} tables ({len(empty_lang)} empty lang cols) -> {out_path}")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
