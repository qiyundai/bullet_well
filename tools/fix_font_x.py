"""Kenney Future (CC0) draws X almost exactly like H. Replaces that glyph with a real X, in place."""
import struct, sys
path = sys.argv[1]
d = bytearray(open(path, "rb").read())
u16 = lambda o: struct.unpack_from(">H", d, o)[0]
u32 = lambda o: struct.unpack_from(">I", d, o)[0]
tables = {bytes(d[12 + i * 16:16 + i * 16]).decode(): (12 + i * 16, u32(20 + i * 16), u32(24 + i * 16)) for i in range(u16(4))}
loca, glyf, cmap = tables["loca"][1], tables["glyf"][1], tables["cmap"][1]
long_loca = u16(tables["head"][1] + 50) == 1
off = lambda g: u32(loca + g * 4) if long_loca else u16(loca + g * 2) * 2


def gid(ch):
    for i in range(u16(cmap + 2)):
        t = cmap + u32(cmap + 4 + i * 8 + 4)
        if u16(t) != 4:
            continue
        n = u16(t + 6) // 2
        for s in range(n):
            end, start = u16(t + 14 + s * 2), u16(t + 16 + n * 2 + s * 2)
            if start <= ord(ch) <= end:
                delta, ro_at = u16(t + 16 + n * 4 + s * 2), t + 16 + n * 6 + s * 2
                ro = u16(ro_at)
                g = u16(ro_at + ro + (ord(ch) - start) * 2) if ro else ord(ch)
                return (g + delta) & 0xFFFF
    raise SystemExit("no glyph for " + ch)


for g in {gid("X"), gid("x")}:
    at, size = glyf + off(g), off(g + 1) - off(g)
    x0, y0, x1, y1 = struct.unpack_from(">4h", d, at + 2)
    cx, cy, w = (x0 + x1) // 2, (y0 + y1) // 2, round((x1 - x0) * 0.33)
    gx, gy = round(w * 0.62), round((y1 - y0) * 0.17)
    # Clockwise, starting bottom left.
    pts = [(x0, y0), (cx - gx, cy), (x0, y1), (x0 + w, y1), (cx, cy + gy), (x1 - w, y1), (x1, y1), (cx + gx, cy), (x1, y0), (x1 - w, y0), (cx, cy - gy), (x0 + w, y0)]
    out = struct.pack(">5h", 1, x0, y0, x1, y1) + struct.pack(">HH", len(pts) - 1, 0) + bytes([0x09, len(pts) - 1])
    for axis in (0, 1):
        last = 0
        for p in pts:
            out += struct.pack(">h", p[axis] - last)
            last = p[axis]
    assert len(out) <= size, (len(out), size)
    d[at:at + size] = out + bytes(size - len(out))


def checksum(o, n):
    b = bytes(d[o:o + n]) + bytes(-n % 4)
    return sum(struct.unpack(">%dI" % (len(b) // 4), b)) & 0xFFFFFFFF


rec, o, n = tables["glyf"]
struct.pack_into(">I", d, rec + 4, checksum(o, n))
adj = tables["head"][1] + 8
struct.pack_into(">I", d, adj, 0)
struct.pack_into(">I", d, adj, (0xB1B0AFBA - checksum(0, len(d))) & 0xFFFFFFFF)
open(path, "wb").write(d)
print("ok")
