"""Validate the generated launcher resources without an Android build."""
import unittest
import xml.etree.ElementTree as ET

import numpy as np
from PIL import Image

import generate_launcher_icons as icons


class LauncherIconsTest(unittest.TestCase):
    def test_source_has_transparent_margin_and_visible_artwork(self):
        with Image.open(icons.SOURCE) as image:
            self.assertEqual(image.mode, "RGBA")
            self.assertEqual(image.width, image.height)
            self.assertEqual(image.getchannel("A").getextrema(), (0, 255))
            self.assertEqual(image.getpixel((0, 0))[3], 0)

    def test_density_dimensions_and_adaptive_safe_circle(self):
        for bucket, (legacy_size, adaptive_size) in icons.DENSITIES.items():
            with self.subTest(bucket=bucket):
                folder = icons.RES / f"mipmap-{bucket}"
                with Image.open(folder / "ic_launcher.png") as image:
                    self.assertEqual(image.size, (legacy_size, legacy_size))
                    self.assertEqual(image.getpixel((0, 0))[3], 0)
                    self.assertEqual(image.getpixel(
                        (legacy_size // 2, legacy_size // 2))[3], 255)
                with Image.open(folder / "ic_launcher_foreground.png") as image:
                    self.assertEqual(image.size, (adaptive_size, adaptive_size))
                    alpha = np.asarray(image.getchannel("A"))
                    y, x = np.where(alpha > icons.ALPHA_CUTOFF)
                    self.assertGreater(len(x), 0)
                    center = (adaptive_size - 1) / 2
                    radius = np.sqrt((x - center) ** 2 + (y - center) ** 2)
                    self.assertLessEqual(radius.max(), adaptive_size * 33 / 108)

    def test_android_layers_and_matching_background(self):
        attr = "{http://schemas.android.com/apk/res/android}"
        adaptive = ET.parse(
            icons.RES / "mipmap-anydpi-v26/ic_launcher.xml").getroot()
        self.assertEqual(
            adaptive.find("foreground").get(attr + "drawable"),
            adaptive.find("monochrome").get(attr + "drawable"))
        background = ET.parse(
            icons.RES / "drawable/ic_launcher_background.xml").getroot()
        gradient = background.find("gradient")
        self.assertEqual(tuple(
            gradient.get(attr + name)
            for name in ("startColor", "centerColor", "endColor")),
            icons.BACKGROUND_COLORS)


if __name__ == "__main__":
    unittest.main()
