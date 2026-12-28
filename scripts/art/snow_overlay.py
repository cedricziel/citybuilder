"""Cut winter's snow out of snowed renders, as overlays to lay over summer's sprites.

usage: python -m art.snow_overlay <summer-raw-dir> <winter-raw-dir> <resources-dir>

The winter directory holds `isokit render --snow` output, the summer one the ordinary render of the
same recipes. Each winter `<name>[@2x].png` becomes `<name>-snow[@2x].png`, clear wherever snow changed
nothing and wherever the building's animation moves, so the overlay never covers a turning part. It goes
into the snow atlas of its age (`Snow.atlas`, `SnowModern.atlas`), which the renderer picks by the same
rule. The overlay of a recipe that goes away stays until it is deleted by hand.

Where a moving part is in one frame it is gone in another, so what the overlay leaves clear for the
animation would show summer's ground. A building that loses more than a few pixels that way also gets
patches, `<picture>-patch-snow`, for its still and each frame: the snow of that picture alone which the
overlay lacks. The renderer lays the patch of the frame on screen over the overlay.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops

from art import atlas

# Per channel, out of 255: below the first a difference is render noise, from the second it is all snow.
NOISE, FULL = 10, 24
# Solid pixels at @1x the overlay may lack under some picture before a building gets patches.
PATCH_FROM = 16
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


def patch(summer: Image.Image, winter: Image.Image, overlay: Image.Image, moving: Image.Image) -> Image.Image:
    """The snow of one picture that `overlay` lacks, within the `moving` mask, so that the overlay with
    the patch over it covers as much as the picture's own cut would."""
    own = cut(summer, winter)
    want, have = (np.asarray(image.getchannel("A"), dtype=np.float32) / 255 for image in (own, overlay))
    # a over b covers a + b(1 - a); solving for b, or edges part-covered twice would show summer through.
    alpha = np.clip((want - have) / np.maximum(1 - have, 1 / 255), 0, 1)
    own.putalpha(ImageChops.multiply(Image.fromarray(np.round(alpha * 255).astype(np.uint8), "L"), moving))
    return own


def solid(image: Image.Image) -> int:
    return sum(image.getchannel("A").histogram()[129:])


def rgba(path: Path) -> Image.Image:
    with Image.open(path) as image:
        return image.convert("RGBA")


def overlays(summer: Path, winter: Path, resources: Path) -> list[Path]:
    """Writes the overlay of every sprite in `winter`; returns the paths written."""
    written = []

    def save(image: Image.Image, stem: str, picture: str, suffix: str) -> None:
        dest = resources / atlas_name(stem) / f"{picture}-snow{suffix}.png"
        dest.parent.mkdir(parents=True, exist_ok=True)
        atlas.save_indexed(image, dest)
        written.append(dest)

    for source in sorted(winter.glob("*.png")):
        stem, suffix = source.stem.removesuffix("@2x"), "@2x" if source.stem.endswith("@2x") else ""
        if re.search(r"-operational-\d+$", stem):
            continue  # a frame of the building before it
        moving = re.compile(re.escape(stem) + r"-operational-\d+" + suffix)
        names = [p.stem.removesuffix("@2x") for p in sorted(summer.glob("*.png")) if moving.fullmatch(p.stem)]
        frames = [rgba(summer / f"{name}{suffix}.png") for name in names]
        base, snowed = rgba(summer / source.name), rgba(source)
        overlay = cut(base, snowed, frames)
        save(overlay, stem, stem, suffix)
        # A building without a moving part has no winter frames: its frames are its still.
        if not frames or not all((winter / f"{name}{suffix}.png").exists() for name in names):
            continue
        moved = Image.new("L", base.size)
        for frame in frames:
            moved = ImageChops.lighter(moved, difference(base, frame))
        moved = moved.point(lambda v: 255 if v else 0)
        patches = [
            (name, patch(picture, rgba(winter / f"{name}{suffix}.png"), overlay, moved))
            for name, picture in zip([stem, *names], [base, *frames])
        ]
        scale = 2 if suffix else 1
        if max(solid(image) for _, image in patches) > PATCH_FROM * scale * scale:
            for name, image in patches:
                save(image, stem, f"{name}-patch", suffix)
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
