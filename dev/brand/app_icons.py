"""Draws the Jitan app icon (a stopwatch: ink ring, vermilion hand and arc; Figma
`1924:2`, product owner 2026-12-22) at every size the apps need, from one geometry.

    python -I dev/brand/app_icons.py

Writes the PNGs of the Android, iOS and web apps; the Android adaptive icon itself is a
vector drawable (res/drawable/ic_launcher_foreground.xml) with the same geometry.
Development tool only: renders with Microsoft Edge through Playwright.
"""
import math
from pathlib import Path

from PIL import Image
from playwright.sync_api import sync_playwright

INK, VERMILION, WARM_WHITE = '#18201F', '#E94B35', '#FAF9F6'
ROOT = Path(__file__).resolve().parents[2]
APPS = ROOT / 'apps'

# The stopwatch in base units, around the ring's centre: ring radius 214, lines 47
# wide, the arc 300 out from 91° to 46°, the hand 140 long at 45°. Its box is 561
# high, and its middle 43 above the ring's centre.
HEIGHT, LIFT = 561, 43


def svg(size: int, share: float, background: str | None) -> str:
    """The icon [size] px square, the stopwatch [share] of its height."""
    f = share * size / HEIGHT
    cx, cy = size / 2, size / 2 + LIFT * f
    w = 47 * f
    arc = 300 * f
    sx, sy = cx + arc * math.cos(math.radians(91)), cy - arc * math.sin(math.radians(91))
    ex, ey = cx + arc * math.cos(math.radians(46)), cy - arc * math.sin(math.radians(46))
    hand = 140 * f / math.sqrt(2)
    back = f'<rect width="{size}" height="{size}" fill="{background}"/>' if background else ''
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 {size} {size}">{back}'
        f'<circle cx="{cx}" cy="{cy}" r="{214 * f}" fill="none" stroke="{INK}" stroke-width="{w}"/>'
        f'<path d="M{sx} {sy} A{arc} {arc} 0 0 1 {ex} {ey}" fill="none" stroke="{VERMILION}" stroke-width="{w}" stroke-linecap="round"/>'
        f'<line x1="{cx}" y1="{cy}" x2="{cx + hand}" y2="{cy - hand}" stroke="{VERMILION}" stroke-width="{w}" stroke-linecap="round"/>'
        '</svg>'
    )


# (file, size, share of the height, background or None for transparent)
TILE, MASKABLE, ALONE = 0.69, 0.58, 0.92
targets: list[tuple[Path, int, float, str | None]] = []
for app in ['employee_mobile', 'terminal']:
    res = APPS / app / 'android/app/src/main/res'
    for folder, size in [('mdpi', 48), ('hdpi', 72), ('xhdpi', 96), ('xxhdpi', 144), ('xxxhdpi', 192)]:
        targets.append((res / f'mipmap-{folder}/ic_launcher.png', size, TILE, WARM_WHITE))
ios = APPS / 'employee_mobile/ios/Runner/Assets.xcassets'
for png in sorted((ios / 'AppIcon.appiconset').glob('*.png')):
    points, scale = png.stem.removeprefix('Icon-App-').split('@')
    size = round(float(points.split('x')[0]) * int(scale.removesuffix('x')))
    targets.append((png, size, TILE, WARM_WHITE))  # iOS icons have no transparency
for name, size in [('LaunchImage.png', 160), ('LaunchImage@2x.png', 320), ('LaunchImage@3x.png', 480)]:
    targets.append((ios / 'LaunchImage.imageset' / name, size, ALONE, None))
for app in ['admin_web', 'employee_web']:
    web = APPS / app / 'web'
    targets += [
        (web / 'favicon.png', 64, ALONE, None),
        (web / 'icons/Icon-192.png', 192, TILE, WARM_WHITE),
        (web / 'icons/Icon-512.png', 512, TILE, WARM_WHITE),
        (web / 'icons/Icon-maskable-192.png', 192, MASKABLE, WARM_WHITE),
        (web / 'icons/Icon-maskable-512.png', 512, MASKABLE, WARM_WHITE),
    ]

with sync_playwright() as p:
    browser = p.chromium.launch(channel='msedge')
    page = browser.new_page(device_scale_factor=1)
    for path, size, share, background in targets:
        page.set_viewport_size({'width': size, 'height': size})
        page.set_content(f'<html><body style="margin:0;background:transparent">{svg(size, share, background)}</body></html>')
        page.locator('svg').screenshot(path=str(path), omit_background=background is None)
        if background:  # opaque: no alpha channel (the App Store refuses one)
            Image.open(path).convert('RGB').save(path)
    browser.close()
print(f'{len(targets)} icons written')
