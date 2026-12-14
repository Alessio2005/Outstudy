#!/usr/bin/env python3
"""Genereert het Outstudy-merk: app-icoon (licht, donker, tinted), logo's en SVG's.

Gebruik:  python3 scripts/make_brand.py
Schrijft naar Sources/FocusApp/Assets.xcassets/AppIcon.appiconset en docs/brand/.
De geometrie staat ook in Sources/FocusApp/Views/BrandMark.swift; pas beide samen aan.
Alle maten zijn in een raster van 1024.
"""
import math, os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.join(os.path.dirname(__file__), "..")
ICONSET = os.path.join(ROOT, "Sources/FocusApp/Assets.xcassets/AppIcon.appiconset")
BRAND = os.path.join(ROOT, "docs/brand")
S, SS = 1024, 4

RING_R, RING_W = 300, 84
ARC_START, ARC_END = -10, 300           # graden, met de klok mee vanaf 3 uur (y omlaag)
DOT_ANGLE, DOT_D = 325, 112
BOOK = [  # (x, y) per pagina
    [(500, 478), (356, 416), (356, 566), (500, 630)],
    [(524, 478), (668, 416), (668, 566), (524, 630)],
]
# Groen merkpalet (sinds build 22): diep bosgroen, smaragd (acties) en mint. De namen INDIGO en
# INDIGO_LIGHT zijn behouden voor de leesbaarheid van het script; ze zijn nu groen.
NAVY, INDIGO, MINT, OFFWHITE = "#14291F", "#15803D", "#50BFA2", "#F7F6F2"
INDIGO_LIGHT = "#4ADE80"
ICON_DOT = "#D9F99D"  # lichte limoen: het focuspunt valt op op de groene icoonachtergrond

def hexrgb(h):
    h = h.lstrip("#"); return tuple(int(h[i:i+2], 16) for i in (0, 2, 4))

def draw_mark(img, ring, book, dot, scale=SS, ox=0, oy=0, size=S):
    """Tekent het merk op img. size = zijde van het merkvierkant in pixels van img."""
    k = size / 1024
    d = ImageDraw.Draw(img)
    cx = ox + 512 * k; cy = oy + 512 * k
    w = RING_W * k
    r = RING_R * k + w / 2          # PIL tekent de lijn binnen de buitenrand; RING_R is de lijnmidden
    box = [cx - r, cy - r, cx + r, cy + r]
    d.arc(box, ARC_START, ARC_END, fill=ring, width=int(w))
    for ang in (ARC_START, ARC_END):
        a = math.radians(ang)
        px = cx + RING_R * k * math.cos(a); py = cy + RING_R * k * math.sin(a)
        d.ellipse([px - w / 2, py - w / 2, px + w / 2, py + w / 2], fill=ring)
    for page in BOOK:
        d.polygon([(ox + x * k, oy + y * k) for x, y in page], fill=book)
    a = math.radians(DOT_ANGLE)
    px = cx + RING_R * k * math.cos(a); py = cy + RING_R * k * math.sin(a)
    rd = DOT_D * k / 2
    d.ellipse([px - rd, py - rd, px + rd, py + rd], fill=dot)

MID_R = RING_R

def gradient(top, bot, n):
    img = Image.new("RGB", (n, n))
    d = ImageDraw.Draw(img)
    for y in range(n):
        t = y / (n - 1)
        d.line([(0, y), (n, y)], fill=tuple(int(top[i] * (1 - t) + bot[i] * t) for i in range(3)))
    return img.convert("RGBA")

def icon(variant):
    n = S * SS
    if variant == "light":
        img = gradient(hexrgb("#22A04F"), hexrgb("#0F5F2E"), n)
        draw_mark(img, (255, 255, 255, 255), (255, 255, 255, 255), hexrgb(ICON_DOT) + (255,), size=n)
    elif variant == "dark":
        img = gradient(hexrgb("#14291F"), hexrgb("#0A140F"), n)
        draw_mark(img, hexrgb(INDIGO_LIGHT) + (255,), hexrgb("#F4F3EE") + (255,), hexrgb("#5FD0B2") + (255,), size=n)
    else:  # tinted: grijstinten op zwart, iOS kleurt het
        img = Image.new("RGBA", (n, n), (0, 0, 0, 255))
        draw_mark(img, (255, 255, 255, 255), (255, 255, 255, 255), (190, 190, 190, 255), size=n)
    img = img.resize((S, S), Image.LANCZOS).convert("RGB")
    return img.convert("L").convert("RGB") if variant == "tinted" else img

def mark_png(path, ring, book, dot, bg=None, px=1024):
    n = px * 2
    img = Image.new("RGBA", (n, n), bg or (0, 0, 0, 0))
    draw_mark(img, ring, book, dot, size=n)
    img.resize((px, px), Image.LANCZOS).save(path)

def logo_png(path, ring, book, dot, text, bg=None, compact=False):
    """Merk met woordmerk naast elkaar, op transparant of effen vlak."""
    H = 512
    font = ImageFont.truetype("/usr/share/fonts/opentype/inter/Inter-Bold.otf", int(H * 0.52))
    word = "Outstudy"
    tw = font.getlength(word)
    W = H if compact else int(H + tw + H * 0.02)
    n = 2
    img = Image.new("RGBA", (W * n, H * n), bg or (0, 0, 0, 0))
    draw_mark(img, ring, book, dot, size=H * n)
    if not compact:
        d = ImageDraw.Draw(img)
        f2 = ImageFont.truetype("/usr/share/fonts/opentype/inter/Inter-Bold.otf", int(H * 0.52 * n))
        d.text((H * n * 0.98, H * n * 0.5), word, font=f2, fill=text, anchor="lm")
    img.resize((W, H), Image.LANCZOS).save(path)

def svg_mark(ring, book, dot, bg=None):
    def pt(ang, r=MID_R):
        a = math.radians(ang); return 512 + r * math.cos(a), 512 + r * math.sin(a)
    x1, y1 = pt(ARC_START); x2, y2 = pt(ARC_END); dx, dy = pt(DOT_ANGLE)
    pages = "".join('<polygon points="%s" fill="%s"/>' % (" ".join(f"{x},{y}" for x, y in p), book) for p in BOOK)
    bgrect = f'<rect width="1024" height="1024" rx="228" fill="{bg}"/>' if bg else ""
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" role="img" aria-label="Outstudy">{bgrect}'
            f'<path d="M {x1:.1f} {y1:.1f} A {MID_R} {MID_R} 0 1 1 {x2:.1f} {y2:.1f}" fill="none" stroke="{ring}" '
            f'stroke-width="{RING_W}" stroke-linecap="round"/>{pages}<circle cx="{dx:.1f}" cy="{dy:.1f}" r="{DOT_D/2}" fill="{dot}"/></svg>\n')

if __name__ == "__main__":
    os.makedirs(BRAND, exist_ok=True)
    for v in ("light", "dark", "tinted"):
        icon(v).save(os.path.join(ICONSET, f'AppIcon-1024{"" if v == "light" else "-" + v}.png'))
    white = (255, 255, 255, 255); navy = hexrgb(NAVY) + (255,); indigo = hexrgb(INDIGO) + (255,)
    mint = hexrgb(MINT) + (255,); indl = hexrgb(INDIGO_LIGHT) + (255,); off = hexrgb("#F4F3EE") + (255,)
    mark_png(f"{BRAND}/mark-light.png", indigo, navy, mint)
    mark_png(f"{BRAND}/mark-dark.png", indl, off, hexrgb("#5FD0B2") + (255,))
    mark_png(f"{BRAND}/mark-mono-black.png", (0, 0, 0, 255), (0, 0, 0, 255), (0, 0, 0, 255))
    mark_png(f"{BRAND}/mark-mono-white.png", white, white, white)
    logo_png(f"{BRAND}/logo-light.png", indigo, navy, mint, navy)
    logo_png(f"{BRAND}/logo-dark.png", indl, off, hexrgb("#5FD0B2") + (255,), off)
    logo_png(f"{BRAND}/logo-compact-light.png", indigo, navy, mint, navy, compact=True)
    logo_png(f"{BRAND}/logo-compact-dark.png", indl, off, hexrgb("#5FD0B2") + (255,), off, compact=True)
    open(f"{BRAND}/mark-light.svg", "w").write(svg_mark(INDIGO, NAVY, MINT))
    open(f"{BRAND}/mark-dark.svg", "w").write(svg_mark(INDIGO_LIGHT, "#F4F3EE", "#5FD0B2"))
    open(f"{BRAND}/app-icon.svg", "w").write(svg_mark("#FFFFFF", "#FFFFFF", ICON_DOT, bg=INDIGO))
    print("ok")
