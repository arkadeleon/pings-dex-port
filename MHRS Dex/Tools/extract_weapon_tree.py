#!/usr/bin/env python3
"""Extract the weapon upgrade tree hard-coded in MHRS Dex's weapon form (MethodDef 0x060001C6).

The database has no parent column: `DB_Wpn.Child` only counts a weapon's upgrades. Like MHXX
Dex, the tree lives in a 147 KB method that fills a `TreeNode[]` indexed by `Wpn_ID`:

    nodes[3924] = new TreeNode(null, new[] { nodes[...] });

The first 45 bytes are a Dotfuscator control-flow prologue; the tree literal begins at IL_002D.
This script reads the method's IL bytes straight from the exe as data (no `monodis` needed) and
runs a tiny stack machine over them until the method stops storing into the array.

Output is JSON: {"<Wpn_ID>": [<child Wpn_ID>, ...], ...}, listing only weapons with upgrades,
children in the exe's order.

Usage (from the dex folder, `MHRS Dex/`):
    python3 -I Tools/extract_weapon_tree.py "Windows/MHRS Dex.exe" "Xcode/MHRS Dex/Resources/WeaponTree.json"
"""
import json
import os
import struct
import sys

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(REPO_ROOT, "MHXX Dex", "Tools"))
from dotnet_resources import method_body  # noqa: E402

TREE_METHOD = 0x060001C6
TREE_START = 0x2D


def run(code: bytes) -> dict[int, list[int]]:
    stack: list = []
    locals_: dict[int, object] = {}
    children: dict[int, list[int]] = {}
    nodes_field = None
    p = TREE_START
    while p < len(code):
        op = code[p]
        p += 1
        if op == 0x00:  # nop
            continue
        if op == 0x02:  # ldarg.0
            stack.append("this")
        elif op == 0x7B:  # ldfld
            field = struct.unpack_from("<I", code, p)[0]
            p += 4
            nodes_field = nodes_field or field
            if field != nodes_field:
                break  # past the tree literal
            stack.pop()
            stack.append("nodes")
        elif op == 0x14:  # ldnull
            stack.append(None)
        elif op == 0x15:  # ldc.i4.m1
            stack.append(-1)
        elif 0x16 <= op <= 0x1E:  # ldc.i4.0 … ldc.i4.8
            stack.append(op - 0x16)
        elif op == 0x1F:  # ldc.i4.s
            stack.append(struct.unpack_from("<b", code, p)[0])
            p += 1
        elif op == 0x20:  # ldc.i4
            stack.append(struct.unpack_from("<i", code, p)[0])
            p += 4
        elif op == 0x8D:  # newarr
            p += 4
            stack.append([None] * stack.pop())
        elif 0x0A <= op <= 0x0D:  # stloc.0 … stloc.3
            locals_[op - 0x0A] = stack.pop()
        elif 0x06 <= op <= 0x09:  # ldloc.0 … ldloc.3
            stack.append(locals_[op - 0x06])
        elif op == 0x13:  # stloc.s
            idx = code[p]
            p += 1
            locals_[idx] = stack.pop()
        elif op == 0x11:  # ldloc.s
            idx = code[p]
            p += 1
            stack.append(locals_[idx])
        elif op == 0x9A:  # ldelem.ref
            index = stack.pop()
            array = stack.pop()
            stack.append(("node", index) if array == "nodes" else array[index])
        elif op == 0xA2:  # stelem.ref
            value = stack.pop()
            index = stack.pop()
            array = stack.pop()
            if array == "nodes":
                children[index] = value
            else:
                array[index] = value
        elif op == 0x73:  # newobj: TreeNode() or TreeNode(string text, TreeNode[] children)
            p += 4
            if stack and isinstance(stack[-1], list):
                kids = stack.pop()
                stack.pop()  # the text, null
                stack.append([kid[1] for kid in kids])
            else:
                stack.append([])
        else:
            # Stop cleanly if we hit control-flow after the tree literal.
            if children:
                break
            raise SystemExit(f"unexpected opcode {op:#04x} at IL_{p - 1:04x} in the tree literal")
    return {parent: kids for parent, kids in children.items() if kids}


def main(exe_path: str, out_path: str) -> None:
    tree = run(method_body(open(exe_path, "rb").read(), TREE_METHOD))
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    with open(out_path, "w", encoding="utf-8") as f:
        json.dump({str(k): v for k, v in sorted(tree.items())}, f, separators=(",", ":"))
        f.write("\n")
    edges = sum(len(v) for v in tree.values())
    print(f"{len(tree)} weapons with upgrades, {edges} upgrade links -> {out_path}")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    main(sys.argv[1], sys.argv[2])
