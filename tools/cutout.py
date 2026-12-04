"""Remove the plain background from the picture assets and save them as transparent PNGs.

    python tools/cutout.py

Reads assets/source/*.jpg, writes assets/images/<name>.png (trimmed, max 256 px).
The background is found by flood-filling from the image border, so white areas *inside*
a drawing (a speech bubble, a bag pocket) stay solid. Edge pixels get partial transparency
so there is no white halo.
"""
import pathlib
from collections import deque

from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent
# source file -> (output name, colour tolerance, pixel art?)
JOBS = {
    'bag2': ('backpack', 40, False),
    'books': ('books', 40, False),
    'chat': ('chat', 40, True),
    'questionmark': ('question', 40, False),
    'target2': ('target', 40, False),
    'bio': ('cover_bio', 40, False),
    'history': ('cover_history', 34, False),
    'civics': ('cover_civics', 40, False),
}


def dist(a, b):
    return max(abs(a[0] - b[0]), abs(a[1] - b[1]), abs(a[2] - b[2]))


def cutout(src: pathlib.Path, tol: int, pixel_art: bool) -> Image.Image:
    im = Image.open(src).convert('RGB')
    if not pixel_art and max(im.size) > 700:  # work at a sensible size
        im.thumbnail((700, 700), Image.LANCZOS)
    w, h = im.size
    px = im.load()
    # Background colour: median of the border pixels.
    border = [px[x, 0] for x in range(w)] + [px[x, h - 1] for x in range(w)] + \
             [px[0, y] for y in range(h)] + [px[w - 1, y] for y in range(h)]
    bg = tuple(sorted(c[i] for c in border)[len(border) // 2] for i in range(3))

    bgmask = bytearray(w * h)  # 1 = background
    q = deque((x, y) for x in range(w) for y in (0, h - 1)) + deque((x, y) for y in range(h) for x in (0, w - 1))
    while q:
        x, y = q.popleft()
        i = y * w + x
        if bgmask[i] or dist(px[x, y], bg) > tol:
            continue
        bgmask[i] = 1
        if x > 0: q.append((x - 1, y))
        if x < w - 1: q.append((x + 1, y))
        if y > 0: q.append((x, y - 1))
        if y < h - 1: q.append((x, y + 1))

    out = Image.new('RGBA', (w, h))
    op = out.load()
    for y in range(h):
        for x in range(w):
            r, g, b = px[x, y]
            if bgmask[y * w + x]:
                op[x, y] = (r, g, b, 0)
                continue
            a = 255
            if not pixel_art:
                # Soften pixels that touch the background and are close to its colour.
                touches = any(0 <= x + dx < w and 0 <= y + dy < h and bgmask[(y + dy) * w + x + dx]
                              for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
                if touches:
                    d = dist((r, g, b), bg)
                    a = max(0, min(255, int(255 * (d - tol / 2) / (tol * 2))))
            op[x, y] = (r, g, b, a)

    box = out.getbbox()
    if box:
        out = out.crop(box)
    # Square canvas so every icon sits the same way in its slot.
    side = max(out.size)
    sq = Image.new('RGBA', (side, side))
    sq.paste(out, ((side - out.width) // 2, (side - out.height) // 2))
    if side > 256:
        sq = sq.resize((256, 256), Image.NEAREST if pixel_art else Image.LANCZOS)
    return sq


def main():
    (ROOT / 'assets/images').mkdir(exist_ok=True)
    for name, (out, tol, pixel_art) in JOBS.items():
        img = cutout(ROOT / f'assets/source/{name}.jpg', tol, pixel_art)
        img.save(ROOT / f'assets/images/{out}.png', optimize=True)
        print(f'{name}.jpg -> assets/images/{out}.png {img.size}')


if __name__ == '__main__':
    main()
