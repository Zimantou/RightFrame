#!/usr/bin/env python3
"""Generate the RightFrame app icon: a cursor pointing at a flowing rainbow frame."""
from PIL import Image, ImageDraw, ImageFilter, ImageOps
import colorsys
import os

SIZE = 1024
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "Resources", "AppIcon.png")

canvas = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))

# --- rounded-square body -------------------------------------------------
body_box = (88, 88, 936, 936)
body_radius = 205

body_mask = Image.new("L", (SIZE, SIZE), 0)
ImageDraw.Draw(body_mask).rounded_rectangle(
    body_box, radius=body_radius, fill=255
)

shadow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
ImageDraw.Draw(shadow).rounded_rectangle(
    (body_box[0], body_box[1] + 14, body_box[2], body_box[3] + 14),
    radius=body_radius,
    fill=(0, 0, 0, 150),
)
shadow = shadow.filter(ImageFilter.GaussianBlur(34))
canvas.alpha_composite(shadow)

vertical = Image.linear_gradient("L").resize((SIZE, SIZE))
body = ImageOps.colorize(
    vertical, black=(24, 28, 56), white=(8, 9, 20)
).convert("RGBA")
body.putalpha(body_mask)
canvas.alpha_composite(body)

# Soft glow inside the body, behind the frame.
glow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
ImageDraw.Draw(glow).ellipse((170, 240, 860, 820), fill=(78, 108, 255, 80))
glow = glow.filter(ImageFilter.GaussianBlur(120))
glow.putalpha(glow.getchannel("A").point(lambda v: int(v * 0.9)))
glow.putalpha(Image.composite(glow.getchannel("A"), Image.new("L", (SIZE, SIZE), 0), body_mask))
canvas.alpha_composite(glow)

# --- rainbow frame -------------------------------------------------------
frame_box = (244, 322, 780, 702)
frame_radius = 68
stroke_width = 44

stroke = Image.new("L", (SIZE, SIZE), 0)
ImageDraw.Draw(stroke).rounded_rectangle(
    frame_box, radius=frame_radius, outline=255, width=stroke_width
)

# Outer glow.
stroke_glow = stroke.filter(ImageFilter.GaussianBlur(26))
stroke_glow_rgba = Image.new("RGBA", (SIZE, SIZE), (140, 170, 255, 0))
stroke_glow_rgba.putalpha(stroke_glow.point(lambda v: int(v * 0.55)))
canvas.alpha_composite(stroke_glow_rgba)

# Diagonal rainbow gradient.
small = 256
gradient = Image.new("RGB", (small, small))
pixels = gradient.load()
for y in range(small):
    for x in range(small):
        hue = (((x / small) - 0.2) * 1.2 + 0.0 + (y / small) * 0.05) % 1.0
        r, g, b = colorsys.hsv_to_rgb(hue, 0.82, 1.0)
        pixels[x, y] = (int(r * 255), int(g * 255), int(b * 255))
gradient = gradient.resize((SIZE, SIZE), Image.LANCZOS)
canvas.paste(gradient, (0, 0), stroke)

# Thin specular highlight on the inside of the frame.
highlight = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
ImageDraw.Draw(highlight).rounded_rectangle(
    (frame_box[0] + 20, frame_box[1] + 20, frame_box[2] - 20, frame_box[3] - 20),
    radius=frame_radius - 16,
    outline=(255, 255, 255, 75),
    width=3,
)
canvas.alpha_composite(highlight)

# --- cursor --------------------------------------------------------------
cursor_points = [
    (0.00, 0.00),
    (0.00, 0.74),
    (0.17, 0.57),
    (0.30, 0.88),
    (0.43, 0.82),
    (0.30, 0.52),
    (0.52, 0.48),
]

scale = 320
tip = (696, 604)
polygon = [(tip[0] + x * scale, tip[1] + y * scale) for x, y in cursor_points]

cursor_shadow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
ImageDraw.Draw(cursor_shadow).polygon(
    [(x + 10, y + 14) for x, y in polygon], fill=(0, 0, 0, 170)
)
cursor_shadow = cursor_shadow.filter(ImageFilter.GaussianBlur(18))
canvas.alpha_composite(cursor_shadow)

cursor = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
draw = ImageDraw.Draw(cursor)
draw.polygon(polygon, fill=(255, 255, 255, 255), outline=(12, 14, 24, 255), width=15)
# Rounded stroke joints for a slightly softer, macOS-like pointer.
draw.line(polygon + [polygon[0]], fill=(12, 14, 24, 255), width=15, joint="curve")
canvas.alpha_composite(cursor)

canvas.save(OUT)
print("wrote", OUT, canvas.size)
