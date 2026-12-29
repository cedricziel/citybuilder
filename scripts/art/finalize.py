"""Quantize a directory of raw RGBA renders into the atlas each name belongs to (`art.atlas.sprite_path`).

usage: python -m art.finalize <raw-dir> <resources-dir>
"""

from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageFilter

from art import atlas


# A rook is all but black over dark forest and deep water, so a faint light rim parts it from them.
# Half as strong at @1x, where the one pixel is twice as wide on the bird.
RIM, RIM_STRENGTH = (225, 214, 190), {"@2x": 0.35, "": 0.18}


def rimmed(image: Image.Image, strength: float) -> Image.Image:
    """`image` over a one-pixel light rim round its outline."""
    image = image.convert("RGBA")
    grown = image.getchannel("A").filter(ImageFilter.MaxFilter(3))
    rim = Image.new("RGBA", image.size, (*RIM, 0))
    rim.putalpha(grown.point(lambda v: round(v * strength)))
    rim.alpha_composite(image)
    return rim


def treated(image: Image.Image, name: str) -> Image.Image:
    """The raw render `name` as it goes into its atlas."""
    if not name.startswith("bird-rook-"):
        return image
    return rimmed(image, RIM_STRENGTH["@2x" if "@2x" in name else ""])


def finalize(raw: Path, resources: Path) -> list[Path]:
    """Writes `<resources>/<atlas>.atlas/<file>` for every PNG in `raw`; returns the paths written."""
    written = []
    for source in sorted(raw.glob("*.png")):
        dest = atlas.sprite_path(resources, source.name)
        with Image.open(source) as image:
            atlas.save_indexed(treated(image, source.name), dest)
        written.append(dest)
    return written


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        print(__doc__.strip(), file=sys.stderr)
        return 2
    written = finalize(Path(argv[0]), Path(argv[1]))
    print(f"[art.finalize] {len(written)} atlas PNG(s) written")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
