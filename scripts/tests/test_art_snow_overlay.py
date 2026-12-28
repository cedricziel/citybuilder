"""Winter's snow is cut out of a snowed render by comparing it with summer's (#867)."""

from __future__ import annotations

from PIL import Image

from art import snow_overlay

WALL = (120, 90, 60, 255)
SNOW = (235, 238, 245, 255)


def sprite(*patches):
    """An 8x8 wall with `(x, y, colour)` pixels painted over it."""
    image = Image.new("RGBA", (8, 8), WALL)
    for x, y, colour in patches:
        image.putpixel((x, y), colour)
    return image


def test_overlay_keeps_only_what_the_snow_changed():
    cut = snow_overlay.cut(sprite(), sprite((1, 1, SNOW)))
    assert cut.getpixel((1, 1)) == SNOW
    assert cut.getpixel((4, 4))[3] == 0


def test_overlay_ignores_render_noise():
    noisy = (125, 94, 63, 255)
    assert snow_overlay.cut(sprite(), sprite((2, 2, noisy))).getbbox(alpha_only=True) is None


def test_overlay_leaves_moving_parts_uncovered():
    sail = (20, 20, 20, 255)
    cut = snow_overlay.cut(sprite(), sprite((1, 1, SNOW), (5, 5, SNOW)), frames=[sprite((5, 5, sail))])
    assert cut.getpixel((1, 1))[3] == 255
    assert cut.getpixel((5, 5))[3] == 0


def test_overlay_stays_inside_the_snowed_sprite():
    clear = (0, 0, 0, 0)
    assert snow_overlay.cut(sprite(), sprite((3, 3, clear))).getpixel((3, 3))[3] == 0


def test_writes_one_overlay_per_snowed_still(tmp_path):
    summer, winter, out = tmp_path / "summer", tmp_path / "winter", tmp_path / "out"
    summer.mkdir()
    winter.mkdir()
    for suffix in ("", "@2x"):
        sprite().save(summer / f"building-mill{suffix}.png")
        sprite((5, 5, (20, 20, 20, 255))).save(summer / f"building-mill-operational-1{suffix}.png")
        sprite((1, 1, SNOW), (5, 5, SNOW)).save(winter / f"building-mill{suffix}.png")

    written = snow_overlay.overlays(summer, winter, out)

    assert sorted(p.name for p in written) == ["building-mill-snow.png", "building-mill-snow@2x.png"]
    with Image.open(out / "Snow.atlas" / "building-mill-snow@2x.png") as image:
        assert image.mode == "P"
        overlay = image.convert("RGBA")
    assert overlay.getpixel((1, 1))[3] == 255
    assert overlay.getpixel((5, 5))[3] == 0


def test_overlays_are_packed_by_age():
    assert snow_overlay.atlas_name("building-house") == "Snow.atlas"
    assert snow_overlay.atlas_name("building-house-tier2-modern-east-asian") == "SnowModern.atlas"
    assert snow_overlay.atlas_name("building-house-antiquity") == "SnowAntiquity.atlas"
