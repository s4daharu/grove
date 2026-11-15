#!/usr/bin/env python3
"""Regenerate Android launcher icons from the supplied Work Dial artwork.

Writes to android/app/src/main/res:
  mipmap-*/ic_launcher.png            legacy launcher icon (pre-API-26)
  mipmap-*/ic_launcher_foreground.png adaptive icon foreground (API 26+)

The artwork is centered on a square canvas. The adaptive foreground is scaled
to fit the 66dp safe circle of the 108dp adaptive-icon canvas so no launcher
mask crops it; the indigo background lives in drawable/ic_launcher_background.
Legacy icons preserve the supplied full tile; adaptive icons use mark.png.

Requires pillow and numpy (python3 -m pip install pillow numpy).
"""
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "assets" / "icon" / "icon.png"
MARK = ROOT / "assets" / "icon" / "mark.png"
RES = ROOT / "android" / "app" / "src" / "main" / "res"

# density bucket -> (legacy icon px, adaptive-icon 108dp canvas px)
DENSITIES = {
    "mdpi": (48, 108),
    "hdpi": (72, 162),
    "xhdpi": (96, 216),
    "xxhdpi": (144, 324),
    "xxxhdpi": (192, 432),
}
ALPHA_CUTOFF = 8  # drop stray sub-visible pixels left in the transparent margin
PAD_FRACTION = 0.03  # transparent breathing room added around the artwork
ADAPTIVE_SCALE = 0.58  # circular artwork within the 66dp adaptive safe circle
BACKGROUND_COLORS = ("#404484", "#2B2E64", "#151831")


def load_artwork() -> Image.Image:
    """Load the source art, clean the alpha margin, and center it on a box."""
    image = Image.open(MARK).convert("RGBA")
    pixels = np.asarray(image).copy()
    pixels[pixels[..., 3] < ALPHA_CUTOFF, 3] = 0
    image = Image.fromarray(pixels, "RGBA")
    ys, xs = np.where(np.asarray(image)[..., 3] > 0)
    content = image.crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))
    pad = round(PAD_FRACTION * max(content.size))
    box = Image.new("RGBA", (content.width + 2 * pad, content.height + 2 * pad), (0, 0, 0, 0))
    box.paste(content, (pad, pad))
    return box


def resize_premultiplied(image: Image.Image, size: tuple[int, int]) -> Image.Image:
    """Scale RGBA without dark fringes: blend premultiplied color, not straight."""
    data = np.asarray(image).astype(np.float32) / 255.0
    premultiplied = data[..., :3] * data[..., 3:4]
    channels = [np.asarray(Image.fromarray(premultiplied[..., i], "F").resize(size, Image.LANCZOS))
                for i in range(3)]
    alpha = np.clip(np.asarray(Image.fromarray(data[..., 3], "F").resize(size, Image.LANCZOS)), 0, 1)
    color = np.stack(channels, -1) / np.maximum(alpha[..., None], 1e-6)
    rgba = np.dstack([np.clip(color, 0, 1), alpha])
    return Image.fromarray((rgba * 255 + 0.5).astype(np.uint8), "RGBA")


def compose(artwork: Image.Image, canvas: int, scale: float) -> Image.Image:
    """Center the artwork on a transparent square canvas."""
    factor = scale * canvas / max(artwork.size)
    size = (max(1, round(artwork.width * factor)), max(1, round(artwork.height * factor)))
    scaled = resize_premultiplied(artwork, size)
    out = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    out.alpha_composite(scaled, ((canvas - scaled.width) // 2, (canvas - scaled.height) // 2))
    return out


def main() -> None:
    artwork = load_artwork()
    with Image.open(SOURCE) as image:
        legacy_artwork = image.convert("RGBA")
    for bucket, (legacy_px, adaptive_px) in DENSITIES.items():
        target = RES / f"mipmap-{bucket}"
        target.mkdir(parents=True, exist_ok=True)
        resize_premultiplied(legacy_artwork, (legacy_px, legacy_px)).save(
            target / "ic_launcher.png")
        compose(artwork, adaptive_px, ADAPTIVE_SCALE).save(target / "ic_launcher_foreground.png")
        print(f"mipmap-{bucket}: ic_launcher {legacy_px}px, ic_launcher_foreground {adaptive_px}px")


if __name__ == "__main__":
    main()
