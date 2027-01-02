"""Draws the Windows icon from the artwork of the Mac app. Needs Pillow. Run it again only if the artwork changes.

    python Windows/make-icon.py
"""
import json
import math
import re
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

root = Path(__file__).resolve().parent.parent
art = root / "App/OpenAnalysisStudio/AppIcon.icon"
SIDE = 1024  # drawn large and made smaller, for smooth edges
SCALE = SIDE / 1024


def color(text):
    return tuple(round(float(v) * 255) for v in text.split(":")[1].split(",")[:3])


def outline(data):
    """The points of a path made of straight pieces and parts of circles."""
    parts = re.findall(r"([MLAZ])([^MLAZ]*)", data)
    if re.sub(r"[MLAZ\d\s.,-]", "", data):
        raise SystemExit("The artwork holds a shape that this script cannot draw.")
    points = []
    for kind, rest in parts:
        n = [float(v) for v in re.findall(r"-?[\d.]+", rest)]
        if kind in "ML":
            points += zip(n[::2], n[1::2])
        elif kind == "A":
            radius, _, _, is_large, is_clockwise, x, y = n
            x0, y0 = points[-1]
            half = math.dist((x0, y0), (x, y)) / 2
            radius = max(radius, half)
            away = math.sqrt(radius**2 - half**2) * (1 if is_large != is_clockwise else -1) / half / 2
            cx, cy = (x0 + x) / 2 - away * (y - y0), (y0 + y) / 2 + away * (x - x0)
            start, end = math.atan2(y0 - cy, x0 - cx), math.atan2(y - cy, x - cx)
            turn = (end - start) % (2 * math.pi) if is_clockwise else -((start - end) % (2 * math.pi))
            points += [(cx + radius * math.cos(start + turn * i / 60), cy + radius * math.sin(start + turn * i / 60)) for i in range(1, 61)]
    return [(x * SCALE, y * SCALE) for x, y in points]


def layer(name, extra=0):
    """One layer of the artwork, with its shapes wider by extra on every side."""
    image = Image.new("RGBA", (SIDE, SIDE))
    draw = ImageDraw.Draw(image)
    for path in re.findall(r"<path[^>]*>", (art / "Assets" / name).read_text()):
        get = lambda key: (re.search(rf' {key}="([^"]*)"', path) or [None, None])[1]
        points = outline(get("d"))
        if get("fill") != "none":
            # The outline crosses itself at the top of the road. All that it encloses is filled, as on the Mac.
            inside = Image.new("L", (SIDE, SIDE))
            ImageDraw.Draw(inside).line(points + points[:1], fill=255)
            ImageDraw.floodfill(inside, (0, 0), 128)
            image.paste(get("fill"), mask=inside.point(lambda v: 0 if v == 128 else 255))
            if extra:
                draw.line(points + points[:1], fill=get("fill"), width=round(2 * extra * SCALE), joint="curve")
        if get("stroke"):
            draw.line(points, fill=get("stroke"), width=round(float(get("stroke-width")) * SCALE), joint="curve")
    return image


def icon(has_markings):
    top, bottom = (color(c) for c in json.loads((art / "icon.json").read_text())["fill"]["linear-gradient"])
    column = Image.new("RGB", (1, SIDE))
    for y in range(SIDE):
        column.putpixel((0, y), tuple(round(a + (b - a) * y / (SIDE - 1)) for a, b in zip(top, bottom)))
    face = column.resize((SIDE, SIDE)).convert("RGBA")
    # Small sizes have no room for the markings of the road, and need a wider one.
    road = layer("road.svg", 0 if has_markings else 14)
    shadow = Image.new("RGBA", (SIDE, SIDE), (0, 20, 60, 0))
    shadow.putalpha(ImageChops.offset(road.getchannel("A"), 0, round(14 * SCALE)).filter(ImageFilter.GaussianBlur(16 * SCALE)).point(lambda a: a * 0.35))
    face.alpha_composite(shadow)
    face.alpha_composite(road)
    if has_markings:
        face.alpha_composite(layer("markings.svg"))
    mask = Image.new("L", (SIDE, SIDE))
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, SIDE - 1, SIDE - 1), radius=round(SIDE * 0.2), fill=255)
    face.putalpha(mask)
    return face


large, small = icon(True), icon(False)
pictures = []
for side in (16, 20, 24, 32, 40, 48, 64, 128, 256):
    # Almost no margin: Windows shows icons smaller than the Mac does.
    edge = 0 if side < 48 else round(side * 0.03)
    picture = Image.new("RGBA", (side, side))
    picture.alpha_composite((small if side < 32 else large).resize((side - 2 * edge,) * 2, Image.LANCZOS), (edge, edge))
    pictures.append(picture)
pictures[-1].save(root / "Windows/App/icon.ico", append_images=pictures[:-1], sizes=[p.size for p in pictures])
pictures[-1].save(root / "Windows/App/icon.png")
