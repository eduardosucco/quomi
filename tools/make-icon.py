"""Gera assets/kota.ico e assets/kota.png a partir da geometria do logo (sem dependências)."""
import struct
import sys
import zlib
from pathlib import Path

GRID = 256
BACKGROUND = (13, 15, 18)
TRACK = (42, 39, 48)
BARS = [
    (64, 112, (255, 106, 0)),
    (112, 96, (217, 240, 140)),
    (160, 56, (217, 240, 140)),
]
BAR_X, BAR_HEIGHT, TRACK_WIDTH, CORNER = 56, 32, 144, 56


def inside_rounded(x, y, left, top, width, height, radius):
    cx = min(max(x, left + radius), left + width - radius)
    cy = min(max(y, top + radius), top + height - radius)
    return (x - cx) ** 2 + (y - cy) ** 2 <= radius ** 2


def color_at(x, y):
    if not inside_rounded(x, y, 0, 0, GRID, GRID, CORNER):
        return None
    for top, fill, rgb in BARS:
        if inside_rounded(x, y, BAR_X, top, fill, BAR_HEIGHT, BAR_HEIGHT / 2):
            return rgb
        if inside_rounded(x, y, BAR_X, top, TRACK_WIDTH, BAR_HEIGHT, BAR_HEIGHT / 2):
            return TRACK
    return BACKGROUND


def render(size, samples=4):
    scale = GRID / size
    rows = []
    for py in range(size):
        row = bytearray([0])
        for px in range(size):
            total, alpha = [0, 0, 0], 0
            for sy in range(samples):
                for sx in range(samples):
                    rgb = color_at((px + (sx + 0.5) / samples) * scale, (py + (sy + 0.5) / samples) * scale)
                    if rgb:
                        alpha += 1
                        total = [t + c for t, c in zip(total, rgb)]
            row += bytes([t // alpha for t in total] if alpha else [0, 0, 0])
            row.append(255 * alpha // samples ** 2)
        rows.append(bytes(row))
    return png(size, b"".join(rows))


def png(size, raw):
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    header = struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")


def ico(images):
    offset = 6 + 16 * len(images)
    entries, payload = b"", b""
    for size, data in images:
        entries += struct.pack("<BBBBHHII", size % 256, size % 256, 0, 0, 1, 32, len(data), offset + len(payload))
        payload += data
    return struct.pack("<HHH", 0, 1, len(images)) + entries + payload


def main(out_dir):
    images = [(size, render(size)) for size in (16, 32, 48, 256)]
    (out_dir / "kota.ico").write_bytes(ico(images))
    (out_dir / "kota.png").write_bytes(images[-1][1])
    print(f"Ícones gerados em {out_dir}")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
