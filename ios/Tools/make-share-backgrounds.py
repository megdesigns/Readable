"""Original share-card backgrounds for Readable, drawn from scratch (no stock imagery).
Each is 1080x1920 (a 9:16 story at 3x); the middle 1080x1080 is the square crop.
Run: python3 Tools/make-share-backgrounds.py <out-folder>  (needs Pillow), then copy each
bg-<name>.jpg into Readable/Assets.xcassets/bg-<name>.imageset/."""
import math, random, sys
from PIL import Image, ImageDraw, ImageFilter, ImageChops

W, H = 1080, 1920
OUT = sys.argv[1]


def hexc(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def lerp(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def vgrad(stops, w=W, h=H):
    """stops: [(pos 0..1, '#rrggbb')] top to bottom."""
    stops = [(p, hexc(c)) for p, c in stops]
    col = Image.new("RGB", (1, 512))
    for y in range(512):
        t = y / 511
        for (p0, c0), (p1, c1) in zip(stops, stops[1:]):
            if p0 <= t <= p1:
                col.putpixel((0, y), lerp(c0, c1, (t - p0) / max(p1 - p0, 1e-6)))
                break
    return col.resize((w, h), Image.BILINEAR)


def blob(img, cx, cy, r, color, alpha=1.0, blur=None):
    layer = Image.new("RGB", img.size, hexc(color))
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).ellipse([cx - r, cy - r, cx + r, cy + r], fill=round(255 * alpha))
    mask = mask.filter(ImageFilter.GaussianBlur(blur if blur is not None else r * 0.6))
    return Image.composite(layer, img, mask)


def grain(img, sigma=18):
    n = Image.effect_noise(img.size, sigma).convert("RGB")
    return ImageChops.add(img, n, scale=1, offset=-128)


def ridge(rng, base, amp, step=18, rough=0.55):
    """A mountain/dune skyline: list of (x, y) across the width."""
    pts, y, v = [], base, 0
    for x in range(-step, W + 2 * step, step):
        v = v * rough + rng.uniform(-1, 1) * amp
        y = base + v
        pts.append((x, y))
    return pts


def fill_below(img, pts, color, blur=0):
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).polygon(pts + [(W + 50, H + 50), (-50, H + 50)], fill=255)
    if blur:
        mask = mask.filter(ImageFilter.GaussianBlur(blur))
    return Image.composite(Image.new("RGB", img.size, hexc(color)), img, mask)


def smooth(pts, passes=3):
    for _ in range(passes):
        pts = [pts[0]] + [((a[0] + b[0] + c[0]) / 3, (a[1] + b[1] + c[1]) / 3) for a, b, c in zip(pts, pts[1:], pts[2:])] + [pts[-1]]
    return pts


def save(img, name):
    img.save(f"{OUT}/bg-{name}.jpg", quality=84, optimize=True)


# Dawn: still water at first light, pink sky mirrored below.
rng = random.Random(1)
img = vgrad([(0, "#5B6C9C"), (0.32, "#C79AB4"), (0.5, "#F2C3A6"), (0.52, "#E7B4A4"), (0.7, "#9C8FAE"), (1, "#3E4A72")])
img = blob(img, 540, 960, 220, "#FFE3C2", 0.7, 160)
far = smooth(ridge(rng, 930, 22, 24, 0.7), 4)
img = fill_below(img, far, "#7E6E92", 1)
img = fill_below(img, [(x, 972) for x in range(-50, W + 100, 100)], "#D9A9A8")
d = ImageDraw.Draw(img)
for i in range(70):
    y = 990 + i * i * 0.18
    if y > H: break
    x0 = rng.randint(-200, W); w = rng.randint(120, 520)
    d.line([(x0, y), (x0 + w, y)], fill=lerp(hexc("#F6D2BC"), hexc("#55628E"), min(1, (y - 990) / 900)), width=2)
img = img.filter(ImageFilter.GaussianBlur(1.2))
save(grain(img, 10), "dawn")

# Ridge: layered mountains at sunset, nearest darkest.
rng = random.Random(7)
img = vgrad([(0, "#2B2F55"), (0.35, "#8A5C86"), (0.55, "#F09A6E"), (1, "#F7C48C")])
img = blob(img, 700, 860, 160, "#FFE2B0", 0.9, 90)
for base, amp, col, rough in [(900, 70, "#B9728A", 0.8), (1060, 90, "#7E4C72", 0.8), (1220, 110, "#4E3557", 0.75), (1400, 120, "#2A2038", 0.7)]:
    img = fill_below(img, smooth(ridge(rng, base, amp, 22, rough), 2), col, 1)
save(grain(img, 9), "ridge")

# Dune: one soft sand curve under a peach haze.
img = vgrad([(0, "#E9D9CF"), (0.45, "#F4C9A9"), (1, "#D9A07E")])
pts = [(x, 1100 - 260 * math.exp(-((x - 620) / 330) ** 2)) for x in range(-40, W + 60, 10)]
img = fill_below(img, pts, "#E9B48F", 2)
shade = [(x, 1100 - 260 * math.exp(-((x - 620) / 330) ** 2) + (0 if x < 620 else (x - 620) * 0.9)) for x in range(-40, W + 60, 10)]
img = fill_below(img, shade, "#C98B6A", 30)
img = fill_below(img, [(x, 1500 + 40 * math.sin(x / 170)) for x in range(-40, W + 60, 10)], "#B97A5C", 8)
save(grain(img, 12), "dune")

# Forest: misty pines, three depths.
rng = random.Random(3)
img = vgrad([(0, "#DCE8D2"), (0.5, "#B7CCA8"), (1, "#5F7D57")])
for base, col, scale, blur in [(980, "#9DB592", 0.7, 3), (1180, "#6F8E66", 0.9, 1.5), (1420, "#3A5236", 1.2, 0)]:
    layer = Image.new("L", img.size, 0)
    d = ImageDraw.Draw(layer)
    x = -40
    while x < W + 40:
        h = rng.randint(260, 520) * scale; w = h * 0.28
        top = base - h
        for k in range(7):
            ty = top + k * h / 8
            d.polygon([(x, ty), (x - w * (k + 2) / 9, ty + h / 4), (x + w * (k + 2) / 9, ty + h / 4)], fill=255)
        d.rectangle([x - 6 * scale, base - h * 0.2, x + 6 * scale, H], fill=255)
        x += rng.randint(50, 120) * scale
    d.rectangle([0, base, W, H], fill=255)
    if blur: layer = layer.filter(ImageFilter.GaussianBlur(blur))
    img = Image.composite(Image.new("RGB", img.size, hexc(col)), img, layer)
    img = Image.blend(img, Image.new("RGB", img.size, hexc("#E4EEDC")), 0.12)
save(grain(img, 8), "forest")

# Glow: grainy light leak, warm on deep green.
img = vgrad([(0, "#1F3A33"), (1, "#22302B")])
for cx, cy, r, c, a in [(600, 700, 420, "#F2E6C9", 0.85), (420, 1150, 360, "#E58B4E", 0.75), (760, 1300, 300, "#C9D27A", 0.6), (250, 500, 260, "#5E8F7A", 0.7)]:
    img = blob(img, cx, cy, r, c, a, r * 0.9)
save(grain(img, 30), "glow")

# Moss: deep green with soft topographic bands.
img = vgrad([(0, "#3F6B56"), (1, "#24453A")])
d = ImageDraw.Draw(img)
for i in range(46):
    off = i * 44
    pts = [(x, off + 120 * math.sin(x / 210 + i * 0.35) + 60 * math.sin(x / 90 + i)) for x in range(-20, W + 40, 12)]
    d.line(pts, fill=lerp(hexc("#6E9A7E"), hexc("#4A7A63"), (i % 5) / 4), width=3)
img = img.filter(ImageFilter.GaussianBlur(1.5))
save(grain(img, 22), "moss")

# Waves: layered blue ribbons.
img = vgrad([(0, "#9CC3DD"), (1, "#3F6E93")])
cols = ["#B7D5E8", "#A2C6DE", "#86B1D0", "#6E9CC0", "#5888AE", "#46759A", "#386585", "#2C5674"]
for i, c in enumerate(cols):
    y0 = 200 + i * 220
    pts = [(x, y0 + 90 * math.sin(x / 190 + i * 1.3) + 40 * math.sin(x / 70 + i)) for x in range(-20, W + 40, 8)]
    shadow = [(x, y + 18) for x, y in pts]
    img = fill_below(img, shadow, "#1E3E58", 22)
    img = fill_below(img, pts, c, 1.5)
save(grain(img, 7), "waves")

# Haze: pastel clouds above a soft horizon.
rng = random.Random(5)
img = vgrad([(0, "#F6D7D3"), (0.4, "#E9DDEB"), (1, "#B9B6D6")])
for _ in range(60):
    cx, cy = rng.randint(-100, W + 100), rng.randint(800, 1800)
    img = blob(img, cx, cy, rng.randint(90, 220), rng.choice(["#FFFFFF", "#F4ECF6", "#DCD6EC"]), 0.8, 70)
save(grain(img, 8), "haze")

# Blossom: pink bokeh.
rng = random.Random(11)
img = vgrad([(0, "#5A3B4E"), (0.5, "#A9637C"), (1, "#E7A9B8")])
for _ in range(55):
    cx, cy, r = rng.randint(-60, W + 60), rng.randint(0, H), rng.randint(30, 150)
    img = blob(img, cx, cy, r, rng.choice(["#F9D3DC", "#F3B5C6", "#FFE9EE", "#E48FA8"]), rng.uniform(0.35, 0.8), r * 0.25)
save(grain(img, 8), "blossom")

# Static: black film grain with two soft light patches.
img = Image.new("RGB", (W, H), (18, 18, 18))
img = blob(img, 330, 640, 380, "#B0B0B0", 1.0, 300)
img = blob(img, 760, 1320, 360, "#C4C4C4", 1.0, 290)
save(grain(img, 45), "static")

# Twilight: violet sky, stars, crescent moon, dune silhouettes.
rng = random.Random(9)
img = vgrad([(0, "#2A2550"), (0.55, "#6B4C86"), (0.78, "#D48A86"), (1, "#E9A88A")])
d = ImageDraw.Draw(img)
for _ in range(180):
    x, y, r = rng.randint(0, W), rng.randint(0, 1150), rng.choice([1, 1, 1.5, 2])
    d.ellipse([x - r, y - r, x + r, y + r], fill=(255, 248, 235))
img = blob(img, 790, 560, 110, "#FFF4D6", 0.35, 80)
moon = Image.new("L", img.size, 0); md = ImageDraw.Draw(moon)
md.ellipse([745, 515, 835, 605], fill=255); md.ellipse([770, 500, 860, 590], fill=0)
img = Image.composite(Image.new("RGB", img.size, (255, 244, 214)), img, moon.filter(ImageFilter.GaussianBlur(0.8)))
for base, amp, col in [(1300, 60, "#9A5E86"), (1450, 80, "#6E3F6C"), (1620, 90, "#40284E")]:
    pts = [(x, base - amp * abs(math.sin(x / (180 + amp)))) for x in range(-20, W + 40, 8)]
    img = fill_below(img, pts, col, 1)
save(grain(img, 7), "twilight")
print("done")
