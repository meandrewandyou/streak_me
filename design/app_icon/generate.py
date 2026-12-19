"""Low-poly app icon: a tall watering can pouring on a three-leaf sprout.

Run from the repository root:

    python3 design/app_icon/generate.py

It writes the three palette options as SVGs and a preview page next to this
file, and the main option (night glass, from the app's dark theme) as the
Android adaptive icon layers in android/app/src/main/res/drawable, and its
parts as Dart for the greeting animation in lib/greeting/icon_art.dart. The
legacy mipmap PNGs are rendered from option_1_night_glass.svg by
render_legacy_png.sh.

Every shape is a flat polygon, so one list of shapes feeds both formats.
"""
import math
import os
import random
import subprocess

HERE = os.path.dirname(os.path.abspath(__file__))
RES = os.path.join(HERE, '..', '..', 'android', 'app', 'src', 'main', 'res')
MAIN = 'option_1_night_glass'

# An adaptive icon layer is 108dp, of which the middle 72dp is visible. The
# 1024 icon tile is that visible part, so a layer spans 1536 units.
LAYER = 1536
INSET = (LAYER - 1024) / 2


# ---------- color helpers ----------
def rgb(h):
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def hexc(c):
    return '#%02X%02X%02X' % tuple(max(0, min(255, round(v))) for v in c)


def mix(a, b, t):
    a, b = rgb(a), rgb(b)
    return hexc(tuple(a[i] + (b[i] - a[i]) * t for i in range(3)))


def shade(c, amount):
    """amount > 0 lightens toward white, < 0 darkens toward black."""
    return mix(c, '#FFFFFF', amount) if amount >= 0 else mix(c, '#000000', -amount)


def lerp(p, q, t):
    return (p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t)


# ---------- shapes: (points, fill, opacity) ----------
def poly(points, fill, opacity=1.0):
    return [(list(points), fill, opacity)]


def matrix_mul(m, n):
    a, b, c, d, e, f = m
    g, h, i, j, k, l = n
    return (a * g + c * h, b * g + d * h, a * i + c * j, b * i + d * j,
            a * k + c * l + e, b * k + d * l + f)


def translate(x, y):
    return (1, 0, 0, 1, x, y)


def scale(s):
    return (s, 0, 0, s, 0, 0)


def rotate(deg, cx, cy):
    r = math.radians(deg)
    m = (math.cos(r), math.sin(r), -math.sin(r), math.cos(r), 0, 0)
    return matrix_mul(translate(cx, cy), matrix_mul(m, translate(-cx, -cy)))


def chain(*ms):
    """Like an SVG transform list: the first is outermost."""
    out = (1, 0, 0, 1, 0, 0)
    for m in ms:
        out = matrix_mul(out, m)
    return out


def apply(m, shapes):
    a, b, c, d, e, f = m
    return [([(a * x + c * y + e, b * x + d * y + f) for x, y in pts], fill, op)
            for pts, fill, op in shapes]


# ---------- background ----------
def background(color_at, seed, lo=-INSET, hi=1024 + INSET, n=10):
    """A jittered triangle mesh over [lo, hi]; color_at takes tile fractions."""
    rnd = random.Random(seed)
    step = (hi - lo) / n
    grid = []
    for j in range(n + 1):
        row = []
        for i in range(n + 1):
            x, y = lo + i * step, lo + j * step
            if 0 < i < n:
                x += rnd.uniform(-.32, .32) * step
            if 0 < j < n:
                y += rnd.uniform(-.32, .32) * step
            row.append((x, y))
        grid.append(row)
    out = []
    for j in range(n):
        for i in range(n):
            a, b = grid[j][i], grid[j][i + 1]
            c, d = grid[j + 1][i], grid[j + 1][i + 1]
            tris = [(a, b, d), (a, d, c)] if (i + j) % 2 else [(a, b, c), (b, d, c)]
            for t in tris:
                cx = sum(p[0] for p in t) / 3 / 1024
                cy = sum(p[1] for p in t) / 3 / 1024
                out += poly(t, shade(color_at(cx, cy), rnd.uniform(-.05, .05)))
    return out


# ---------- scene ----------
def soil(c, seed):
    rnd = random.Random(seed)
    n = 8
    top, bottom = [], []
    for k in range(n + 1):
        t = k / n
        x = 196 + 632 * t
        y = 808 - 104 * math.sin(math.pi * t) ** 0.8
        if 0 < k < n:
            y += rnd.uniform(-6, 6)
        top.append((x, y))
        bottom.append((x, 834 + 10 * math.sin(math.pi * t)))
    out = []
    for k in range(n):
        light = .10 - .22 * (k / n)
        out += poly([top[k], top[k + 1], bottom[k]], shade(c, light + rnd.uniform(-.03, .03)))
        out += poly([top[k + 1], bottom[k + 1], bottom[k]], shade(c, light - .08))
    return out


STEM = [(420, 760), (418, 690), (423, 620), (420, 548)]


def stem(c):
    pts = STEM
    out = []
    for k in range(len(pts) - 1):
        (x0, y0), (x1, y1) = pts[k], pts[k + 1]
        w0, w1 = 17 - k * 2, 15 - k * 2
        out += poly([(x0 - w0, y0), (x1 - w1, y1), (x1, y1), (x0, y0)], shade(c, .12))
        out += poly([(x0, y0), (x1, y1), (x1 + w1, y1), (x0 + w0, y0)], shade(c, -.12))
    return out


def leaf(base, tip, width, c, flip=False):
    """A faceted leaf split along its midrib; the upper half catches light."""
    dx, dy = tip[0] - base[0], tip[1] - base[1]
    length = math.hypot(dx, dy)
    nx, ny = -dy / length, dx / length
    if flip:
        nx, ny = -nx, -ny

    def side(t, w):
        m = lerp(base, tip, t)
        return (m[0] + nx * w, m[1] + ny * w)

    m1, m2 = lerp(base, tip, .38), lerp(base, tip, .72)
    a1, a2 = side(.38, width), side(.72, width * .78)
    b1, b2 = side(.38, -width * .82), side(.72, -width * .6)
    up, down = (.22, .08) if not flip else (.08, .22)
    return (poly([base, a1, m1], shade(c, up))
            + poly([a1, m2, m1], shade(c, up - .08))
            + poly([a1, a2, m2], shade(c, up + .04))
            + poly([a2, tip, m2], shade(c, up - .04))
            + poly([base, m1, b1], shade(c, -down))
            + poly([m1, m2, b1], shade(c, -down + .06))
            + poly([b1, m2, b2], shade(c, -down - .04))
            + poly([m2, tip, b2], shade(c, -down + .02)))


def drop(cx, cy, s, c, opacity=1.0):
    top, right = (cx, cy - s), (cx + .58 * s, cy + .28 * s)
    bottom, left = (cx, cy + .82 * s), (cx - .58 * s, cy + .28 * s)
    mid = (cx - .08 * s, cy + .22 * s)
    return (poly([top, mid, left], shade(c, .25), opacity)
            + poly([top, right, mid], shade(c, .02), opacity)
            + poly([left, mid, bottom], shade(c, -.04), opacity)
            + poly([mid, right, bottom], shade(c, -.18), opacity))


def band(outer, inner, c, light=.1):
    out = []
    for k in range(len(outer) - 1):
        f = shade(c, light if k % 2 == 0 else -light)
        out += poly([outer[k], outer[k + 1], inner[k + 1], inner[k]], f)
    return out


def can(c, dark, band_color):
    """Upright, tall can; the caller tips it to pour."""
    out = []
    out += band(  # back handle
        [(786, 214), (850, 222), (884, 276), (884, 352), (850, 404), (786, 412)],
        [(786, 244), (836, 250), (856, 286), (856, 342), (836, 376), (786, 382)],
        dark, .08)
    # spout, behind the body
    base_c, tip_c = (622, 372), (466, 238)
    dx, dy = tip_c[0] - base_c[0], tip_c[1] - base_c[1]
    ln = math.hypot(dx, dy)
    nx, ny = -dy / ln, dx / ln
    bw, tw = 26, 11
    b_up, b_dn = (base_c[0] + nx * bw, base_c[1] + ny * bw), (base_c[0] - nx * bw, base_c[1] - ny * bw)
    t_up, t_dn = (tip_c[0] + nx * tw, tip_c[1] + ny * tw), (tip_c[0] - nx * tw, tip_c[1] - ny * tw)
    out += poly([b_up, t_up, tip_c, base_c], shade(c, -.06))
    out += poly([base_c, tip_c, t_dn, b_dn], shade(c, .14))
    # rose head
    ux, uy = dx / ln, dy / ln
    r0 = (tip_c[0] - ux * 4, tip_c[1] - uy * 4)
    r1 = (tip_c[0] + ux * 26, tip_c[1] + uy * 26)
    rw0, rw1 = 18, 40
    out += poly([(r0[0] + nx * rw0, r0[1] + ny * rw0), (r1[0] + nx * rw1, r1[1] + ny * rw1), r1, r0],
                shade(dark, .1))
    out += poly([r0, r1, (r1[0] - nx * rw1, r1[1] - ny * rw1), (r0[0] - nx * rw0, r0[1] - ny * rw0)],
                shade(dark, -.12))
    # body: tall, slightly narrower at the top, shaded like a cylinder
    top_l, top_r, bot_l, bot_r = (632, 176), (772, 176), (604, 436), (800, 436)
    strips = [.24, .12, .02, -.08, -.18]
    for k, light in enumerate(strips):
        t0, t1 = k / len(strips), (k + 1) / len(strips)
        a, b = lerp(top_l, top_r, t0), lerp(top_l, top_r, t1)
        d, e = lerp(bot_l, bot_r, t0), lerp(bot_l, bot_r, t1)
        out += poly([a, b, d], shade(c, light))
        out += poly([b, e, d], shade(c, light - .05))
    # stripe across the body
    sl0, sr0 = lerp(top_l, bot_l, .2), lerp(top_r, bot_r, .2)
    sl1, sr1 = lerp(top_l, bot_l, .28), lerp(top_r, bot_r, .28)
    for k in range(len(strips)):
        t0, t1 = k / len(strips), (k + 1) / len(strips)
        out += poly([lerp(sl0, sr0, t0), lerp(sl0, sr0, t1), lerp(sl1, sr1, t1), lerp(sl1, sr1, t0)],
                    shade(band_color, strips[k] * .6))
    # rim and lid
    out += poly([(624, 176), (780, 176), (768, 158), (636, 158)], shade(dark, .14))
    out += poly([(658, 158), (746, 158), (734, 146), (670, 146)], shade(c, .3))
    out += band(  # top handle
        [(650, 150), (664, 100), (702, 80), (740, 100), (754, 150)],
        [(676, 150), (686, 116), (702, 106), (718, 116), (728, 150)],
        dark, .1)
    return out


# Where the parts sit. The greeting animation in the app reads these too
# (lib/greeting/icon_art.dart), so its last frame is this icon.
LEAVES = [  # (base, tip, width, palette key, flip)
    ((420, 650), (262, 572), 50, 'leaf', False),
    ((420, 612), (568, 556), 46, 'leaf', True),
    ((420, 556), (468, 462), 30, 'leaf2', True),
]
DROPS = [(422, 414, 21, 1.0), (452, 444, 17, .9), (408, 458, 14, .75)]  # cx, cy, size, opacity
CAN_SHIFT, CAN_ANGLE, CAN_PIVOT, CAN_SCALE = (-60, 40), -24, (700, 300), .76
ZOOM_AT, ZOOM, ZOOM_FROM = (512, 520), 1.3, (506, 506)


def can_matrix(angle=CAN_ANGLE, shift=CAN_SHIFT):
    px, py = CAN_PIVOT
    return chain(translate(*shift), rotate(angle, px, py),
                 translate(px, py), scale(CAN_SCALE), translate(-px, -py))


def zoom_matrix():
    return chain(translate(*ZOOM_AT), scale(ZOOM), translate(-ZOOM_FROM[0], -ZOOM_FROM[1]))


def leaf_shapes(p):
    return [leaf(base, tip, width, p[key], flip) for base, tip, width, key, flip in LEAVES]


def scene(p, seed):
    """The sprout, water and can in 1024 tile units, zoomed to fill the tile."""
    shapes = soil(p['soil'], seed + 1) + stem(p['stem'])
    for shape in leaf_shapes(p):
        shapes += shape
    for cx, cy, s, op in DROPS:
        shapes += drop(cx, cy, s, p['water'], op)
    shapes += apply(can_matrix(), can(p['can'], p['canDark'], p['canBand']))
    return apply(zoom_matrix(), shapes)


# ---------- palettes ----------
def night(x, y):
    g = max(0.0, 1 - math.hypot(x - .3, y - .25) / .7)
    v = max(0.0, 1 - math.hypot(x - .85, y - .82) / .62)
    return mix(mix('#0A0D12', '#116B54', g * .95), '#412F8C', v * .85)


def sun(cx, cy, r, c, seed):
    rnd = random.Random(seed)
    n = 9
    pts = [(cx + r * math.cos(2 * math.pi * k / n), cy + r * math.sin(2 * math.pi * k / n))
           for k in range(n)]
    out = []
    for k in range(n):
        out += poly([(cx, cy), pts[k], pts[(k + 1) % n]], shade(c, rnd.uniform(-.04, .06)))
    return out


OPTIONS = {
    'option_1_night_glass': dict(
        seed=11, bg=night, extra=[],
        palette=dict(soil='#26323F', stem='#4FE3A6', leaf='#4FE3A6', leaf2='#6FEDB9',
                     water='#5CB8FF', can='#E4E9F0', canDark='#98A2B3', canBand='#4FE3A6')),
    'option_2_app_green': dict(
        seed=23, bg=lambda x, y: mix('#7BEABC', '#1DB57D', min(1, max(0, (x + y) / 2))), extra=[],
        palette=dict(soil='#0B7A51', stem='#F4F7FA', leaf='#F4F7FA', leaf2='#FFFFFF',
                     water='#2F8CF0', can='#FF8C6F', canDark='#C2462A', canBand='#FFD6C2')),
    'option_3_sunrise': dict(
        seed=37, bg=lambda x, y: mix('#FFE8B8', '#FFC08A', min(1, max(0, y))),
        extra=sun(268, 280, 104, '#FFF4D6', 5),
        palette=dict(soil='#B85A33', stem='#5DAA2E', leaf='#7CC242', leaf2='#93D454',
                     water='#3FA9F5', can='#2D4E8A', canDark='#1C335E', canBand='#7FB6FF')),
}


# ---------- writers ----------
def path_data(pts):
    return 'M' + ' L'.join(f'{x:.1f},{y:.1f}' for x, y in pts) + ' Z'


def svg(shapes):
    rows = []
    for pts, fill, op in shapes:
        opacity = f' opacity="{op}"' if op < 1 else ''
        rows.append(f'<path d="{path_data(pts)}" fill="{fill}" stroke="{fill}" '
                    f'stroke-width="1.2" stroke-linejoin="round"{opacity}/>')
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">\n'
            + '\n'.join(rows) + '\n</svg>\n')


def vector(shapes, comment, color=None):
    rows = []
    for pts, fill, op in shapes:
        fill = color or fill
        alpha = f'\n        android:fillAlpha="{op}"' if op < 1 else ''
        rows.append(f'''    <path
        android:fillColor="{fill}"{alpha}
        android:strokeColor="{fill}"
        android:strokeWidth="1.2"
        android:strokeLineJoin="round"
        android:pathData="{path_data(pts)}" />''')
    return f'''<?xml version="1.0" encoding="utf-8"?>
<!-- {comment} Generated by design/app_icon/generate.py. -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp"
    android:height="108dp"
    android:viewportWidth="{LAYER}"
    android:viewportHeight="{LAYER}">
''' + '\n'.join(rows) + '\n</vector>\n'


def dart_list(shapes):
    rows = []
    for pts, fill, op in shapes:
        coords = ', '.join(f'{v:.1f}' for xy in pts for v in xy)
        color = '0xFF' + fill.lstrip('#')
        opacity = f', {op}' if op < 1 else ''
        rows.append(f'  IconPolygon([{coords}], {color}{opacity}),')
    return '[\n' + '\n'.join(rows) + '\n]'


def dart(opt):
    """The main icon's parts, unplaced, for the greeting animation."""
    p = opt['palette']
    leaves = ',\n'.join(f'  {dart_list(shape)}'.replace('\n', '\n  ') for shape in leaf_shapes(p))
    probe = (640, 260)
    placed = apply(chain(zoom_matrix(), can_matrix()), [([probe], '#000000', 1)])[0][0][0]
    return f'''// Generated by design/app_icon/generate.py. Do not edit.
// The launcher icon's parts, before they are placed, so the greeting can
// animate them into the icon. Units are the 1024 icon tile.
// ignore_for_file: lines_longer_than_80_chars

/// One flat polygon: x, y pairs, an ARGB color and an opacity.
class IconPolygon {{
  const IconPolygon(this.points, this.color, [this.opacity = 1]);

  final List<double> points;
  final int color;
  final double opacity;
}}

/// The night-glass mesh. It overflows the tile, which clips it.
const iconBackground = <IconPolygon>{dart_list(background(opt['bg'], opt['seed']))};

/// Soil, stem and leaves in scene units; [iconZoom] places them in the tile.
const iconSoil = <IconPolygon>{dart_list(soil(p['soil'], opt['seed'] + 1))};

const iconStem = <IconPolygon>{dart_list(stem(p['stem']))};

/// The stem grows up from here.
const iconStemFoot = ({STEM[0][0]:.1f}, {STEM[0][1]:.1f});

const iconLeaves = <List<IconPolygon>>[
{leaves},
];

/// Each leaf unfolds from its base.
const iconLeafBases = <(double, double)>[{', '.join(f'({b[0]:.1f}, {b[1]:.1f})' for b, *_ in LEAVES)}];

/// One water drop of size 1 at the origin.
const iconDrop = <IconPolygon>{dart_list(drop(0, 0, 1, p['water']))};

/// The icon's three drops: center x, center y, size, opacity.
const iconDrops = <(double, double, double, double)>[{', '.join(f'({x:.1f}, {y:.1f}, {s:.1f}, {o})' for x, y, s, o in DROPS)}];

/// The can, upright and unplaced.
const iconCan = <IconPolygon>{dart_list(can(p['can'], p['canDark'], p['canBand']))};

/// The can's pose in the icon: shift, tilt in degrees, pivot and scale.
const iconCanShift = ({CAN_SHIFT[0]:.1f}, {CAN_SHIFT[1]:.1f});
const iconCanAngle = {CAN_ANGLE:.1f};
const iconCanPivot = ({CAN_PIVOT[0]:.1f}, {CAN_PIVOT[1]:.1f});
const iconCanScale = {CAN_SCALE};

/// Scene units to tile units: move [iconZoomFrom] to [iconZoomAt], scaled.
const iconZoomAt = ({ZOOM_AT[0]:.1f}, {ZOOM_AT[1]:.1f});
const iconZoom = {ZOOM};
const iconZoomFrom = ({ZOOM_FROM[0]:.1f}, {ZOOM_FROM[1]:.1f});

/// A can point and where the icon draws it, to check the pose math.
const iconCanProbe = ({probe[0]:.1f}, {probe[1]:.1f});
const iconCanProbeInTile = ({placed[0]:.3f}, {placed[1]:.3f});
'''


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w') as f:
        f.write(text)


def main():
    for name, opt in OPTIONS.items():
        shapes = background(opt['bg'], opt['seed']) + opt['extra'] + scene(opt['palette'], opt['seed'])
        write(os.path.join(HERE, f'{name}.svg'), svg(shapes))

    cells = ''.join(
        f'<figure><img class="sq" src="{n}.svg"><img class="ci" src="{n}.svg"><img class="sm" src="{n}.svg">'
        f'<figcaption>{n}{" (app icon)" if n == MAIN else ""}</figcaption></figure>' for n in OPTIONS)
    write(os.path.join(HERE, 'preview.html'),
          '<!doctype html><style>body{margin:0;padding:24px;background:#d9dde4;font:14px -apple-system;'
          'display:flex;flex-direction:column;gap:20px}figure{margin:0;display:grid;'
          'grid-template-columns:200px 96px;gap:14px;align-items:center}.sq{width:200px;border-radius:44px;'
          'grid-row:span 2}.ci{width:96px;border-radius:50%}.sm{width:48px;border-radius:12px}'
          'figcaption{grid-column:span 2}</style>' + cells)

    main_opt = OPTIONS[MAIN]
    art = os.path.join(HERE, '..', '..', 'lib', 'greeting', 'icon_art.dart')
    write(art, dart(main_opt))
    subprocess.run(['dart', 'format', art], check=True, capture_output=True)
    shift = translate(INSET, INSET)
    foreground = apply(shift, scene(main_opt['palette'], main_opt['seed']))
    write(os.path.join(RES, 'drawable', 'ic_launcher_background.xml'),
          vector(apply(shift, background(main_opt['bg'], main_opt['seed'])),
                 'Launcher icon background: the night-glass mesh.'))
    write(os.path.join(RES, 'drawable', 'ic_launcher_foreground.xml'),
          vector(foreground, 'Launcher icon foreground: can, water and sprout.'))
    write(os.path.join(RES, 'drawable', 'ic_launcher_monochrome.xml'),
          vector(foreground, 'Themed-icon silhouette; Android tints it.', color='#FFFFFFFF'))


if __name__ == '__main__':
    main()
