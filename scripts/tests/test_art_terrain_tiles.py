"""Terrain transition tiles (capability `iso-art-kit`, design D6)."""

from __future__ import annotations

import re
import shutil
from pathlib import Path

import pytest
from PIL import Image

from art import ground, svg_sprites, terrain_tiles

needs_rsvg = pytest.mark.skipif(shutil.which("rsvg-convert") is None, reason="rsvg-convert not installed")


@pytest.mark.scenario("Both transition sets are complete")
def test_both_transition_sets_are_complete() -> None:
    names = set(terrain_tiles.sources())
    for pair in ("grass-beach", "beach-water"):
        for mask in range(0, 15):
            assert f"terrain-{pair}-t{mask}" in names
    for season in terrain_tiles.SEASONS:
        assert f"terrain-grass-beach-t0-{season}" in names
    assert "terrain-beach-water-t15" in names
    assert "terrain-grass-beach-t15" not in names


def test_boundary_meets_edges_at_midpoints() -> None:
    """Every interior curve starts and ends on an edge midpoint, pushed out by the bleed."""
    for mask in range(1, 15):
        _, curves = terrain_tiles.region_uv(mask, terrain_tiles.rng_for("grass-beach", mask))
        for curve in curves:
            for end in (curve[1], curve[-2]):  # first and last points inside the bleed
                assert min(abs(end[0] - 0.5) + abs(end[1]), abs(end[0] - 1) + abs(end[1] - 0.5),
                           abs(end[0] - 0.5) + abs(end[1] - 1), abs(end[0]) + abs(end[1] - 0.5)) < 1e-9


def test_a_patch_stays_clear_of_every_edge() -> None:
    for pair, mask in (("grass-beach", 0), ("beach-water", 0), ("beach-water", 15)):
        for u, v in terrain_tiles.patch_uv(terrain_tiles.rng_for(pair, mask)):
            assert 0.1 < u < 0.9 and 0.1 < v < 0.9


def test_a_patch_in_the_sea_has_surf_on_part_of_its_outline_only() -> None:
    """A closed white ring reads as a selection marker; the shallows stay all round."""
    for mask in (0, 15):
        svg = terrain_tiles.sources()[f"terrain-beach-water-t{mask}"]
        surf = re.findall(r'<path d="([^"]*)" stroke="#F4F1E4"', svg)
        assert surf and all("Z" not in d and d.count("M") > 1 for d in surf)
        assert all("Z" in d for d in re.findall(r'<path d="([^"]*)" stroke="#5FA89C"', svg))


def test_generation_is_deterministic() -> None:
    assert terrain_tiles.sources() == terrain_tiles.sources()


N, E, S, W = 1, 2, 4, 8
# Neighbour one column east (+col) sits at (32, 16) and shares our E-S edge with its N-W edge;
# one row south (+row) sits at (-32, 16) and shares our S-W edge with its E-N edge.
NEIGHBOURS = {
    (32, 16): ((E, N), (S, W)),
    (-32, 16): ((W, N), (S, E)),
}


def seam_faults(west: Image.Image, east: Image.Image, offset: tuple[int, int]) -> tuple[int, int]:
    """Gaps (unpainted pixels) and colour jumps along the edge two placed tiles share."""
    dx, dy = offset
    canvas = Image.new("RGBA", (160, 48), (0, 0, 0, 0))
    canvas.alpha_composite(west, (32, 0))
    canvas.alpha_composite(east, (32 + dx, dy))
    sign = 1 if dx > 0 else -1
    gaps, jumps = 0, 0
    for step in range(2, 31):
        x, y = 64 + sign * (32 - step), 16 + step / 2  # canvas point on the shared edge
        if canvas.getpixel((int(x), int(y)))[3] < 255:
            gaps += 1
        inside_west = west.getpixel((int(x) - 32 - sign, int(y - 1)))
        inside_east = east.getpixel((int(x) - 32 - dx + sign, int(y - dy + 1)))
        if sum(abs(a - b) for a, b in zip(inside_west[:3], inside_east[:3])) > 120:
            jumps += 1
    return gaps, jumps


def is_patch(name: str) -> bool:
    return name.split("-")[3:4] in (["t0"], ["t15"])


def tile_sets() -> list[tuple[str, dict[int, list[str]]]]:
    """Per transition set, the tiles for each corner mask: 1..14 are the transitions, 0 and 15 the
    full lower and upper tiles in every variant and frame and the patch tiles, which must join them as
    well."""
    grass_looks = ["", *(f"-{season}" for season in terrain_tiles.SEASONS)]
    sets = []
    for look in grass_looks:
        grass = [f"terrain-grass{look}{variant}{frame}" for variant in ["", *(f"-v{n}" for n in range(1, ground.GRASS_VARIANTS))]
                 for frame in ("", "-0", "-1")]
        masks = {m: [f"terrain-grass-beach-t{m}{look}"] for m in range(1, 15)}
        sand = "terrain-beach-winter" if look == "-winter" else "terrain-beach"
        bare = [sand, f"{sand}-1", f"terrain-grass-beach-t0{look}"]
        sets.append((f"grass-beach{look}", {0: bare, 15: grass, **masks}))
    for look in ("", "-winter"):
        masks = {m: [f"terrain-beach-water-t{m}{look}"] for m in range(1, 15)}
        sea = ["terrain-water", "terrain-water-2", f"terrain-beach-water-t0{look}"]
        sand = [f"terrain-beach{look}", f"terrain-beach{look}-1", f"terrain-beach-water-t15{look}"]
        sets.append((f"beach-water{look}", {0: sea, 15: sand, **masks}))
    return sets


@needs_rsvg
@pytest.mark.scenario("Neighbouring transition tiles join without a seam")
def test_neighbouring_tiles_join_without_a_seam(tmp_path: Path) -> None:
    """Every transition set in every season, and the full tiles in every variant and frame beside them."""
    sources = terrain_tiles.sources()
    svg_sprites.render_sources(sources, tmp_path, scales=(1,))
    tiles = {name: Image.open(tmp_path / f"{name}.png").convert("RGBA") for name in sources}
    checked, faults = 0, []
    for label, by_mask in tile_sets():
        for here in range(16):
            for there in range(16):
                for offset, corners in NEIGHBOURS.items():
                    if any(bool(here & mine) != bool(there & theirs) for mine, theirs in corners):
                        continue
                    # Colour may change along an edge only where the boundary crosses it.
                    crossed = len({bool(here & mine) for mine, _ in corners}) == 2
                    for west in by_mask[here]:
                        for east in by_mask[there]:
                            if here in (0, 15) and there in (0, 15) and not (is_patch(west) or is_patch(east)):
                                continue  # two full tiles: no transition between them
                            # The old snow line is flecks of white on sand, so single samples differ even
                            # where it joins; a band cut off at an edge differs along far more of it.
                            flecks = label == "beach-water-winter"
                            gaps, jumps = seam_faults(tiles[west], tiles[east], offset)
                            checked += 1
                            if gaps or jumps > ((12 if flecks else 6) if crossed else (8 if flecks else 0)):
                                faults.append((label, west, east, offset, gaps, jumps))
    assert checked > 200 * len(tile_sets())
    assert faults == []


def test_every_grass_variant_has_its_seasons_and_frames() -> None:
    names = set(terrain_tiles.sources())
    for season in ("", *(f"-{s}" for s in terrain_tiles.SEASONS)):
        for variant in ("", *(f"-v{n}" for n in range(1, ground.GRASS_VARIANTS))):
            for frame in ("", "-0", "-1"):
                assert f"terrain-grass{season}{variant}{frame}" in names
