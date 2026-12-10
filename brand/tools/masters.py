"""Every master document of the kit, as SVG text with its size in pixels."""

import math

from glyphs import Font, ink_top_left, text_path, text_width
from shapes import (
    AMBER,
    GROUND,
    SEAL_RADIUS,
    bit_b,
    defs,
    f,
    guilloche,
    place,
    seal,
    seal_mono,
)

INK = "#F4F4F2"
INK_LIGHT = "#16181D"
AMBER_TEXT_LIGHT = "#A15C07"
NAME = "Bitanon"
PRODUCT = "AUTHENTICATOR"
TAGLINE = "Your codes, sealed under one passphrase."

# The banners' lines: text, Geist weight, size as a share of the title size,
# fill, opacity and tracking as a share of the line's size.
BANNER_TYPE = (
    (NAME, "Medium", 1.02, INK, 1, -0.02),
    (PRODUCT, "SemiBold", 0.32, AMBER, 1, 0.22),
    (TAGLINE, "Regular", 0.32, INK, 0.6, 0),
)


def document(width, height, body, label, extra_defs=""):
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {width} {height}" '
        f'width="{width}" height="{height}" role="img" aria-label="{label}">\n'
        f"<defs>{defs()}{extra_defs}</defs>\n{body}\n</svg>\n"
    )


def square(body, label, extra_defs=""):
    return document(1024, 1024, body, label, extra_defs), 1024, 1024


def fit(share):
    """The scale that makes the seal span [share] of the square's width."""
    return share * 512 / SEAL_RADIUS


GROUND_RECT = '<rect width="1024" height="1024" fill="url(#ground)"/>'


def icon():
    """The app icon, full bleed: the stores and iOS round its corners."""
    return square(GROUND_RECT + place(seal("icon"), fit(0.83)), "Bitanon Authenticator")


def icon_small():
    """The amber disc and b alone, for 32 px and smaller."""
    body = f'<circle cx="512" cy="512" r="500" fill="url(#amber)"/>' + bit_b(512, 512, 640, GROUND)
    return square(body, "Bitanon Authenticator")


def icon_tile():
    """A rounded tile with a margin, for Windows, legacy Android and the web."""
    clip = '<clipPath id="tile"><rect x="40" y="40" width="944" height="944" rx="212"/></clipPath>'
    body = (
        '<g clip-path="url(#tile)">' + GROUND_RECT + place(seal("tile"), fit(0.8)) + "</g>"
    )
    return square(body, "Bitanon Authenticator", clip)


def icon_macos():
    """The macOS shape: an 824 px rounded square with a soft shadow."""
    extra = (
        '<clipPath id="mac"><rect x="100" y="100" width="824" height="824" rx="185"/></clipPath>'
        '<filter id="lift" x="-10%" y="-10%" width="120%" height="125%">'
        '<feDropShadow dx="0" dy="12" stdDeviation="14" flood-color="#000" flood-opacity="0.35"/>'
        "</filter>"
    )
    body = (
        f'<rect x="100" y="100" width="824" height="824" rx="185" fill="{GROUND}" filter="url(#lift)"/>'
        '<g clip-path="url(#mac)"><rect x="100" y="100" width="824" height="824" fill="url(#ground)"/>'
        + place(seal("mac"), fit(0.67))
        + "</g>"
    )
    return square(body, "Bitanon Authenticator", extra)


def android_foreground():
    """Adaptive icon foreground: the seal inside the 66 of 108 dp safe circle."""
    return square(place(seal("fg"), fit(0.6)), "Bitanon Authenticator")


def android_monochrome():
    """Themed icon layer: Android tints this flat shape."""
    return square(place(seal_mono("mono"), fit(0.6)), "Bitanon Authenticator")


def maskable():
    """Web maskable icon: the seal inside the 80 percent safe circle."""
    return square(GROUND_RECT + place(seal("mask"), fit(0.78)), "Bitanon Authenticator")


def seal_only():
    return square(place(seal("seal"), fit(0.98)), "Bitanon seal")


def mark(color):
    """The Bitanon b on its own, the brand's mark."""
    return square(bit_b(512, 512, 760, color), "Bitanon")


def _words(font, x, top, title, light):
    """The name over the product line, from [top]; returns paths and size."""
    sub = title * 0.27
    gap = title * 0.24
    base = top + title * 0.71
    name, name_w = text_path(font, NAME, title, x, base)
    product, product_w = text_path(font, PRODUCT, sub, x + title * 0.04, base + gap + sub * 0.71, sub * 0.18)
    ink, accent = (INK_LIGHT, AMBER_TEXT_LIGHT) if light else (INK, AMBER)
    paths = f'<path d="{name}" fill="{ink}"/><path d="{product}" fill="{accent}"/>'
    return paths, max(name_w, product_w + title * 0.04), title * 0.71 + gap + sub * 0.71


def lockup(font: Font, light):
    """The seal beside the name and product line."""
    size, pad, title = 240, 24, 108
    words_h = title * 0.71 + title * 0.24 + title * 0.27 * 0.71
    x = pad + size + size * 0.18
    top = pad + (size - words_h) / 2
    words, words_w, _ = _words(font, x, top, title, light)
    width, height = math.ceil(x + words_w + pad), size + 2 * pad
    body = place(seal("lockup"), size / 2 / SEAL_RADIUS, pad + size / 2, pad + size / 2) + words
    return document(width, height, body, "Bitanon Authenticator"), width, height


def _banner_lines(fonts, title):
    """Each banner line with its font, size, fill, opacity, tracking and ink."""
    lines = []
    for text, weight, share, fill, alpha, track in BANNER_TYPE:
        font, size = fonts[weight], title * share
        rise, left = ink_top_left(font, text, size)
        lines.append((text, font, size, fill, alpha, size * track, rise, left))
    return lines


def _engraving(width, height, size, cx, cy, hole):
    """Faint guilloche bands around the seal, fading out toward the edges and
    cleared behind the words in [hole] (x, y, width, height, softness)."""
    reach = math.hypot(max(cx, width - cx), max(cy, height - cy))
    bands, r, step = [], size * 0.66, size * 0.2
    while r < reach:
        waves = max(12, round(2 * math.pi * r / (size * 0.16)))
        bands.append(guilloche(r, size * 0.016, waves, 9, 1.4, 0.11, cx, cy, uid=f"band{len(bands)}"))
        r += step
    x, y, w, h, soft = hole
    extra = (
        f'<radialGradient id="fade" gradientUnits="userSpaceOnUse" cx="{f(cx)}" cy="{f(cy)}" r="{f(reach)}">'
        '<stop offset="0" stop-color="#fff" stop-opacity="0.8"/>'
        '<stop offset="0.45" stop-color="#fff" stop-opacity="0.16"/>'
        '<stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient>'
        '<filter id="soft" x="-50%" y="-50%" width="200%" height="200%">'
        f'<feGaussianBlur stdDeviation="{f(soft)}"/></filter>'
        f'<mask id="engrave" maskUnits="userSpaceOnUse" x="0" y="0" width="{width}" height="{height}">'
        f'<rect width="{width}" height="{height}" fill="url(#fade)"/>'
        f'<rect x="{f(x)}" y="{f(y)}" width="{f(w)}" height="{f(h)}" rx="{f(soft)}" fill="#000" filter="url(#soft)"/>'
        "</mask>"
        f'<radialGradient id="glow" gradientUnits="userSpaceOnUse" cx="{f(cx)}" cy="{f(cy)}" r="{f(size)}">'
        f'<stop offset="0" stop-color="{AMBER}" stop-opacity="0.16"/>'
        f'<stop offset="1" stop-color="{AMBER}" stop-opacity="0"/></radialGradient>'
    )
    body = (
        f'<g mask="url(#engrave)">{"".join(bands)}</g>'
        f'<rect width="{width}" height="{height}" fill="url(#glow)"/>'
    )
    return extra, body


def banner(fonts, width, height, size, title):
    """Seal and words on an engraved ground, centred as one group."""
    lines = _banner_lines(fonts, title)
    words_w = max(text_width(font, text, px, track) - left for text, font, px, _, _, track, _, left in lines)
    gaps = (title * 0.22, title * 0.4)
    words_h = sum(line[6] for line in lines) + sum(gaps)
    gap = size * 0.34 + 5
    cx = (width - (size + gap + words_w)) / 2 + size / 2
    cy = height / 2
    x, top = cx + size / 2 + gap, cy - words_h / 2
    words, base = [], top
    for i, (text, font, px, fill, alpha, track, rise, left) in enumerate(lines):
        base += rise + (gaps[i - 1] if i else 0)
        d, _ = text_path(font, text, px, x - left, base, track)
        words.append(f'<path d="{d}" fill="{fill}" fill-opacity="{alpha}"/>')
    pad = title * 0.35
    hole = (x - pad, top - pad, words_w + 2 * pad, words_h + 2 * pad, title * 0.3)
    extra, engraving = _engraving(width, height, size, cx, cy, hole)
    body = (
        f'<rect width="{width}" height="{height}" fill="{GROUND}"/>'
        + engraving
        + place(seal("banner"), size / 2 / SEAL_RADIUS, cx, cy)
        + "".join(words)
    )
    return document(width, height, body, "Bitanon Authenticator", extra), width, height


def all_masters(fonts: dict[str, Font]):
    """Name to (svg, width, height) for every master. [fonts] maps a Geist
    weight (Regular, Medium, SemiBold) to its font."""
    font = fonts["SemiBold"]
    return {
        "icon": icon(),
        "icon-small": icon_small(),
        "icon-tile": icon_tile(),
        "icon-macos": icon_macos(),
        "android-foreground": android_foreground(),
        "android-monochrome": android_monochrome(),
        "icon-maskable": maskable(),
        "seal": seal_only(),
        "mark-amber": mark("url(#amber)"),
        "mark-black": mark("#000"),
        "mark-white": mark("#fff"),
        "lockup-dark": lockup(font, False),
        "lockup-light": lockup(font, True),
        "feature-graphic": banner(fonts, 1024, 500, 300, 86),
        "social": banner(fonts, 1200, 630, 360, 100),
        "github-social": banner(fonts, 1280, 640, 370, 104),
        "readme-banner": banner(fonts, 1280, 320, 220, 70),
        "x-header": banner(fonts, 1500, 500, 300, 92),
    }
