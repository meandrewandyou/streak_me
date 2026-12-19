"""A low-poly portrait of a medieval lady, painted over eight days.

Run from the repository root:

    python3 design/screenshots/painting.py

It writes build/screenshots/painting/day_0.jpg (a charcoal sketch on bare
canvas) to day_7.jpg (the finished portrait). The README screenshots use them
as check-in photos. The style follows the app icon (design/app_icon): flat
triangles, each shaded a little lighter or darker than its neighbours.

Needs numpy and Pillow.
"""
import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', '..', 'build', 'screenshots', 'painting')
SIZE = 1024
SS = 2  # supersampling for smooth edges
DAYS = 8


# ---------- colors ----------
def rgb(h):
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def mix(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def shade(c, amount):
    return mix(c, (255, 255, 255), amount) if amount >= 0 else mix(c, (0, 0, 0), -amount)


# ---------- shapes ----------
def ellipse(cx, cy, rx, ry, n=28, start=0.0):
    return [(cx + rx * math.cos(start + 2 * math.pi * k / n),
             cy + ry * math.sin(start + 2 * math.pi * k / n)) for k in range(n)]


def face_outline():
    """An oval that narrows to a soft chin."""
    pts = []
    for k in range(32):
        a = 2 * math.pi * k / 32
        x, y = math.cos(a), math.sin(a)
        rx = 104 if y < 0 else 104 - 26 * y ** 2
        pts.append((506 + rx * x, 452 + (128 if y < 0 else 150) * y))
    return pts


def inside(p, poly):
    x, y = p
    hit = False
    j = len(poly) - 1
    for i in range(len(poly)):
        xi, yi = poly[i]
        xj, yj = poly[j]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
            hit = not hit
        j = i
    return hit


FACE = face_outline()
REGIONS = [  # back to front: name, polygon, base color
    ('background', [(0, 0), (SIZE, 0), (SIZE, SIZE), (0, SIZE)], rgb('#1E3A33')),
    ('veil', [(790, 40), (828, 96), (806, 230), (744, 380), (704, 520), (694, 640), (744, 732),
              (612, 700), (600, 560), (606, 420), (650, 330)], rgb('#E9E4D8')),
    ('dress', [(120, 1024), (160, 860), (250, 742), (420, 664), (452, 760), (506, 806), (562, 760),
               (596, 664), (760, 742), (850, 860), (900, 1024)], rgb('#7E1F2E')),
    ('chest', [(420, 664), (596, 664), (562, 760), (506, 806), (452, 760)], rgb('#EAC3A4')),
    ('neck', [(456, 560), (556, 560), (566, 690), (446, 690)], rgb('#E2B796')),
    ('face', FACE, rgb('#F0CDB0')),
    ('hennin', [(398, 352), (420, 318), (612, 300), (640, 326), (800, 40), (776, 30)], rgb('#27396E')),
    ('band', [(392, 356), (414, 318), (616, 296), (646, 330), (634, 356), (420, 378)], rgb('#C99A3B')),
]
REGION = {name: (poly, color) for name, poly, color in REGIONS}

# Which day each part is painted on, and how much of it: (day, fraction).
SCHEDULE = {
    'background': [(1, .45), (2, 1)],
    'dress': [(2, .4), (3, 1)],
    'hennin': [(3, .6), (4, 1)],
    'veil': [(4, 1)],
    'band': [(4, 1)],
    'neck': [(4, 1)],
    'chest': [(4, 1)],
    'face': [(4, 1)],
}


def painted_fraction(name, day):
    done = 0.0
    for at, fraction in SCHEDULE[name]:
        if day >= at:
            done = fraction
    return done


# ---------- triangulation ----------
def delaunay(points):
    """Bowyer-Watson. Returns triangles as index triples."""
    pts = list(points)
    big = SIZE * 10
    pts += [(-big, -big), (big * 2, -big), (SIZE / 2, big * 2)]
    n = len(pts) - 3
    tris = [(n, n + 1, n + 2)]

    def circle(t):
        (ax, ay), (bx, by), (cx, cy) = pts[t[0]], pts[t[1]], pts[t[2]]
        d = 2 * (ax * (by - cy) + bx * (cy - ay) + cx * (ay - by))
        ux = ((ax * ax + ay * ay) * (by - cy) + (bx * bx + by * by) * (cy - ay)
              + (cx * cx + cy * cy) * (ay - by)) / d
        uy = ((ax * ax + ay * ay) * (cx - bx) + (bx * bx + by * by) * (ax - cx)
              + (cx * cx + cy * cy) * (bx - ax)) / d
        return ux, uy, (ax - ux) ** 2 + (ay - uy) ** 2

    circles = {tris[0]: circle(tris[0])}
    for i in range(n):
        px, py = pts[i]
        bad = [t for t in tris if (px - circles[t][0]) ** 2 + (py - circles[t][1]) ** 2 < circles[t][2]]
        edges = {}
        for t in bad:
            for e in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0])):
                key = tuple(sorted(e))
                edges[key] = edges.get(key, 0) + 1
        bad_set = set(bad)
        tris = [t for t in tris if t not in bad_set]
        for t in bad:
            del circles[t]
        for (a, b), count in edges.items():
            if count == 1:
                t = (a, b, i)
                tris.append(t)
                circles[t] = circle(t)
    return [t for t in tris if max(t) < n], pts[:n]


def sample_points(rnd):
    pts = []
    for _, poly, _ in REGIONS[1:]:
        for k in range(len(poly)):
            a, b = poly[k], poly[(k + 1) % len(poly)]
            steps = max(1, int(math.dist(a, b) / 26))
            for s in range(steps):
                t = s / steps
                pts.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    step = 52
    for y in range(0, SIZE + 1, step):
        for x in range(0, SIZE + 1, step):
            edge = x in (0, SIZE) or y in (0, SIZE)
            jx = 0 if x in (0, SIZE) else rnd.uniform(-.3, .3) * step
            jy = 0 if y in (0, SIZE) else rnd.uniform(-.3, .3) * step
            if edge or not any(inside((x, y), poly) for _, poly, _ in REGIONS[2:]):
                pts.append((x + jx, y + jy))
    for _ in range(420):  # finer facets inside the figure
        x, y = rnd.uniform(150, 880), rnd.uniform(40, 1024)
        if any(inside((x, y), poly) for _, poly, _ in REGIONS[2:]):
            pts.append((x, y))
    # Keep points apart so no facet is a sliver.
    kept = []
    for p in pts:
        if all(math.dist(p, q) > 14 for q in kept[-400:]):
            kept.append(p)
    # The canvas edge, always, so the mesh covers the whole picture.
    for k in range(0, SIZE + 1, step):
        kept += [(k, 0), (k, SIZE), (0, k), (SIZE, k)]
    kept += [(SIZE, 0), (0, SIZE), (SIZE, SIZE)]
    return list(dict.fromkeys(kept))


def region_of(p):
    for name, poly, _ in reversed(REGIONS):
        if inside(p, poly):
            return name
    return 'background'


def facet_color(name, c, rnd):
    x, y = c
    base = REGION[name][1]
    j = rnd.uniform(-.05, .05)
    if name == 'background':
        vignette = math.dist((x, y), (420, 420)) / 700
        return shade(mix(base, rgb('#0C1714'), min(1, vignette)), j)
    if name == 'face':
        light = .12 - .26 * (x - 450) / 160 - .10 * max(0, (y - 520) / 100)
        return shade(base, max(-.3, min(.2, light)) + j)
    if name in ('neck', 'chest'):
        under = -.25 if name == 'neck' and y < 610 else 0
        return shade(base, .06 - .2 * (x - 470) / 140 + under + j)
    if name == 'dress':
        fold = .08 * math.sin(x / 38) - .12 * (x - 420) / 400
        return shade(base, fold + j * 1.5)
    if name == 'hennin':
        return shade(base, .12 - .25 * (x - 520) / 280 + j)
    if name == 'veil':
        fold = .06 * math.sin((x + y * .4) / 22)
        return shade(base, .02 - .2 * (x - 640) / 180 + fold + j)
    return shade(base, j * 1.5)


# ---------- details painted last ----------
def poly_px(poly):
    return [(x * SS, y * SS) for x, y in poly]


def eye(cx, cy):
    return ([(cx - 22, cy), (cx - 6, cy - 9), (cx + 14, cy - 7), (cx + 24, cy + 1), (cx + 4, cy + 6),
             (cx - 14, cy + 5)],
            ellipse(cx + 1, cy - 1, 8, 7, 10))


def details(day):
    """Polygons with colors, in the order they are painted."""
    out = []
    if day >= 5:
        for cx in (462, 548):
            white, iris = eye(cx, 438)
            out += [(white, rgb('#F4EEE6')), (iris, rgb('#4A3224'))]
            out.append((ellipse(cx + 1, 437, 3, 3, 8), rgb('#120B08')))
            out.append(([(cx - 24, 431), (cx - 4, 422), (cx + 18, 424), (cx + 26, 432), (cx + 14, 429),
                         (cx - 4, 427)], rgb('#9C6A52')))  # upper lid
            out.append(([(cx - 22, 412), (cx, 404), (cx + 24, 408), (cx + 22, 411), (cx, 408),
                         (cx - 20, 415)], rgb('#B98A6A')))  # faint brow
    if day >= 6:
        out += [
            ([(508, 444), (532, 500), (520, 512), (504, 506)], rgb('#D3A486')),  # nose shadow
            ([(498, 510), (522, 512), (516, 518), (500, 518)], rgb('#B88468')),  # nostril line
            ([(478, 545), (500, 538), (508, 541), (516, 538), (538, 545), (508, 550)], rgb('#B34A4E')),
            ([(478, 545), (538, 545), (522, 558), (494, 558)], rgb('#C9605E')),
            (ellipse(452, 500, 26, 16, 12), rgb('#EDB7A0')),  # cheek
            (ellipse(560, 500, 20, 13, 12), rgb('#E2AA92')),
        ]
    if day >= 7:
        trim = [(420, 664), (452, 760), (506, 806), (562, 760), (596, 664)]
        for a, b in zip(trim, trim[1:]):
            dx, dy = b[0] - a[0], b[1] - a[1]
            ln = math.hypot(dx, dy)
            nx, ny = -dy / ln * 10, dx / ln * 10
            out.append(([a, b, (b[0] + nx, b[1] + ny), (a[0] + nx, a[1] + ny)], rgb('#D8AE4E')))
        chain = [(452, 690), (472, 718), (506, 732), (540, 718), (560, 690)]
        for a, b in zip(chain, chain[1:]):
            out.append(([a, b, (b[0], b[1] + 4), (a[0], a[1] + 4)], rgb('#E4C066')))
        out += [
            ([(506, 728), (522, 746), (506, 772), (490, 746)], rgb('#D8AE4E')),
            ([(506, 738), (515, 748), (506, 762), (497, 748)], rgb('#A3192B')),
            ([(506, 740), (511, 746), (506, 750)], rgb('#F27A86')),
        ]
        for k in range(7):  # pearls on the band
            out.append((ellipse(430 + k * 31, 342 - k * 4, 6, 6, 8), rgb('#F5EEDC')))
    return out


# ---------- canvas and sketch ----------
def canvas(rnd):
    weave = np.full((SIZE * SS, SIZE * SS, 3), rgb('#EDE3CF'), dtype=np.float32)
    noise = np.random.default_rng(3).normal(0, 4, (SIZE * SS, SIZE * SS, 1))
    rows = (np.sin(np.arange(SIZE * SS) / 2.2) * 2.5)[:, None, None]
    cols = (np.sin(np.arange(SIZE * SS) / 2.6) * 2.5)[None, :, None]
    img = np.clip(weave + noise + rows + cols, 0, 255).astype(np.uint8)
    return Image.fromarray(img).convert('RGBA')


def sketch(rnd):
    layer = Image.new('RGBA', (SIZE * SS, SIZE * SS), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    shapes = [poly for name, poly, _ in REGIONS[1:]]
    shapes += [eye(462, 438)[0], eye(548, 438)[0],
               [(478, 545), (508, 540), (538, 545), (508, 556)],
               [(506, 450), (522, 502), (500, 508)]]
    for poly in shapes:
        for stroke in range(2):
            pts = [(x + rnd.uniform(-3, 3), y + rnd.uniform(-3, 3)) for x, y in poly]
            alpha = rnd.randint(90, 150)
            draw.line(poly_px(pts + pts[:1]), fill=(58, 50, 44, alpha), width=3 * SS, joint='curve')
    # construction lines: the face's center line and eye line
    draw.line(poly_px([(506, 330), (512, 600)]), fill=(58, 50, 44, 60), width=2 * SS)
    draw.line(poly_px([(410, 436), (610, 440)]), fill=(58, 50, 44, 60), width=2 * SS)
    return layer.filter(ImageFilter.GaussianBlur(0.8 * SS))


# ---------- render ----------
def main():
    os.makedirs(OUT, exist_ok=True)
    rnd = random.Random(19)
    points = sample_points(rnd)
    tris, pts = delaunay(points)
    facets = []
    for t in tris:
        corners = [pts[i] for i in t]
        c = (sum(p[0] for p in corners) / 3, sum(p[1] for p in corners) / 3)
        name = region_of(c)
        facets.append((corners, name, facet_color(name, c, rnd), c))
    # The order each part is painted in: background from the top left, the
    # rest from the top down, with a little scatter so edges look brushed.
    order = {id(f): (f[3][0] + f[3][1] if f[1] == 'background' else f[3][1]) + rnd.uniform(-25, 25)
             for f in facets}
    by_region = {}
    for f in facets:
        by_region.setdefault(f[1], []).append(f)
    for name in by_region:
        by_region[name].sort(key=lambda f: order[id(f)])

    base = canvas(rnd)
    lines = sketch(random.Random(5))
    for day in range(DAYS):
        img = base.copy()
        img.alpha_composite(lines)
        draw = ImageDraw.Draw(img)
        for name, poly, _ in REGIONS:
            painted = by_region.get(name, [])
            count = round(len(painted) * painted_fraction(name, day))
            for corners, _, color, _ in painted[:count]:
                draw.polygon(poly_px(corners), fill=color, outline=color)
        for poly, color in details(day):
            draw.polygon(poly_px(poly), fill=color, outline=color)
        small = img.convert('RGB').resize((SIZE, SIZE), Image.LANCZOS)
        small.save(os.path.join(OUT, f'day_{day}.jpg'), quality=86)
    print(f'Wrote {DAYS} stages to {os.path.relpath(OUT)}')


if __name__ == '__main__':
    main()
