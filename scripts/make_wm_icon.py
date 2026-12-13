"""Generate the WarbandMate app icon and the in-game TGA copies.

The icon is intentionally simple and bright: a single flat gold shield on a warm
charcoal tile, with a bright WM monogram. No corner brackets, no extruded sides
and no inner plates, so it stays readable at 16-20 px in game.

Run: python3 scripts/make_wm_icon.py
"""
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import math
import os

S = 2048
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "wm.png")
FONT = os.path.join(ROOT, "assets", "Cinzel.ttf")
if not os.path.exists(FONT):
    FONT = "/System/Library/Fonts/Supplemental/Georgia Bold.ttf"

TGA_TARGETS = [
    os.path.join(ROOT, "WarbandMate", "media", "icon.tga"),
    os.path.join(ROOT, "WarbandMate_Fishing", "media", "icon.tga"),
]


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def vertical_gradient(size, stops):
    w, h = size
    img = Image.new("RGB", (w, h))
    px = img.load()
    n = len(stops) - 1
    for y in range(h):
        t = y / max(1, h - 1) * n
        i = min(n - 1, int(t))
        c = lerp(stops[i], stops[i + 1], t - i)
        for x in range(w):
            px[x, y] = c
    return img


def radial_glow(size, center, radius, color, strength=1.0):
    w, h = size
    alpha = Image.new("L", (w, h), 0)
    px = alpha.load()
    cx, cy = center
    for y in range(h):
        dy = y - cy
        for x in range(w):
            d = math.hypot(x - cx, dy)
            if d < radius:
                px[x, y] = int(255 * strength * (1 - d / radius) ** 2)
    layer = Image.new("RGBA", (w, h), color + (0,))
    layer.putalpha(alpha)
    return layer


# --- app tile background ----------------------------------------------------
# Brighter charcoal base so the icon reads in a dark UI and at small sizes.
bg = vertical_gradient((S, S), [(60, 55, 45), (37, 34, 30), (19, 18, 18)]).convert("RGBA")
bg = Image.alpha_composite(
    bg, radial_glow((S, S), (S * 0.24, S * 0.10), S * 0.85, (236, 192, 96), 0.95)
)
bg = Image.alpha_composite(
    bg, radial_glow((S, S), (S * 0.86, S * 0.95), S * 0.80, (140, 98, 34), 0.80)
)
bg = Image.alpha_composite(
    bg, radial_glow((S, S), (S * 0.50, S * 0.55), S * 0.55, (90, 72, 44), 0.35)
)

pad = int(S * 0.055)
radius = int(S * 0.20)
rounded = Image.new("L", (S, S), 0)
ImageDraw.Draw(rounded).rounded_rectangle((pad, pad, S - pad, S - pad), radius=radius, fill=255)
canvas = Image.new("RGBA", (S, S), (0, 0, 0, 0))
canvas.paste(bg, (0, 0), rounded)

# Simple two-band gold border, no corner brackets.
frame = Image.new("RGBA", (S, S), (0, 0, 0, 0))
fd = ImageDraw.Draw(frame)
for inset, color, width in [
    (pad, (92, 60, 20, 255), 10),
    (pad + 9, (232, 190, 98, 255), 6),
    (pad + 16, (255, 240, 196, 255), 2),
]:
    fd.rounded_rectangle(
        (inset, inset, S - inset, S - inset),
        radius=max(8, radius - (inset - pad)),
        outline=color,
        width=width,
    )
canvas = Image.alpha_composite(canvas, frame)

# --- shield ----------------------------------------------------------------
cx = S // 2
top = int(S * 0.225)
bottom = int(S * 0.805)
half = int(S * 0.300)
shoulder = int(S * 0.080)
waist = int(S * 0.405)


def shield_points(scale=1.0):
    pts = [
        (cx, top),
        (cx + half, top + shoulder),
        (cx + int(half * 0.87), top + waist),
        (cx, bottom),
        (cx - int(half * 0.87), top + waist),
        (cx - half, top + shoulder),
    ]
    if scale != 1.0:
        pts = [(cx + (x - cx) * scale, top + (y - top) * scale) for x, y in pts]
    return pts


# Soft shadow keeps the shield readable without adding 3D side walls.
shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(shadow).polygon(shield_points(), fill=(0, 0, 0, 150))
shadow = shadow.filter(ImageFilter.GaussianBlur(int(S * 0.020)))
canvas = Image.alpha_composite(canvas, shadow)

# Flat gold face gradient (lighter than before).
face_mask = Image.new("L", (S, S), 0)
ImageDraw.Draw(face_mask).polygon(shield_points(), fill=255)
face_grad = vertical_gradient(
    (S, S),
    [(176, 142, 78), (132, 102, 54), (94, 72, 38), (120, 92, 50)],
).convert("RGBA")
face_grad = Image.alpha_composite(
    face_grad, radial_glow((S, S), (cx - S * 0.10, top + S * 0.10), S * 0.45, (255, 222, 140), 0.55)
)
face = Image.new("RGBA", (S, S), (0, 0, 0, 0))
face.paste(face_grad, (0, 0), face_mask)
canvas = Image.alpha_composite(canvas, face)

# One clean rim: dark edge + bright gold line.
rim = Image.new("RGBA", (S, S), (0, 0, 0, 0))
rd = ImageDraw.Draw(rim)
rd.polygon(shield_points(), outline=(58, 38, 12, 255), width=int(S * 0.012))
rd.polygon(shield_points(), outline=(246, 208, 116, 255), width=int(S * 0.006))
canvas = Image.alpha_composite(canvas, rim)

# --- monogram ---------------------------------------------------------------
font = ImageFont.truetype(FONT, int(S * 0.360))
try:
    font.set_variation_by_name("Bold")
except Exception:
    pass
text = "WM"
bbox = font.getbbox(text)
tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
tx = (S - tw) // 2 - bbox[0]
ty = (S - th) // 2 - bbox[1]

mask = Image.new("L", (S, S), 0)
ImageDraw.Draw(mask).text((tx, ty), text, font=font, fill=255)

stroke = Image.new("L", (S, S), 0)
ImageDraw.Draw(stroke).text((tx, ty), text, font=font, fill=255, stroke_width=10, stroke_fill=255)
stroke_layer = Image.new("RGBA", (S, S), (58, 36, 10, 255))
canvas = Image.alpha_composite(
    canvas, Image.composite(stroke_layer, Image.new("RGBA", (S, S), (0, 0, 0, 0)), stroke)
)

letter_shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
letter_shadow.paste((0, 0, 0, 200), (0, 0), mask)
letter_shadow = letter_shadow.filter(ImageFilter.GaussianBlur(int(S * 0.008)))
canvas = Image.alpha_composite(canvas, letter_shadow)

letters = vertical_gradient(
    (S, S),
    [(255, 252, 226), (255, 232, 156), (238, 190, 82), (168, 112, 32)],
).convert("RGBA")
canvas = Image.alpha_composite(
    canvas, Image.composite(letters, Image.new("RGBA", (S, S), (0, 0, 0, 0)), mask)
)

hi_mask = Image.new("L", (S, S), 0)
ImageDraw.Draw(hi_mask).text((tx - 3, ty - 6), text, font=font, fill=190)
hi = Image.new("RGBA", (S, S), (255, 250, 222, 255))
canvas = Image.alpha_composite(
    canvas, Image.composite(hi, Image.new("RGBA", (S, S), (0, 0, 0, 0)), hi_mask)
)

# Soft outer glow, still no frame.
glow_mask = Image.new("L", (S, S), 0)
ImageDraw.Draw(glow_mask).polygon(shield_points(), fill=255)
glow = Image.new("RGBA", (S, S), (232, 188, 92, 0))
glow.putalpha(glow_mask.filter(ImageFilter.GaussianBlur(int(S * 0.035))))
glow.putalpha(glow.getchannel("A").point(lambda a: int(a * 0.30)))
canvas = Image.alpha_composite(glow, canvas)

icon512 = canvas.resize((512, 512), Image.LANCZOS)
icon512.save(OUT, "PNG")

for target in TGA_TARGETS:
    os.makedirs(os.path.dirname(target), exist_ok=True)
    icon128 = icon512.resize((128, 128), Image.LANCZOS)
    icon128.save(target, "TGA")
    print(target)

print(OUT)
