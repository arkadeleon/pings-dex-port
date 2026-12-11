#!/usr/bin/env python3
"""Extract decoded SQL queries, form mapping, and color palettes from PokeDex.exe.

PokeDex.exe is Dotfuscator-obfuscated: every string literal is stored encrypted in the #US heap
and decoded at runtime by method 0x06000001(string, int salt) using UTF-16 byte-swap +
XOR (0x1F7DB302 + salt + 2*i) / (0x1F7DB302 + salt + 2*i + 1).

This script reads the PE metadata and CIL method bodies strictly as data (never executing the exe),
decodes all string calls per TypeDef/MethodDef, writes per-form SQL & notes into `Tools/sql/`,
and samples the Type / Status bitmap RGB colors from `System.Data.SQLite.EF6.dll` and `PokeDex.exe`.

Usage (from `Poke Dex/`):
    python3 -I Tools/extract_sql.py "Windows/PokeDex.exe" "Windows/System.Data.SQLite.EF6.dll" Tools/sql
"""
from __future__ import annotations

import os
import re
import struct
import sys
import zlib

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import dotnet_resources as dr  # noqa: E402

DECRYPTOR_TOKEN = 0x06000001
DOTF_SEED = 0x1F7DB302


def parse_pe_streams(pe: bytes) -> dict:
    pe_off = struct.unpack_from("<I", pe, 0x3C)[0]
    nsect = struct.unpack_from("<H", pe, pe_off + 6)[0]
    opt_size = struct.unpack_from("<H", pe, pe_off + 20)[0]
    sect_off = pe_off + 24 + opt_size
    sections = []
    for k in range(nsect):
        o = sect_off + 40 * k
        vsize, vaddr, rsize, roff = struct.unpack_from("<IIII", pe, o + 8)
        sections.append((vaddr, vsize, roff, rsize))

    def rva_to_off(rva: int) -> int:
        for vaddr, vsize, roff, rsize in sections:
            if vaddr <= rva < vaddr + max(vsize, rsize):
                return roff + (rva - vaddr)
        raise ValueError(hex(rva))

    magic = struct.unpack_from("<H", pe, pe_off + 24)[0]
    dd_off = pe_off + 24 + (96 if magic == 0x10B else 112)
    cli_rva = struct.unpack_from("<I", pe, dd_off + 14 * 8)[0]
    cli_off = rva_to_off(cli_rva)
    meta_rva = struct.unpack_from("<I", pe, cli_off + 8)[0]
    meta_off = rva_to_off(meta_rva)
    ver_len = struct.unpack_from("<I", pe, meta_off + 12)[0]
    nstreams = struct.unpack_from("<H", pe, meta_off + 16 + ver_len + 2)[0]
    p = meta_off + 16 + ver_len + 4
    streams = {}
    for _ in range(nstreams):
        soff, ssize = struct.unpack_from("<II", pe, p)
        p += 8
        end = pe.index(b"\x00", p)
        sname = pe[p:end].decode("ascii")
        p = (end + 4) & ~3
        streams[sname] = pe[meta_off + soff : meta_off + soff + ssize]
    return streams


def read_us(us: bytes, token: int) -> bytes:
    idx = token & 0x00FFFFFF
    if idx == 0 or idx >= len(us):
        return b""
    b0 = us[idx]
    if (b0 & 0x80) == 0:
        ln, start = b0, idx + 1
    elif (b0 & 0xC0) == 0x80:
        ln, start = ((b0 & 0x3F) << 8) | us[idx + 1], idx + 2
    else:
        ln = ((b0 & 0x1F) << 24) | (us[idx + 1] << 16) | (us[idx + 2] << 8) | us[idx + 3]
        start = idx + 4
    return b"" if ln <= 1 else us[start : start + ln - 1]


def decode_dotf(raw: bytes, salt: int) -> str:
    num = (DOTF_SEED + salt) & 0xFF
    n = len(raw) // 2
    out = bytearray(n * 2)
    for i in range(n):
        c0, c1 = raw[2 * i], raw[2 * i + 1]
        b1 = c0 ^ ((num + 2 * i) & 0xFF)
        b2 = c1 ^ ((num + 2 * i + 1) & 0xFF)
        out[2 * i] = b2
        out[2 * i + 1] = b1
    return out.decode("utf-16le", errors="replace")


def scan_method_strings(il: bytes, us: bytes) -> list[str]:
    """Decode all `ldstr <tok>; <salt>; call 0x06000001` sequences in a CIL method body."""
    results = []
    local_consts: dict[int, int] = {}
    i = 0
    prev_int = None
    last_us = None
    last_salt = None
    n = len(il)
    while i < n:
        op = il[i]
        if op == 0xFE:
            op2 = il[i + 1] if i + 1 < n else 0
            if op2 == 0x0C:  # ldloc uint16
                loc = struct.unpack_from("<H", il, i + 2)[0]
                last_salt = local_consts.get(loc)
                i += 4
            elif op2 == 0x0E:  # stloc uint16
                loc = struct.unpack_from("<H", il, i + 2)[0]
                if prev_int is not None and loc not in local_consts:
                    local_consts[loc] = prev_int
                prev_int = None
                i += 4
            elif op2 in (0x06, 0x07, 0x16, 0x1C):
                i += 6
            elif op2 in (0x09, 0x0A, 0x0B, 0x0D):
                i += 4
            else:
                i += 2
            continue

        if op == 0x72:  # ldstr
            last_us = struct.unpack_from("<I", il, i + 1)[0]
            last_salt = None
            i += 5
        elif 0x16 <= op <= 0x1E:
            val = op - 0x16
            prev_int = val
            last_salt = val
            i += 1
        elif op == 0x15:
            prev_int = -1
            last_salt = -1
            i += 1
        elif op == 0x1F:
            val = struct.unpack_from("<b", il, i + 1)[0]
            prev_int = val
            last_salt = val
            i += 2
        elif op == 0x20:
            val = struct.unpack_from("<i", il, i + 1)[0]
            prev_int = val
            last_salt = val
            i += 5
        elif 0x0A <= op <= 0x0D:  # stloc.0..3
            loc = op - 0x0A
            if prev_int is not None and loc not in local_consts:
                local_consts[loc] = prev_int
            prev_int = None
            i += 1
        elif op == 0x13:  # stloc.s
            loc = il[i + 1]
            if prev_int is not None and loc not in local_consts:
                local_consts[loc] = prev_int
            prev_int = None
            i += 2
        elif 0x06 <= op <= 0x09:  # ldloc.0..3
            last_salt = local_consts.get(op - 0x06)
            i += 1
        elif op == 0x11:  # ldloc.s
            last_salt = local_consts.get(il[i + 1])
            i += 2
        elif op == 0x28:  # call
            tok = struct.unpack_from("<I", il, i + 1)[0]
            if tok == DECRYPTOR_TOKEN and last_us is not None and last_salt is not None:
                results.append(decode_dotf(read_us(us, last_us), last_salt))
            last_us = None
            last_salt = None
            prev_int = None
            i += 5
        elif op == 0x45:  # switch
            cnt = struct.unpack_from("<I", il, i + 1)[0]
            i += 5 + 4 * cnt
        elif op in (0x21, 0x23):
            prev_int = None
            i += 9
        elif op in (
            0x22, 0x27, 0x29, 0x38, 0x39, 0x3A, 0x3B, 0x3C, 0x3D, 0x3E, 0x3F,
            0x40, 0x41, 0x42, 0x43, 0x44, 0x6F, 0x70, 0x71, 0x73, 0x74, 0x75,
            0x79, 0x7B, 0x7C, 0x7D, 0x7E, 0x7F, 0x80, 0x81, 0x8C, 0x8D, 0x8F,
            0xA3, 0xA4, 0xA5, 0xC2, 0xC6, 0xD0, 0xDD,
        ):
            prev_int = None
            i += 5
        elif op in (
            0x0E, 0x0F, 0x10, 0x12, 0x2B, 0x2C, 0x2D, 0x2E, 0x2F, 0x30, 0x31,
            0x32, 0x33, 0x34, 0x35, 0x36, 0x37, 0xDE,
        ):
            prev_int = None
            i += 2
        else:
            i += 1
    return results


def sample_png_dominant_rgb(png_bytes: bytes) -> tuple[int, int, int] | None:
    """Read a PNG's most frequent non-white, non-black, opaque pixel RGB."""
    if not png_bytes.startswith(b"\x89PNG\r\n\x1a\n"):
        return None
    pos = 8
    w = h = bit_depth = color_type = 0
    idat = bytearray()
    palette = None
    while pos + 8 <= len(png_bytes):
        ln, ctype = struct.unpack_from(">I4s", png_bytes, pos)
        data = png_bytes[pos + 8 : pos + 8 + ln]
        pos += 12 + ln
        if ctype == b"IHDR":
            w, h, bit_depth, color_type = struct.unpack_from(">IIBB", data, 0)
        elif ctype == b"PLTE":
            palette = [tuple(data[k : k + 3]) for k in range(0, len(data), 3)]
        elif ctype == b"IDAT":
            idat.extend(data)
        elif ctype == b"IEND":
            break
    if bit_depth != 8 or color_type not in (2, 3, 6):
        return None
    raw = zlib.decompress(bytes(idat))
    bpp = {2: 3, 3: 1, 6: 4}[color_type]
    stride = w * bpp
    prev = bytearray(stride)
    counts: dict[tuple[int, int, int], int] = {}
    idx = 0
    for _ in range(h):
        flt = raw[idx]
        idx += 1
        row = bytearray(raw[idx : idx + stride])
        idx += stride
        for x in range(stride):
            a = row[x - bpp] if x >= bpp else 0
            b = prev[x]
            c = prev[x - bpp] if x >= bpp else 0
            if flt == 1:
                row[x] = (row[x] + a) & 0xFF
            elif flt == 2:
                row[x] = (row[x] + b) & 0xFF
            elif flt == 3:
                row[x] = (row[x] + ((a + b) >> 1)) & 0xFF
            elif flt == 4:
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                row[x] = (row[x] + pr) & 0xFF
        prev = row
        for x in range(w):
            if color_type == 3 and palette:
                rgb = palette[row[x]]
                alpha = 255
            elif color_type == 2:
                rgb = (row[x * 3], row[x * 3 + 1], row[x * 3 + 2])
                alpha = 255
            else:
                rgb = (row[x * 4], row[x * 4 + 1], row[x * 4 + 2])
                alpha = row[x * 4 + 3]
            if alpha < 240:
                continue
            # Ignore pure white/near-white text & dark borders
            if min(rgb) > 225 or max(rgb) < 40:
                continue
            counts[rgb] = counts.get(rgb, 0) + 1
    if not counts:
        return None
    return max(counts.items(), key=lambda kv: kv[1])[0]


def main(exe_path: str, ef6_path: str, out_dir: str) -> None:
    os.makedirs(out_dir, exist_ok=True)
    pe = open(exe_path, "rb").read()
    meta = dr._metadata(pe)
    streams = parse_pe_streams(pe)
    us = streams["#US"]
    sstr = streams["#Strings"]

    rows, sizes, offsets = meta["rows"], meta["sizes"], meta["offsets"]
    td_off, td_sz = offsets[2], sizes[2]
    str_sz = meta["str_idx"]
    md_idx_sz = 2 if rows[6] < 65536 else 4
    fd_idx_sz = 2 if rows[4] < 65536 else 4
    td_or_ref_sz = 2 if max(rows[2], rows[1], rows[0x1B]) < (1 << 14) else 4

    typedefs = []
    for i in range(rows[2]):
        o = td_off + i * td_sz + 4
        name_i = struct.unpack_from("<H" if str_sz == 2 else "<I", pe, o)[0]
        o += str_sz + str_sz + td_or_ref_sz + fd_idx_sz
        mlist = struct.unpack_from("<H" if md_idx_sz == 2 else "<I", pe, o)[0]
        name = sstr[name_i : sstr.index(b"\x00", name_i)].decode("utf-8", "replace")
        typedefs.append((i + 1, name, mlist))

    summary_lines = [
        "# PokeDex.exe Form & SQL Map",
        "",
        "Generated by `Tools/extract_sql.py` from `Windows/PokeDex.exe`.",
        "",
        "| TypeDef | Class | Internal Form Name | Total Strings | SQL Methods |",
        "|---:|---|---|---:|---:|",
    ]

    sql_re = re.compile(r"\b(SELECT|FROM|WHERE|JOIN|ORDER BY|GROUP BY|UNION)\b", re.IGNORECASE)
    total_sql_methods = 0

    for idx, (tid, tname, mlist) in enumerate(typedefs):
        nxt = typedefs[idx + 1][2] if idx + 1 < len(typedefs) else rows[6] + 1
        all_strs = []
        sql_methods = []
        for m in range(mlist, nxt):
            try:
                il = dr.method_body(pe, 0x06000000 | m)
            except Exception:
                continue
            if not il:
                continue
            strs = scan_method_strings(il, us)
            if not strs:
                continue
            all_strs.extend(strs)
            if any(sql_re.search(s) for s in strs):
                sql_methods.append((m, strs))

        forms = [s for s in all_strs if s.startswith("Form_")]
        form_name = forms[0] if forms else "–"
        if all_strs:
            summary_lines.append(
                f"| {tid} | `{tname}` | `{form_name}` | {len(all_strs)} | {len(sql_methods)} |"
            )

        if sql_methods:
            total_sql_methods += len(sql_methods)
            safe = form_name if form_name != "–" else f"type_{tid:02d}"
            fpath = os.path.join(out_dir, f"{safe}.sql.txt")
            with open(fpath, "w", encoding="utf-8") as f:
                f.write(f"# TypeDef {tid} ({tname}) — {form_name}\n\n")
                for m, strs in sql_methods:
                    f.write(f"## Method 0x06{m:06x}\n")
                    for s in strs:
                        if sql_re.search(s) or "DB_" in s or "ID_" in s or "AND " in s or "OR " in s or "LIKE" in s:
                            f.write(f"  {s!r}\n")
                    f.write("\n")

    # Extract Type (1..18) and Status dominant RGB colors from bitmaps
    ef6 = open(ef6_path, "rb").read()
    ef6_res = dr.manifest_resources(ef6)
    type_pack = dr.read_resources(ef6_res["Image_PokeDex_ImgFile.Resource Type.resources"])
    exe_res = dr.manifest_resources(pe)
    exe_pack = dr.read_resources(exe_res["PokeDex.Resource Image.resources"])

    color_lines = [
        "# Poke Dex Type & Status Color Palette",
        "",
        "Sampled from `System.Data.SQLite.EF6.dll` (`Type_01_0`…`Type_18_0`) and `PokeDex.exe` (`Stat_*_0`) for native Retina badges.",
        "",
        "## 18 Types",
        "",
        "| Type ID | Key | Hex | RGB |",
        "|---:|---|---|---|",
    ]
    for tid in range(1, 19):
        key = f"Type_{tid:02d}_0"
        val = type_pack.get(key)
        found = dr.embedded_image(val[2]) if isinstance(val, tuple) else None
        rgb = sample_png_dominant_rgb(found[0]) if found else None
        if rgb:
            color_lines.append(f"| {tid} | `{key}` | `#{rgb[0]:02X}{rgb[1]:02X}{rgb[2]:02X}` | `({rgb[0]}, {rgb[1]}, {rgb[2]})` |")

    color_lines += [
        "",
        "## 5 Status Conditions",
        "",
        "| Status | Key | Hex | RGB |",
        "|---|---|---|---|",
    ]
    for st in ("Burn", "Freeze", "Paralyze", "Poison", "Sleep"):
        key = f"Stat_{st}_0"
        val = exe_pack.get(key)
        found = dr.embedded_image(val[2]) if isinstance(val, tuple) else None
        rgb = sample_png_dominant_rgb(found[0]) if found else None
        if rgb:
            color_lines.append(f"| {st} | `{key}` | `#{rgb[0]:02X}{rgb[1]:02X}{rgb[2]:02X}` | `({rgb[0]}, {rgb[1]}, {rgb[2]})` |")

    with open(os.path.join(out_dir, "README.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(summary_lines) + "\n")
    with open(os.path.join(out_dir, "colors.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(color_lines) + "\n")

    print(f"wrote {out_dir}/README.md, colors.md, and {total_sql_methods} SQL method dumps")


if __name__ == "__main__":
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2], sys.argv[3])
