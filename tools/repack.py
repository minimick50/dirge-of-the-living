"""Losslessly repacks Godot's compressed resources. The engine writes them in 4 KB pieces; one long zstd stream is far smaller."""
import sys, struct, glob, os, zstandard
def unpack(b):
    if b[:4] != b"RSCC": return b
    mode, bs, tot = struct.unpack("<III", b[4:16]); assert mode == 2, mode
    n = tot // bs + 1; sz = struct.unpack("<%dI" % n, b[16:16 + 4 * n]); o = 16 + 4 * n; out = []; d = zstandard.ZstdDecompressor()
    for i, s in enumerate(sz):
        want = bs if i < n - 1 else tot % bs
        out.append(d.decompress(b[o:o + s], max_output_size=max(want, 1)) if s else b""); o += s
    r = b"".join(out)[:tot]; assert len(r) == tot, (len(r), tot); return r
def pack(raw, block=None):
    bs = block or len(raw) + 1; c = zstandard.ZstdCompressor(level=22); n = len(raw) // bs + 1; bl = [c.compress(raw[i * bs:(i + 1) * bs]) for i in range(n)]
    return b"RSCC" + struct.pack("<III", 2, bs, len(raw)) + struct.pack("<%dI" % n, *map(len, bl)) + b"".join(bl) + b"RSCC"
if __name__ == "__main__":
    a = z = 0
    for d in sys.argv[1:]:
        for p in glob.glob(d):
            b = open(p, "rb").read()
            if b[:4] not in (b"RSCC", b"RSRC"): continue
            r = pack(unpack(b)); a += len(b)
            if len(r) < len(b): open(p, "wb").write(r); z += len(r)
            else: z += len(b)
    print("repacked %.2f MB -> %.2f MB" % (a / 1e6, z / 1e6))
