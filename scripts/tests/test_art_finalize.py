"""Raw renders become indexed atlas PNGs (design D8)."""

from __future__ import annotations

from pathlib import Path

from PIL import Image

from art import atlas, finalize


def test_finalize_writes_indexed_pngs_into_the_kit_atlas(tmp_path: Path) -> None:
    raw, resources = tmp_path / "raw", tmp_path / "Resources"
    raw.mkdir()
    Image.new("RGBA", (128, 112), (120, 80, 50, 255)).save(raw / "building-house.png")
    Image.new("RGBA", (256, 224), (120, 80, 50, 255)).save(raw / "building-house@2x.png")
    Image.new("RGBA", (64, 32), (90, 140, 60, 255)).save(raw / "terrain-grass-beach-t3.png")
    written = finalize.finalize(raw, resources)
    assert sorted(p.relative_to(resources).as_posix() for p in written) == [
        "Kit.atlas/building-house.png",
        "Kit.atlas/building-house@2x.png",
        "Kit.atlas/terrain-grass-beach-t3.png",
    ]
    for path in written:
        assert Image.open(path).mode == "P"


def test_finalize_with_nothing_to_do_writes_nothing(tmp_path: Path) -> None:
    raw = tmp_path / "raw"
    raw.mkdir()
    assert finalize.finalize(raw, tmp_path / "Resources") == []
    assert not (tmp_path / "Resources").exists()


def test_alpha_survives_quantization(tmp_path: Path) -> None:
    image = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    image.putpixel((3, 3), (200, 100, 50, 255))
    dest = tmp_path / "Buildings.atlas" / "building-x.png"
    atlas.save_indexed(image, dest)
    back = Image.open(dest).convert("RGBA")
    assert back.getpixel((0, 0))[3] == 0
    assert back.getpixel((3, 3))[3] == 255


def quantized(colours: list[tuple[int, int, int, int]]) -> Image.Image:
    image = Image.new("RGBA", (len(colours), 1))
    image.putdata(colours)
    return image


def test_renders_drop_faint_alpha_and_round_to_steps_of_four(tmp_path: Path) -> None:
    raw, resources = tmp_path / "raw", tmp_path / "Resources"
    raw.mkdir()
    quantized([(90, 80, 70, 8), (101, 82, 71, 255), (101, 82, 71, 9), (255, 254, 1, 255)]).save(raw / "building-x.png")
    finalize.finalize(raw, resources)
    back = Image.open(resources / "Kit.atlas" / "building-x.png").convert("RGBA")
    assert [back.getpixel((x, 0)) for x in range(4)] == [
        (0, 0, 0, 0),
        (100, 84, 72, 255),
        (100, 84, 72, 8),
        (255, 255, 0, 255),
    ]


def test_drawn_art_keeps_its_exact_colours(tmp_path: Path) -> None:
    raw, resources = tmp_path / "raw", tmp_path / "Resources"
    raw.mkdir()
    pixels = [(101, 82, 71, 5), (101, 82, 71, 255)]
    for name in ("terrain-grass", "building-road-c3", "good-wood", "status-fire", "decor-lamp-light"):
        quantized(pixels).save(raw / f"{name}.png")
    for path in finalize.finalize(raw, resources):
        back = Image.open(path).convert("RGBA")
        assert [back.getpixel((x, 0)) for x in range(2)] == pixels, path.name


def test_birds_and_their_shadow_go_into_an_atlas_of_their_own(tmp_path: Path) -> None:
    raw = tmp_path / "raw"
    raw.mkdir()
    for name in ("bird-rook-ne-0.png", "bird-shadow@2x.png"):
        Image.new("RGBA", (16, 8), (10, 10, 10, 255)).save(raw / name)
    written = finalize.finalize(raw, tmp_path / "Resources")
    assert {path.parent.name for path in written} == {"Birds.atlas"}


def test_decorations_go_into_an_atlas_of_their_own_and_winter_apart(tmp_path: Path) -> None:
    raw = tmp_path / "raw"
    raw.mkdir()
    for name in ("decor-tree.png", "decor-paving-c3@2x.png", "decor-tree-winter.png", "decor-paving-c3-winter@2x.png"):
        Image.new("RGBA", (16, 8), (10, 10, 10, 255)).save(raw / name)
    written = finalize.finalize(raw, tmp_path / "Resources")
    assert sorted(path.relative_to(tmp_path / "Resources").as_posix() for path in written) == [
        "Decor.atlas/decor-paving-c3@2x.png",
        "Decor.atlas/decor-tree.png",
        "SnowDecor.atlas/decor-paving-c3-winter@2x.png",
        "SnowDecor.atlas/decor-tree-winter.png",
    ]


def test_a_rook_gets_a_faint_light_rim_and_a_gull_none(tmp_path: Path) -> None:
    raw = tmp_path / "raw"
    raw.mkdir()
    for name in ("bird-rook-e-0@2x.png", "bird-gull-e-0@2x.png"):
        image = Image.new("RGBA", (8, 8), (0, 0, 0, 0))
        image.paste((30, 28, 28, 255), (3, 3, 5, 5))
        image.save(raw / name)
    finalize.finalize(raw, tmp_path / "Resources")
    folder = tmp_path / "Resources" / "Birds.atlas"
    rook, gull = (Image.open(folder / f"bird-{kind}-e-0@2x.png").convert("RGBA") for kind in ("rook", "gull"))
    red, _, _, alpha = rook.getpixel((2, 3))
    assert red > 180 and 0 < alpha < 128
    assert gull.getpixel((2, 3))[3] == 0
