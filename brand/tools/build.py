"""Builds the Bitanon brand kit: the SVG masters in brand/source, then every
PNG and ICO in brand/ from them.

    python brand/tools/build.py

Needs Python 3.10 or later, Pillow, and Microsoft Edge or Google Chrome to
render the SVGs. Set BRAND_BROWSER to the path of another Chromium browser.
"""

import os
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

sys.dont_write_bytecode = True

from PIL import Image  # noqa: E402

from glyphs import Font  # noqa: E402
from masters import all_masters  # noqa: E402

BRAND = Path(__file__).resolve().parent.parent
REPO = BRAND.parent
SCALE = 2

BROWSERS = [
    r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
    r"C:\Program Files\Google\Chrome\Application\chrome.exe",
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
    "/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge",
    "/usr/bin/google-chrome",
    "/usr/bin/chromium",
]


def browser():
    for path in [os.environ.get("BRAND_BROWSER", "")] + BROWSERS:
        if path and Path(path).exists():
            return path
    raise SystemExit("No Chromium browser found. Set BRAND_BROWSER to its path.")


def render(svg, width, height):
    """The SVG at SCALE times its size, as RGBA."""
    work = Path(tempfile.mkdtemp(prefix="bitanon-brand-"))
    target = work / "shot.png"
    subprocess.run(
        [
            browser(),
            "--headless=new",
            "--disable-gpu",
            "--hide-scrollbars",
            f"--force-device-scale-factor={SCALE}",
            "--default-background-color=00000000",
            f"--user-data-dir={work / 'profile'}",
            f"--screenshot={target}",
            f"--window-size={width},{height}",
            svg.as_uri(),
        ],
        check=True,
        capture_output=True,
        timeout=120,
    )
    # The launcher can return before its headless process writes the file.
    last, deadline = -1, time.time() + 60
    while time.time() < deadline:
        size = target.stat().st_size if target.exists() else -1
        if size > 0 and size == last:
            break
        last = size
        time.sleep(0.5)
    image = Image.open(target).convert("RGBA")
    image.load()
    shutil.rmtree(work, ignore_errors=True)
    expected = (width * SCALE, height * SCALE)
    return image if image.size == expected else image.resize(expected, Image.LANCZOS)


def save(image, path, size=None, opaque=False):
    out = BRAND / path
    out.parent.mkdir(parents=True, exist_ok=True)
    if size:
        image = image.resize((size, size) if isinstance(size, int) else size, Image.LANCZOS)
    if opaque:
        image = image.convert("RGB")
    image.save(out, optimize=True)


IOS = {
    "20x20@1x": 20, "20x20@2x": 40, "20x20@3x": 60,
    "29x29@1x": 29, "29x29@2x": 58, "29x29@3x": 87,
    "40x40@1x": 40, "40x40@2x": 80, "40x40@3x": 120,
    "60x60@2x": 120, "60x60@3x": 180,
    "76x76@1x": 76, "76x76@2x": 152, "83.5x83.5@2x": 167,
    "1024x1024@1x": 1024,
}
ANDROID = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}

ADAPTIVE_XML = """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>
</adaptive-icon>
"""
BACKGROUND_XML = """<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ic_launcher_background">#101217</color>
</resources>
"""


def export(art):
    small, tile, icon = art["icon-small"], art["icon-tile"], art["icon"]
    save(icon, "logo/icon.png", 1024, opaque=True)
    save(small, "logo/icon-small.png", 512)
    for name in ["seal", "mark-amber", "mark-black", "mark-white"]:
        save(art[name], f"logo/{name}.png", 1024)
    for name in ["lockup-dark", "lockup-light"]:
        save(art[name], f"logo/{name}.png")

    save(icon, "play-store/icon-512.png", 512)
    save(art["feature-graphic"], "play-store/feature-graphic-1024x500.png", (1024, 500), opaque=True)
    save(icon, "app-store/icon-1024.png", 1024, opaque=True)
    for name, size in [
        ("social", (1200, 630)),
        ("github-social", (1280, 640)),
        ("readme-banner", (1280, 320)),
        ("x-header", (1500, 500)),
    ]:
        save(art[name], f"banners/{name}-{size[0]}x{size[1]}.png", size, opaque=True)

    platforms = "platforms/"
    res = platforms + "android/app/src/main/res/"
    for density, factor in ANDROID.items():
        folder = f"{res}mipmap-{density}/"
        save(tile, folder + "ic_launcher.png", round(48 * factor))
        save(art["android-foreground"], folder + "ic_launcher_foreground.png", round(108 * factor))
        save(art["android-monochrome"], folder + "ic_launcher_monochrome.png", round(108 * factor))
    (BRAND / res / "mipmap-anydpi-v26").mkdir(parents=True, exist_ok=True)
    (BRAND / res / "mipmap-anydpi-v26/ic_launcher.xml").write_text(ADAPTIVE_XML, encoding="utf-8", newline="\n")
    (BRAND / res / "values").mkdir(parents=True, exist_ok=True)
    (BRAND / res / "values/ic_launcher_background.xml").write_text(BACKGROUND_XML, encoding="utf-8", newline="\n")

    ios = platforms + "ios/Runner/Assets.xcassets/AppIcon.appiconset/"
    for name, size in IOS.items():
        save(icon, f"{ios}Icon-App-{name}.png", size, opaque=True)

    mac = platforms + "macos/Runner/Assets.xcassets/AppIcon.appiconset/"
    for size in [16, 32]:
        save(small, f"{mac}app_icon_{size}.png", size)
    for size in [64, 128, 256, 512, 1024]:
        save(art["icon-macos"], f"{mac}app_icon_{size}.png", size)

    web = platforms + "web/"
    save(small, web + "favicon.png", 32)
    save(tile, web + "icons/Icon-192.png", 192)
    save(tile, web + "icons/Icon-512.png", 512)
    save(art["icon-maskable"], web + "icons/Icon-maskable-192.png", 192)
    save(art["icon-maskable"], web + "icons/Icon-maskable-512.png", 512)

    ico = BRAND / platforms / "windows/runner/resources/app_icon.ico"
    ico.parent.mkdir(parents=True, exist_ok=True)
    frames = [small.resize((s, s), Image.LANCZOS) for s in (16, 24, 32)]
    frames += [tile.resize((s, s), Image.LANCZOS) for s in (48, 64, 128)]
    tile.resize((256, 256), Image.LANCZOS).save(
        ico, format="ICO", sizes=[(s, s) for s in (16, 24, 32, 48, 64, 128, 256)], append_images=frames
    )


def main():
    fonts = {w: Font(REPO / f"assets/fonts/Geist-{w}.ttf") for w in ("Regular", "Medium", "SemiBold")}
    source = BRAND / "source"
    source.mkdir(parents=True, exist_ok=True)
    art = {}
    for name, (svg, width, height) in all_masters(fonts).items():
        path = source / f"{name}.svg"
        path.write_text(svg, encoding="utf-8", newline="\n")
        art[name] = render(path, width, height)
        print("rendered", name)
    export(art)
    print("done:", BRAND)


if __name__ == "__main__":
    main()
