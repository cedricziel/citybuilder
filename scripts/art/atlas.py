"""Atlas routing and the indexed PNG writer shared by every art step."""

from __future__ import annotations

import os
import re
import tempfile
from pathlib import Path

from PIL import Image

from art import roads

# Mirrors `SpriteAtlasRouting.kitAtlasName` in CityRender2D. Every art-kit render lives here:
# SpriteKit filters a whole atlas page with one mode, and kit art is linear while the legacy pixel
# art in the other atlases stays nearest (design D7). Every raw render, terrain transitions
# included, comes from a migrated brief, so its stem must be in
# `TextureFiltering.kitRenderedStems`; the CityRender2D test "every committed atlas PNG sits in
# the atlas its name routes to" fails otherwise.
KIT_ATLAS = "Kit"


# Mirrors `WinterRoad.atlasName`: held only for winter, so apart from the Kit atlas.
ROAD_SNOW_ATLAS = "SnowRoads"
SHORE_SNOW_ATLAS = "SnowShore"
# Mirrors `BirdArt.atlasName`: a page of their own, so the birds and their shadows batch.
BIRD_ATLAS = "Birds"


# Mirrors `DecorArt`: pages of their own, held only while a town has decorations, and winter's only in winter.
DECOR_ATLAS = "Decor"
DECOR_SNOW_ATLAS = "SnowDecor"
WINTER_DECOR = re.compile(r"decor-.+-winter(@2x)?\.png")


# Mirrors `WinterShore.isWinter`: the beach and surf of winter. A grass shore stays in the Kit atlas
# with the grass it belongs to.
WINTER_SHORE = re.compile(r"terrain-beach(-water-t\d+)?-winter(-\d+)?(@2x)?\.png")


def sprite_path(resources: Path, file_name: str) -> Path:
    """Where a drawn or rendered sprite is committed."""
    folder = ROAD_SNOW_ATLAS if roads.is_winter(file_name) else KIT_ATLAS
    if file_name.startswith("bird-"):
        folder = BIRD_ATLAS
    if file_name.startswith("decor-"):
        folder = DECOR_SNOW_ATLAS if WINTER_DECOR.fullmatch(file_name) else DECOR_ATLAS
    if WINTER_SHORE.fullmatch(file_name):
        folder = SHORE_SNOW_ATLAS
    return resources / f"{folder}.atlas" / file_name


# IsoKit's soft light leaves faint halos and noise that cost texture memory and page bytes without
# showing: alpha up to this draws as nothing, and the rest rounds to this step.
FAINT_ALPHA = 8
STEP = 4


def is_render(file_name: str) -> bool:
    """Whether IsoKit rendered the sprite; terrain, roads, icons and the lamp light are drawn and stay exact."""
    return not file_name.startswith(("terrain-", "building-road", "good-", "status-", "decor-lamp-light"))


def _round(value: int) -> int:
    return min(255, (value + STEP // 2) // STEP * STEP)


def slim(indexed: Image.Image) -> None:
    """Drops faint alpha and rounds colour and soft alpha in an indexed image's palette, in place."""
    palette = indexed.getpalette("RGBA")
    for at in range(0, len(palette), 4):
        red, green, blue, alpha = palette[at : at + 4]
        if alpha <= FAINT_ALPHA:
            palette[at : at + 4] = [0, 0, 0, 0]
        else:
            palette[at : at + 4] = [_round(red), _round(green), _round(blue), 255 if alpha == 255 else _round(alpha)]
    indexed.putpalette(palette, rawmode="RGBA")


def save_indexed(image: Image.Image, dest: Path) -> None:
    """Optimized 256-colour indexed PNG, alpha kept as tRNS by libimagequant (spec: Committed PNGs
    are indexed-mode and optimized). Written beside `dest` and renamed over it, so a reader never
    sees a half-written file."""
    indexed = image.convert("RGBA").quantize(colors=256, method=Image.Quantize.LIBIMAGEQUANT, dither=Image.Dither.NONE)
    if is_render(dest.name):
        slim(indexed)
    dest.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=dest.parent, prefix=f".{dest.name}.", delete=False) as tmp:
        tmp_path = Path(tmp.name)
    try:
        indexed.save(tmp_path, format="PNG", optimize=True)
        tmp_path.chmod(0o644)
        os.replace(tmp_path, dest)
    finally:
        tmp_path.unlink(missing_ok=True)
