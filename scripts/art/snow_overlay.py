"""Cut winter's snow out of snowed renders, as overlays to lay over summer's sprites.

usage: python -m art.snow_overlay <summer-raw-dir> <winter-raw-dir> <resources-dir>

The winter directory holds `isokit render --snow` output, the summer one the ordinary render of the
same recipes. Each winter `<name>[@2x].png` becomes `<name>-snow[@2x].png`, clear wherever snow changed
nothing and wherever the building's animation moves, so the overlay never covers a turning part. It goes
into the snow atlas of its age (`Snow.atlas`, `SnowModern.atlas`), which the renderer picks by the same
rule. The overlay of a recipe that goes away stays until it is deleted by hand.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

from PIL import Image, ImageChops

from art import atlas

# Per channel, out of 255: below the first a difference is render noise, from the second it is all snow.
NOISE, FULL = 10, 24
# As `Age` in CityCore; a name without one is packed in the plain atlas.
AGES = ("antiquity", "medieval", "renaissance", "industrial", "modern")


def atlas_name(stem: str) -> str:
    """The atlas of the overlay for the sprite `stem`, as `SnowArt.atlasName` in CityRender2D."""
    parts = stem.split("-")
    return "Snow" + next((age.capitalize() for age in AGES if age in parts), "") + ".atlas"


def difference(first: Image.Image, second: Image.Image) -> Image.Image:
    """How much of `second` differs from `first`, as a mask."""
    red, green, blue = ImageChops.difference(first.convert("RGB"), second.convert("RGB")).split()
    largest = ImageChops.lighter(ImageChops.lighter(red, green), blue)
    return largest.point(lambda v: 0 if v <= NOISE else 255 if v >= FULL else round(255 * (v - NOISE) / (FULL - NOISE)))


def cut(summer: Image.Image, winter: Image.Image, frames: list[Image.Image] | None = None) -> Image.Image:
    """The snow of `winter` over `summer`; `frames` are summer's animation frames."""
    winter = winter.convert("RGBA")
    if winter.size != summer.size:
        raise ValueError(f"winter is {winter.size}, summer {summer.size}")
    alpha = ImageChops.multiply(difference(summer, winter), winter.getchannel("A"))
    for frame in frames or []:
        alpha = ImageChops.multiply(alpha, ImageChops.invert(difference(summer, frame)))
    overlay = winter.copy()
    overlay.putalpha(alpha)
    return overlay


def overlays(summer: Path, winter: Path, resources: Path) -> list[Path]:
    """Writes the overlay of every sprite in `winter`; returns the paths written."""
    written = []
    for source in sorted(winter.glob("*.png")):
        stem, suffix = source.stem.removesuffix("@2x"), "@2x" if source.stem.endswith("@2x") else ""
        moving = re.compile(re.escape(stem) + r"-operational-\d+" + suffix)
        frames = [Image.open(p).convert("RGBA") for p in sorted(summer.glob("*.png")) if moving.fullmatch(p.stem)]
        with Image.open(summer / source.name) as base, Image.open(source) as snowed:
            overlay = cut(base.convert("RGBA"), snowed, frames)
        dest = resources / atlas_name(stem) / f"{stem}-snow{suffix}.png"
        dest.parent.mkdir(parents=True, exist_ok=True)
        atlas.save_indexed(overlay, dest)
        written.append(dest)
    return written


def main(argv: list[str]) -> int:
    if len(argv) != 3:
        print(__doc__.strip(), file=sys.stderr)
        return 2
    written = overlays(*map(Path, argv))
    print(f"[art.snow_overlay] {len(written)} overlay(s) written")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
