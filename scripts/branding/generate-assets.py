#!/usr/bin/env python3
"""Render the Veesta Desk artwork in branding/ into every icon and logo file
the client and server projects need, and install them into the source trees.

    generate-assets.py [--client DIR] [--server DIR] [--only client|server] [--check]

Masters (replace these with official company artwork, keep the file names):
    branding/icons/veestadesk-icon.svg        square colour application icon
    branding/icons/veestadesk-icon-mono.svg   single-colour glyph on transparent
    branding/logos/veestadesk-logo.svg        horizontal logo (icon + wordmark)
    branding/logos/veestadesk-logo-header.svg 1000x286.6 README header

A PNG master may be used instead of an SVG: put a 1024x1024
`veestadesk-icon.png` / `veestadesk-icon-mono.png` next to the SVG and it
takes precedence. Requires rsvg-convert, ImageMagick (`convert`) and png2icns.
The full list of outputs with their sizes is written to
branding/templates/asset-manifest.tsv.
"""
import argparse
import os
import re
import shutil
import subprocess
import sys
import tempfile

WS = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
B = os.path.join(WS, "branding")
ICON_BG = "#2563eb"


def run(*cmd):
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL)


class Renderer:
    def __init__(self, tmp):
        self.tmp = tmp
        self.cache = {}

    def master(self, name, size=1024):
        """PNG of a master at `size` px (PNG master preferred over SVG)."""
        key = (name, size)
        if key in self.cache:
            return self.cache[key]
        out = os.path.join(self.tmp, f"{name}-{size}.png")
        png = os.path.join(B, "icons", f"{name}.png")
        svg = os.path.join(B, "icons", f"{name}.svg")
        if os.path.exists(png):
            run("convert", png, "-resize", f"{size}x{size}", f"PNG32:{out}")
        else:
            run("rsvg-convert", "-w", str(size), "-h", str(size), svg, "-o", out)
        self.cache[key] = out
        return out

    def icon(self, dst, size, flatten=False):
        src = self.master("veestadesk-icon", size)
        if flatten:   # iOS forbids alpha in app icons
            run("convert", src, "-background", ICON_BG, "-alpha", "remove", "-alpha", "off", f"PNG24:{dst}")
        else:
            shutil.copyfile(src, dst)

    def mono(self, dst, size, color, pad=0.0):
        inner = max(1, int(round(size * (1 - 2 * pad))))
        src = self.master("veestadesk-icon-mono", inner)
        run("convert", src, "-fill", color, "-colorize", "100", "-background", "none",
            "-gravity", "center", "-extent", f"{size}x{size}", f"PNG32:{dst}")

    def padded(self, dst, size, scale):
        """Colour icon scaled inside a transparent square (macOS, Android adaptive)."""
        inner = int(round(size * scale))
        src = self.master("veestadesk-icon", inner)
        run("convert", src, "-background", "none", "-gravity", "center", "-extent", f"{size}x{size}", f"PNG32:{dst}")

    def round(self, dst, size):
        src = self.master("veestadesk-icon", size)
        r = size / 2
        run("convert", "-size", f"{size}x{size}", "xc:none", "-fill", "white", "-draw",
            f"circle {r},{r} {r},0.5", os.path.join(self.tmp, "mask.png"))
        run("convert", src, os.path.join(self.tmp, "mask.png"), "-alpha", "off",
            "-compose", "CopyOpacity", "-composite", f"PNG32:{dst}")

    def ico(self, dst, sizes):
        parts = []
        for s in sizes:
            p = os.path.join(self.tmp, f"ico-{s}.png")
            self.icon(p, s)
            parts.append(p)
        run("convert", *parts, dst)

    def icns(self, dst):
        parts = []
        for s in (16, 32, 128, 256, 512, 1024):
            p = os.path.join(self.tmp, f"icns-{s}.png")
            self.padded(p, s, 0.82)
            parts.append(p)
        run("png2icns", dst, *parts)

    def label(self, dst, text, w, h):
        run("convert", "-size", f"{w}x{h}", "xc:none", "-font", "DejaVu-Sans-Bold", "-pointsize", str(int(h * 0.38)),
            "-fill", "white", "-gravity", "center", "-annotate", "0", text, f"PNG32:{dst}")


def client_assets():
    A = []   # (relative path, kind, args, description)
    add = lambda *a: A.append(a)
    add("res/icon.png", "icon", 1024, "master raster icon (flutter_launcher_icons input)")
    add("res/32x32.png", "icon", 32, "Linux/cargo-bundle icon")
    add("res/64x64.png", "icon", 64, "Linux/cargo-bundle icon")
    add("res/128x128.png", "icon", 128, "Linux/cargo-bundle icon")
    add("res/128x128@2x.png", "icon", 256, "hicolor 256x256 icon in deb/rpm")
    add("res/icon.ico", "ico", (16, 20, 24, 32, 40, 48, 64, 96, 256), "Windows executable icon (Rust winres)")
    add("res/tray-icon.ico", "ico", (16, 32), "Windows tray icon")
    add("flutter/windows/runner/resources/app_icon.ico", "ico", (16, 20, 24, 32, 40, 48, 64, 96, 256), "Windows Flutter runner icon")
    add("res/mac-icon.png", "padded", (1024, 0.82), "macOS icon master (padded)")
    add("flutter/macos/Runner/AppIcon.icns", "icns", None, "macOS application icon")
    add("res/mac-tray-dark-x2.png", "mono", (60, "black", 0.08), "macOS menu-bar icon for light menu bars")
    add("res/mac-tray-light-x2.png", "mono", (48, "white", 0.08), "macOS menu-bar icon for dark menu bars")
    add("res/scalable.svg", "svg", "icons/veestadesk-icon.svg", "hicolor scalable icon in deb/rpm")
    add("res/logo.svg", "svg", "icons/veestadesk-icon.svg", "logo used by the legacy UI and docs")
    add("res/design.svg", "svg", "icons/veestadesk-icon.svg", "design source")
    add("flutter/assets/icon.svg", "svg", "icons/veestadesk-icon.svg", "in-app icon (title bar, home page)")
    add("res/logo-header.svg", "svg", "logos/veestadesk-logo-header.svg", "README header")
    add("res/veestadesk-banner.svg", "svg", "logos/veestadesk-logo.svg", "horizontal logo")
    for dpi, launcher, fg, stat in (("mdpi", 48, 108, 24), ("hdpi", 72, 162, 36), ("xhdpi", 96, 216, 48),
                                    ("xxhdpi", 144, 324, 72), ("xxxhdpi", 192, 432, 96)):
        base = f"flutter/android/app/src/main/res/mipmap-{dpi}"
        add(f"{base}/ic_launcher.png", "icon", launcher, "Android legacy launcher icon")
        add(f"{base}/ic_launcher_round.png", "round", launcher, "Android round launcher icon")
        add(f"{base}/ic_launcher_foreground.png", "padded", (fg, 0.56), "Android adaptive icon foreground (safe zone)")
        add(f"{base}/ic_stat_logo.png", "mono", (stat, "white", 0.06), "Android notification icon")
    ios = "flutter/ios/Runner/Assets.xcassets/AppIcon.appiconset"
    for pt, scales in ((20, (1, 2, 3)), (29, (1, 2, 3)), (40, (1, 2, 3)), (60, (2, 3)), (76, (1, 2)), (83.5, (2,)), (1024, (1,))):
        for sc in scales:
            name = f"Icon-App-{pt:g}x{pt:g}@{sc}x.png"
            add(f"{ios}/{name}", "ios", int(round(pt * sc)), "iOS application icon (no alpha)")
    add("fastlane/metadata/android/en-US/images/icon.png", "icon", 256, "store listing icon")
    add("libs/portable/src/res/label.png", "label", ("Veesta Desk", 96, 32), "Windows portable-packer splash label")
    return A


def server_assets():
    A = []
    add = lambda *a: A.append(a)
    for name, size in (("32x32.png", 32), ("128x128.png", 128), ("128x128@2x.png", 256), ("icon.png", 512),
                       ("Square30x30Logo.png", 30), ("Square44x44Logo.png", 44), ("Square71x71Logo.png", 71),
                       ("Square89x89Logo.png", 89), ("Square107x107Logo.png", 107), ("Square142x142Logo.png", 142),
                       ("Square150x150Logo.png", 150), ("Square284x284Logo.png", 284), ("Square310x310Logo.png", 310),
                       ("StoreLogo.png", 50)):
        add(f"ui/icons/{name}", "icon", size, "Windows server GUI (Tauri) icon")
    add("ui/icons/icon.ico", "ico", (16, 24, 32, 48, 64, 256), "Windows server GUI icon")
    add("ui/icons/icon.icns", "icns", None, "server GUI icon (macOS format required by Tauri)")
    return A


def render(r, root, rel, kind, args):
    dst = os.path.join(root, rel)
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    if kind == "icon":
        r.icon(dst, args)
    elif kind == "ios":
        r.icon(dst, args, flatten=True)
    elif kind == "ico":
        r.ico(dst, args)
    elif kind == "icns":
        r.icns(dst)
    elif kind == "padded":
        r.padded(dst, *args)
    elif kind == "round":
        r.round(dst, args)
    elif kind == "mono":
        r.mono(dst, *args)
    elif kind == "label":
        r.label(dst, *args)
    elif kind == "svg":
        shutil.copyfile(os.path.join(B, args), dst)
    else:
        raise SystemExit(f"unknown asset kind {kind}")


def describe(kind, args):
    if kind in ("icon", "ios", "round"):
        return f"PNG {args}x{args}"
    if kind in ("padded",):
        return f"PNG {args[0]}x{args[0]} (artwork at {int(args[1]*100)}%)"
    if kind == "mono":
        return f"PNG {args[0]}x{args[0]} {args[1]} glyph, transparent"
    if kind == "ico":
        return "ICO " + "/".join(str(s) for s in args)
    if kind == "icns":
        return "ICNS 16-1024"
    if kind == "label":
        return f"PNG {args[1]}x{args[2]} white text, transparent"
    return "SVG (copied from branding/%s)" % args


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--client", default=os.path.join(WS, "veestadesk"))
    ap.add_argument("--server", default=os.path.join(WS, "veestadesk-server"))
    ap.add_argument("--only", choices=["client", "server"])
    ap.add_argument("--check", action="store_true", help="only list what would be written")
    args = ap.parse_args()

    for tool in ("rsvg-convert", "convert", "png2icns"):
        if not shutil.which(tool):
            sys.exit(f"missing tool: {tool} (see scripts/setup/install-system-deps.sh)")

    targets = []
    if args.only != "server":
        targets.append(("veestadesk", args.client, client_assets()))
    if args.only != "client":
        targets.append(("veestadesk-server", args.server, server_assets()))

    rows = ["project\tpath\tformat\tpurpose"]
    with tempfile.TemporaryDirectory() as tmp:
        r = Renderer(tmp)
        for project, root, assets in targets:
            if not os.path.isdir(root):
                print(f"skip {project}: {root} not found")
                continue
            for rel, kind, a, desc in assets:
                rows.append(f"{project}\t{rel}\t{describe(kind, a)}\t{desc}")
                if not args.check:
                    render(r, root, rel, kind, a)
            print(f"{project}: {len(assets)} assets {'listed' if args.check else 'written'}")
    if not args.only:
        os.makedirs(os.path.join(B, "templates"), exist_ok=True)
        with open(os.path.join(B, "templates", "asset-manifest.tsv"), "w") as fh:
            fh.write("\n".join(rows) + "\n")


if __name__ == "__main__":
    main()
