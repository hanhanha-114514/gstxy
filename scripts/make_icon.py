#!/usr/bin/env python3
"""Generate a simple 1024x1024 app icon (pure stdlib, no PIL needed).

Light frosted background, thin dark calendar outline. No gradients.
Only writes the file if it does not already exist, so a hand-made icon
committed to the repo is never overwritten.
"""
import os
import struct
import zlib

OUT = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "GuangShengTaiCampus", "Assets.xcassets", "AppIcon.appiconset", "icon-1024.png",
)
SIZE = 1024
BG = (244, 245, 247)
INK = (58, 62, 68)
ACCENT = (96, 120, 150)
LINE = (198, 203, 210)


def main():
    if os.path.exists(OUT):
        print("icon already exists, skip")
        return
    px = [[BG] * SIZE for _ in range(SIZE)]

    def rect(x0, y0, x1, y1, color):
        for y in range(max(0, y0), min(SIZE, y1)):
            row = px[y]
            for x in range(max(0, x0), min(SIZE, x1)):
                row[x] = color

    def frame(x0, y0, x1, y1, w, color):
        rect(x0, y0, x1, y0 + w, color)
        rect(x0, y1 - w, x1, y1, color)
        rect(x0, y0, x0 + w, y1, color)
        rect(x1 - w, y0, x1, y1, color)

    # Calendar body
    frame(212, 262, 812, 812, 18, INK)
    # Calendar header band
    rect(212, 262, 812, 400, ACCENT)
    # Binder rings
    rect(330, 196, 366, 330, INK)
    rect(658, 196, 694, 330, INK)
    # Grid lines
    for i in range(1, 4):
        y = 400 + i * 103
        rect(230, y, 794, y + 6, LINE)
    for i in range(1, 4):
        x = 212 + i * 150
        rect(x, 418, x + 6, 794, LINE)
    # One highlighted day cell
    rect(368, 509, 506, 600, (214, 224, 236))

    raw = b"".join(
        b"\x00" + b"".join(struct.pack("BBB", *p) for p in row) for row in px
    )

    def chunk(tag, data):
        c = struct.pack(">I", len(data)) + tag + data
        return c + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    png = (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 2, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(raw, 9))
        + chunk(b"IEND", b"")
    )
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "wb") as f:
        f.write(png)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
