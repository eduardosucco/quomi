"""Gera assets/quomi.ico e assets/quomi.png a partir da geometria do logo (sem dependências)."""
import struct
import sys
import zlib
from pathlib import Path

GRID = 256
BACKGROUND = (13, 15, 18)
TRACK, ORANGE, LIME = (42, 39, 48), (255, 106, 0), (217, 240, 140)
STROKES = [
    ((72, 80), (152, 80), ORANGE),
    ((72, 128), (136, 128), LIME),
    ((72, 176), (96, 176), LIME),
    ((72, 80), (184, 80), TRACK),
    ((72, 128), (184, 128), TRACK),
    ((72, 176), (184, 176), TRACK),
]
HALF_STROKE, CORNER = 16, 56

def inside_tile(x, y):
    cx = min(max(x, CORNER), GRID - CORNER)
    cy = min(max(y, CORNER), GRID - CORNER)
    return (x - cx) ** 2 + (y - cy) ** 2 <= CORNER ** 2


def inside_stroke(x, y, start, end):
    dx, dy = end[0] - start[0], end[1] - start[1]
    t = min(max(((x - start[0]) * dx + (y - start[1]) * dy) / (dx * dx + dy * dy), 0), 1)
    return (x - start[0] - t * dx) ** 2 + (y - start[1] - t * dy) ** 2 <= HALF_STROKE ** 2


def color_at(x, y):
    if not inside_tile(x, y):
        return None
    return next((rgb for start, end, rgb in STROKES if inside_stroke(x, y, start, end)), BACKGROUND)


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
    (out_dir / "quomi.ico").write_bytes(ico(images))
    (out_dir / "quomi.png").write_bytes(images[-1][1])
    print(f"Ícones gerados em {out_dir}")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
