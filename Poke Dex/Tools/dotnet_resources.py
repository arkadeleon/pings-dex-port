"""Minimal readers for .NET PE manifest resources and `.resources` files.

Only what the MHXX Dex extraction needs: string entries and the PNG/BMP bytes
inside serialized System.Drawing.Bitmap entries. Nothing is executed.
"""
import struct


# --- PE / CLI ---------------------------------------------------------------

def _sections(pe: bytes):
    pe_off = struct.unpack_from("<I", pe, 0x3C)[0]
    n_sections = struct.unpack_from("<H", pe, pe_off + 6)[0]
    opt_size = struct.unpack_from("<H", pe, pe_off + 20)[0]
    sec_off = pe_off + 24 + opt_size
    for i in range(n_sections):
        o = sec_off + i * 40
        vsize, va, raw_size, raw_ptr = struct.unpack_from("<IIII", pe, o + 8)
        yield va, max(vsize, raw_size), raw_ptr
    return


def _rva_to_offset(pe: bytes, rva: int) -> int:
    for va, size, raw in _sections(pe):
        if va <= rva < va + size:
            return rva - va + raw
    raise ValueError(f"RVA {rva:#x} not in any section")


def _cli_header(pe: bytes):
    pe_off = struct.unpack_from("<I", pe, 0x3C)[0]
    magic = struct.unpack_from("<H", pe, pe_off + 24)[0]
    dd_off = pe_off + 24 + (96 if magic == 0x10B else 112)
    cli_rva = struct.unpack_from("<I", pe, dd_off + 14 * 8)[0]
    o = _rva_to_offset(pe, cli_rva)
    meta_rva, meta_size, _, _, res_rva, res_size = struct.unpack_from("<IIIIII", pe, o + 8)
    return meta_rva, res_rva


def _read_compressed_uint(b: bytes, o: int):
    x = b[o]
    if x & 0x80 == 0:
        return x, o + 1
    if x & 0xC0 == 0x80:
        return ((x & 0x3F) << 8) | b[o + 1], o + 2
    return ((x & 0x1F) << 24) | (b[o + 1] << 16) | (b[o + 2] << 8) | b[o + 3], o + 4


def _metadata(pe: bytes):
    """The metadata tables' row counts, row sizes and file offsets, and the heaps' index
    sizes, for tables 0x00…0x28."""
    meta_rva, _ = _cli_header(pe)
    m = _rva_to_offset(pe, meta_rva)

    ver_len = struct.unpack_from("<I", pe, m + 12)[0]
    o = m + 16 + ver_len + 2
    n_streams = struct.unpack_from("<H", pe, o)[0]
    o += 2
    streams = {}
    for _ in range(n_streams):
        off, size = struct.unpack_from("<II", pe, o)
        o += 8
        end = pe.index(b"\0", o)
        name = pe[o:end].decode()
        o = (end + 4) & ~3
        streams[name] = (m + off, size)

    tbl, _ = streams.get("#~") or streams["#-"]
    strings_off, _ = streams["#Strings"]
    heap_sizes = pe[tbl + 6]
    valid = struct.unpack_from("<Q", pe, tbl + 8)[0]
    o = tbl + 24
    rows = [0] * 64
    for i in range(64):
        if valid >> i & 1:
            rows[i] = struct.unpack_from("<I", pe, o)[0]
            o += 4

    str_idx = 4 if heap_sizes & 1 else 2
    guid_idx = 4 if heap_sizes & 2 else 2
    blob_idx = 4 if heap_sizes & 4 else 2

    def idx(*tables, tag_bits=0):
        big = max(rows[t] for t in tables) >= (1 << (16 - tag_bits))
        return 4 if big else 2

    # Row sizes for tables 0x00..0x27 (enough to reach ManifestResource = 0x28).
    tdor = idx(0x02, 0x01, 0x1B, tag_bits=2)
    hca = idx(0x02, 0x01, 0x1B, 0x14, 0x06, 0x04, 0x08, 0x09, 0x0A, 0x00, 0x0E, 0x17,
              0x1A, 0x11, 0x20, 0x23, 0x26, 0x27, 0x28, tag_bits=5)
    cat = idx(0x06, 0x0A, tag_bits=3)
    hc = idx(0x04, 0x08, 0x17, tag_bits=2)
    hfm = idx(0x04, 0x08, tag_bits=1)
    hds = idx(0x02, 0x06, 0x20, tag_bits=2)
    mrp = idx(0x02, 0x1A, 0x01, 0x06, 0x1B, tag_bits=3)
    hs = idx(0x14, 0x17, tag_bits=1)
    mdor = idx(0x06, 0x0A, tag_bits=1)
    mf = idx(0x04, 0x06, tag_bits=1)
    rs = idx(0x00, 0x1A, 0x23, 0x01, tag_bits=2)
    impl = idx(0x26, 0x23, 0x27, tag_bits=2)
    t = lambda n: idx(n)
    sizes = {
        0x00: 2 + str_idx + guid_idx * 3,
        0x01: rs + str_idx * 2,
        0x02: 4 + str_idx * 2 + tdor + t(0x04) + t(0x06),
        0x03: t(0x04),
        0x04: 2 + str_idx + blob_idx,
        0x05: t(0x06),
        0x06: 4 + 2 + 2 + str_idx + blob_idx + t(0x08),
        0x07: t(0x08),
        0x08: 2 + 2 + str_idx,
        0x09: t(0x02) + tdor,
        0x0A: mrp + str_idx + blob_idx,
        0x0B: 2 + hc + blob_idx,
        0x0C: hca + cat + blob_idx,
        0x0D: hfm + blob_idx,
        0x0E: 2 + hds + blob_idx,
        0x0F: 2 + 4 + t(0x02),
        0x10: 4 + t(0x04),
        0x11: blob_idx,
        0x12: t(0x02) + t(0x14),
        0x13: t(0x14),
        0x14: 2 + str_idx + tdor,
        0x15: t(0x02) + t(0x17),
        0x16: t(0x17),
        0x17: 2 + str_idx + blob_idx,
        0x18: 2 + t(0x06) + hs,
        0x19: t(0x02) + mdor * 2,
        0x1A: str_idx,
        0x1B: blob_idx,
        0x1C: 2 + mf + str_idx + t(0x1A),
        0x1D: 4 + t(0x04),
        0x1E: 4 + 4,
        0x1F: 4,
        0x20: 4 + 2 * 4 + 4 + blob_idx + str_idx * 2,
        0x21: 4,
        0x22: 4 * 3,
        0x23: 2 * 4 + 4 + blob_idx + str_idx * 2 + blob_idx,
        0x24: 4 + t(0x23),
        0x25: 4 * 3 + t(0x23),
        0x26: 4 + str_idx + blob_idx,
        0x27: 4 + 4 + str_idx * 2 + impl,
    }
    offsets = {}
    for i in range(0x29):
        offsets[i] = o
        o += rows[i] * sizes.get(i, 0)
    return {"rows": rows, "sizes": sizes, "offsets": offsets, "str_idx": str_idx, "impl": impl, "strings": streams["#Strings"][0]}


def manifest_resources(pe: bytes) -> dict[str, bytes]:
    """Return {name: bytes} for every embedded manifest resource."""
    _, res_rva = _cli_header(pe)
    res_base = _rva_to_offset(pe, res_rva)
    md = _metadata(pe)
    rows, str_idx, impl, strings_off = md["rows"], md["str_idx"], md["impl"], md["strings"]
    o = md["offsets"][0x28]

    def rd(o, n):
        return struct.unpack_from("<I" if n == 4 else "<H", pe, o)[0]

    out = {}
    for _ in range(rows[0x28]):
        offset = struct.unpack_from("<I", pe, o)[0]
        name_i = rd(o + 8, str_idx)
        implementation = rd(o + 8 + str_idx, impl)
        o += 8 + str_idx + impl
        if implementation:
            continue
        end = pe.index(b"\0", strings_off + name_i)
        name = pe[strings_off + name_i:end].decode()
        p = res_base + offset
        length = struct.unpack_from("<I", pe, p)[0]
        out[name] = pe[p + 4:p + 4 + length]
    return out


def method_body(pe: bytes, token: int) -> bytes:
    """The IL code of the method with MethodDef token `token` (0x06xxxxxx), read as data."""
    md = _metadata(pe)
    row = (token & 0xFFFFFF) - 1
    assert token >> 24 == 0x06 and 0 <= row < md["rows"][0x06], hex(token)
    rva = struct.unpack_from("<I", pe, md["offsets"][0x06] + row * md["sizes"][0x06])[0]
    o = _rva_to_offset(pe, rva)
    if pe[o] & 3 == 2:  # tiny header
        return pe[o + 1:o + 1 + (pe[o] >> 2)]
    header_size = (struct.unpack_from("<H", pe, o)[0] >> 12) * 4
    code_size = struct.unpack_from("<I", pe, o + 4)[0]
    return pe[o + header_size:o + header_size + code_size]


# --- .resources -------------------------------------------------------------

def _read_7bit(b: bytes, o: int):
    value = shift = 0
    while True:
        x = b[o]
        o += 1
        value |= (x & 0x7F) << shift
        shift += 7
        if not x & 0x80:
            return value, o


def _read_prefixed(b: bytes, o: int):
    n, o = _read_7bit(b, o)
    return b[o:o + n], o + n


def read_resources(data: bytes) -> dict[str, object]:
    """Parse a v2 `.resources` blob.

    Returns {name: value} where value is a str, bytes, or ("object", type_name, raw_bytes)
    for BinaryFormatter-serialized objects such as System.Drawing.Bitmap.
    """
    magic, _hdr_ver, skip = struct.unpack_from("<III", data, 0)
    if magic != 0xBEEFCACE:
        raise ValueError("not a .resources file")
    o = 12 + skip
    version, n_res, n_types = struct.unpack_from("<III", data, o)
    o += 12
    types = []
    for _ in range(n_types):
        s, o = _read_prefixed(data, o)
        types.append(s.decode("utf-8"))
    o += (-o) % 8                       # "PAD" alignment
    o += 4 * n_res                      # name hashes
    name_pos = struct.unpack_from(f"<{n_res}I", data, o)
    o += 4 * n_res
    data_section = struct.unpack_from("<I", data, o)[0]
    names_start = o + 4

    entries = []
    for p in name_pos:
        raw, q = _read_prefixed(data, names_start + p)
        entries.append((raw.decode("utf-16-le"), struct.unpack_from("<I", data, q)[0]))
    entries.sort(key=lambda e: e[1])

    out = {}
    for i, (name, off) in enumerate(entries):
        start = data_section + off
        end = data_section + entries[i + 1][1] if i + 1 < len(entries) else len(data)
        code, q = _read_7bit(data, start)
        if version == 1:
            out[name] = ("object", types[code] if code < len(types) else "?", data[q:end])
        elif code == 0x01:              # String
            s, _ = _read_prefixed(data, q)
            out[name] = s.decode("utf-8")
        elif code in (0x20, 0x21):      # ByteArray / Stream
            n = struct.unpack_from("<I", data, q)[0]
            out[name] = data[q + 4:q + 4 + n]
        elif code >= 0x40:
            out[name] = ("object", types[code - 0x40], data[q:end])
        else:
            out[name] = ("primitive", code, data[q:end])
    return out


IMAGE_SIGNATURES = (
    (b"\x89PNG\r\n\x1a\n", "png"),
    (b"GIF8", "gif"),
    (b"\xff\xd8\xff", "jpg"),
    (b"BM", "bmp"),
)


def embedded_image(raw: bytes):
    """Find the image file inside a serialized Bitmap's `Data` byte array."""
    for sig, ext in IMAGE_SIGNATURES:
        i = raw.find(sig)
        if i < 0:
            continue
        # The byte[] length precedes the payload as an int32 in BinaryFormatter.
        n = struct.unpack_from("<I", raw, i - 4)[0] if i >= 4 else 0
        if 0 < n <= len(raw) - i:
            return raw[i:i + n], ext
        return raw[i:], ext
    return None
