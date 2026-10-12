#!/usr/bin/env python3
"""Extract the SQL the exe runs, stitched from string.Concat calls in the IL.

Input is a `monodis` disassembly of the exe. Within each method, string literals and runtime
values are collected until a `string::Concat` call joins them; joined strings and bare literals
containing SELECT are emitted. Runtime values become placeholders:

- `{lang}`  a value appended right after a column prefix ending in `_` (e.g. `Itm_Name_`):
            the game-language index 0…8 (see Tools/schema.md)
- `{argN}`  method argument N (usually an entity ID or filter value)
- `{locN}`  local variable N
- `{field}` a static field
- `{expr}`  anything else (e.g. a method call result)

This is a heuristic reconstruction for reading, not executable SQL.

Usage (from the dex folder, `MHXX Dex/`):
    monodis "Windows/MHXX Dex.exe" > /tmp/mhxx.il
    python3 -I Tools/extract_sql.py /tmp/mhxx.il Tools/sql
"""
import os
import re
import shutil
import sys

INSTR = re.compile(r"^\s*IL_[0-9a-f]+:\s+(\S+)\s*(.*)$")
CLASS = re.compile(r"^\s*\.class .*?(\S+)\s*$")
METHOD_NAME = re.compile(r"default\s+\S+(?:\s+\S+)*?\s+'?([^'\s(]+)'?\s*\(")
SQL_HINT = re.compile(r"\bSELECT\b", re.I)


def class_file_name(name: str) -> str:
    if re.fullmatch(r"[A-Za-z0-9_]+", name):
        return name
    return "u" + "_".join(f"{ord(c):04x}" for c in name)


def placeholder(op: str, arg: str, pieces: list) -> str:
    if pieces and isinstance(pieces[-1], str) and pieces[-1].endswith("_"):
        return "{lang}"
    if op.startswith("ldarg"):
        n = arg or op.split(".")[-1]
        return "{arg" + n + "}"
    if op.startswith("ldloc"):
        n = arg or op.split(".")[-1]
        return "{loc" + n + "}"
    if op == "ldsfld":
        return "{field}"
    return "{expr}"


def main(il_path: str, out_dir: str) -> None:
    lines = open(il_path, encoding="utf-8", errors="replace").read().split("\n")

    results = {}          # class -> [(method, sql)]
    literals = {}         # class -> [(method, SELECT-bearing literal)], to report unstitched ones
    current_class = "?"
    current_method = "?"
    method_index = 0
    pieces = []
    instrs = []

    def emit(sql: str):
        results.setdefault(current_class, []).append((current_method, sql))

    def flush_method():
        # `pieces` is the string expression being built; `strings` remembers string values
        # stored in locals, so queries built across several statements are stitched together.
        nonlocal instrs
        pieces.clear()
        strings = {}
        for i, (op, arg) in enumerate(instrs):
            nxt = instrs[i + 1][0] if i + 1 < len(instrs) else ""
            nxt_arg = instrs[i + 1][1] if i + 1 < len(instrs) else ""
            if op == "ldstr":
                literal = arg[1:-1].encode().decode("unicode_escape").encode("latin-1").decode("utf-8")
                pieces.append(literal)
                if SQL_HINT.search(literal):
                    literals.setdefault(current_class, []).append((current_method, literal))
            elif op.startswith(("ldarg", "ldloc")) and not op.startswith(("ldloca", "ldarga")):
                # Skip array references (followed by an index) and the array passed to Concat.
                if nxt.startswith("ldc.i4") or (nxt == "call" and "Concat(object[])" in nxt_arg):
                    continue
                n = arg or op.split(".")[-1]
                if op.startswith("ldloc") and n in strings:
                    pieces.append(strings[n])
                else:
                    pieces.append(placeholder(op, arg, pieces))
            elif op == "ldsfld" and "string" in arg.split("'")[0]:
                pieces.append(placeholder(op, arg, pieces))
            elif op in ("call", "callvirt") and "string::Concat" in arg:
                joined = "".join(pieces)
                pieces.clear()
                pieces.append(joined)
            elif op in ("call", "callvirt") and "ToString" in arg:
                continue
            elif op in ("newobj", "callvirt") and ("SQLite" in arg or "CommandText" in arg):
                # The query is consumed here: emit the most recent SELECT-bearing value.
                for p in reversed(pieces):
                    if SQL_HINT.search(p):
                        emit(p)
                        break
                pieces.clear()
            elif op in ("call", "callvirt"):
                # Forms hand finished queries to data-layer helpers taking a string.
                params = arg[arg.find("(") + 1:arg.rfind(")")]
                query = next((p for p in reversed(pieces) if SQL_HINT.search(p)), None)
                if "string" in params and query:
                    emit(query)
                    pieces.clear()
                    continue
                ret = arg.removeprefix("instance ").split(" ")[0]
                if ret == "string":
                    pieces.append("{expr}")
                else:
                    pieces.clear()
            elif op.startswith("stloc"):
                n = arg or op.split(".")[-1]
                if pieces:
                    strings[n] = "".join(pieces) if len(pieces) > 1 else pieces[-1]
                else:
                    strings.pop(n, None)
                pieces.clear()
            elif op in ("pop", "ret") or op.startswith(("br", "beq", "bne", "bge", "bgt", "ble", "blt")):
                pieces.clear()
        instrs = []

    for line in lines:
        m = CLASS.match(line)
        if m and line.lstrip().startswith(".class"):
            flush_method()
            current_class = m.group(1).strip("'")
            method_index = 0
            continue
        if line.lstrip().startswith(".method"):
            flush_method()
            method_index += 1
            current_method = f"method #{method_index}"
            continue
        if line.lstrip().startswith("default") or line.lstrip().startswith("instance default"):
            nm = METHOD_NAME.search(line)
            if nm:
                current_method = f"method #{method_index} {nm.group(1)}"
            continue
        m = INSTR.match(line)
        if m:
            instrs.append((m.group(1), m.group(2)))
    flush_method()

    if os.path.exists(out_dir):
        shutil.rmtree(out_dir)
    os.makedirs(out_dir)
    index = ["# SQL by class", "", "Generated by `Tools/extract_sql.py`. Placeholders are explained in that script.", "",
             "| Class | File | Queries | Unstitched fragments |", "|---|---|---|---|"]
    total = 0
    fragments_total = 0
    for cls in sorted(set(results) | set(literals), key=lambda c: (len(c) > 1 or not c.isascii(), c)):
        seen = []
        for method, sql in results.get(cls, []):
            if (method, sql) not in seen:
                seen.append((method, sql))
        # Literals the linear pass could not stitch (e.g. alternative branches of an if/else).
        fragments = []
        for method, lit in literals.get(cls, []):
            if not any(lit in sql for _, sql in seen) and (method, lit) not in fragments:
                fragments.append((method, lit))
        fragments_total += len(fragments)
        fname = f"{class_file_name(cls)}.sql"
        with open(os.path.join(out_dir, fname), "w", encoding="utf-8") as f:
            f.write(f"-- Class '{cls}' ({len(seen)} queries)\n")
            last = None
            for method, sql in seen:
                if method != last:
                    f.write(f"\n-- {method}\n")
                    last = method
                f.write(sql.strip() + ";\n")
            if fragments:
                f.write("\n-- Unstitched fragments: SELECT literals built on branches the linear pass\n"
                        "-- could not follow. Read the IL of the named method to assemble them.\n")
                for method, lit in fragments:
                    f.write(f"-- [{method}] {lit.strip()}\n")
        index.append(f"| `{cls}` | [{fname}]({fname}) | {len(seen)} | {len(fragments)} |")
        total += len(seen)
    with open(os.path.join(out_dir, "README.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(index) + "\n")
    print(f"wrote {total} queries and {fragments_total} unstitched fragments to {out_dir}")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
