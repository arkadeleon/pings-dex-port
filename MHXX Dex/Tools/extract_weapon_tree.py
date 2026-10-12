#!/usr/bin/env python3
"""Extract the weapon upgrade tree that the exe hard-codes in its weapon form (`t`).

The database has no parent column: `DB_Wpn.Child` only counts a weapon's upgrades. The tree lives
in a 420 KB method of class `t` that fills a `TreeNode[]` indexed by `Wpn_ID`:

    nodes[2] = new TreeNode(null, new[] { nodes[3], nodes[54] });

This script runs a tiny stack machine over that method's `monodis` disassembly and writes, for
every weapon, its upgrades in the exe's order. A weapon that is no other weapon's upgrade is a
root of its type's tree.

Output is JSON: {"<Wpn_ID>": [<child Wpn_ID>, ...], ...}, listing only weapons with upgrades.

Usage (from the dex folder, `MHXX Dex/`):
    monodis "Windows/MHXX Dex.exe" > /tmp/mhxx.il
    python3 -I Tools/extract_weapon_tree.py /tmp/mhxx.il "Xcode/MHXX Dex/Resources/WeaponTree.json"
"""
import json
import re
import sys

INSTR = re.compile(r"^\s*IL_[0-9a-f]+:\s+(\S+)\s*(.*)$")
NODE_ARRAY = "TreeNode[] t::"


def parse_int(op: str, arg: str) -> int | None:
    if op in ("ldc.i4", "ldc.i4.s"):
        return int(arg, 0)
    if op.startswith("ldc.i4.") and op[7:].isdigit():
        return int(op[7:])
    if op == "ldc.i4.m1":
        return -1
    return None


def tree_method(lines: list[str]) -> list[str]:
    """The body of the class-`t` method that stores into the TreeNode[] field most often."""
    in_t = False
    best: list[str] = []
    current: list[str] = []
    for line in lines:
        if re.match(r"^\s*\.class .*\bt\s*$", line):
            in_t = True
        elif in_t and "end of class t" in line:
            break
        if not in_t:
            continue
        if ".method" in line:
            current = []
        current.append(line)
        if "end of method" in line and sum(NODE_ARRAY in l for l in current) > sum(NODE_ARRAY in l for l in best):
            best = current
    return best


def run(body: list[str]) -> dict[int, list[int]]:
    stack: list = []
    local3 = None
    children: dict[int, list[int]] = {}
    for line in body:
        m = INSTR.match(line)
        if not m:
            continue
        op, arg = m.groups()
        value = parse_int(op, arg)
        if value is not None:
            stack.append(value)
        elif op == "nop":
            pass
        elif op == "ldarg.0":
            stack.append("this")
        elif op == "ldfld":
            stack.pop()
            stack.append("nodes" if NODE_ARRAY in arg else "other")
            if "nodes" != stack[-1]:
                break  # past the tree literal
        elif op == "ldnull":
            stack.append(None)
        elif op == "newarr":
            stack.append([None] * stack.pop())
        elif op == "stloc.3":
            local3 = stack.pop()
        elif op == "ldloc.3":
            stack.append(local3)
        elif op == "ldelem.ref":
            index = stack.pop()
            array = stack.pop()
            assert array == "nodes", line
            stack.append(("node", index))
        elif op == "stelem.ref":
            value = stack.pop()
            index = stack.pop()
            array = stack.pop()
            if array == "nodes":
                children[index] = value
            else:
                array[index] = value
        elif op == "newobj":
            if "(string, class" in arg:
                kids = stack.pop()
                stack.pop()  # text
                stack.append([kid[1] for kid in kids])
            else:
                stack.append([])
        else:
            raise SystemExit(f"unexpected opcode {op} in tree literal: {line.strip()}")
    return {parent: kids for parent, kids in children.items() if kids}


def main(il_path: str, out_path: str) -> None:
    with open(il_path, encoding="utf-8") as f:
        lines = f.readlines()
    tree = run(tree_method(lines))
    with open(out_path, "w", encoding="utf-8") as f:
        json.dump({str(k): v for k, v in sorted(tree.items())}, f, separators=(",", ":"))
        f.write("\n")
    edges = sum(len(v) for v in tree.values())
    print(f"{len(tree)} weapons with upgrades, {edges} upgrade links -> {out_path}")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    main(sys.argv[1], sys.argv[2])
