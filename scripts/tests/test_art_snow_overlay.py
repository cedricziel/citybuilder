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
        sprite((1, 1, SNOW), (5, 5, (20, 20, 20, 255))).save(winter / f"building-mill-operational-1{suffix}.png")

    written = snow_overlay.overlays(summer, winter, out)

    assert sorted(p.name for p in written) == ["building-mill-snow.png", "building-mill-snow@2x.png"]
    with Image.open(out / "Snow.atlas" / "building-mill-snow@2x.png") as image:
        assert image.mode == "P"
        overlay = image.convert("RGBA")
    assert overlay.getpixel((1, 1))[3] == 255
    assert overlay.getpixel((5, 5))[3] == 0


def test_a_part_that_moves_gets_a_patch_for_every_picture(tmp_path, monkeypatch):
    monkeypatch.setattr(snow_overlay, "PATCH_FROM", 4)
    summer, winter, out = tmp_path / "summer", tmp_path / "winter", tmp_path / "out"
    summer.mkdir()
    winter.mkdir()
    crate = (20, 20, 20, 255)
    low = [(x, y, crate) for x in range(8) for y in (6, 7)]
    high = [(x, y, crate) for x in range(8) for y in (0, 1)]
    snow = [(x, y, SNOW) for x in range(8) for y in range(8)]
    # The still has the crate low; its one frame has it high.
    for name, parts in (("building-port", low), ("building-port-operational-0", high)):
        sprite(*parts).save(summer / f"{name}.png")
        sprite(*snow, *parts).save(winter / f"{name}.png")

    written = snow_overlay.overlays(summer, winter, out)

    assert sorted(p.name for p in written) == [
        "building-port-operational-0-patch-snow.png",
        "building-port-patch-snow.png",
        "building-port-snow.png",
    ]
    def alpha(name, at):
        with Image.open(out / "Snow.atlas" / f"{name}.png") as image:
            return image.convert("RGBA").getpixel(at)[3]

    # Under the frame the crate's rest spot is snowed, and the crate itself stays clear.
    assert alpha("building-port-snow", (0, 7)) == 0
    assert alpha("building-port-operational-0-patch-snow", (0, 7)) == 255
    assert alpha("building-port-operational-0-patch-snow", (0, 0)) == 0
    assert alpha("building-port-patch-snow", (0, 0)) == 255
    assert alpha("building-port-patch-snow", (0, 7)) == 0


def test_overlay_and_patch_together_cover_as_much_as_the_picture_alone():
    def alpha(value):
        image = sprite((0, 0, SNOW)).copy()
        image.putalpha(value)
        return image

    patch = snow_overlay.patch(sprite(), sprite((0, 0, SNOW)), alpha(128), Image.new("L", (8, 8), 255))
    over = patch.getpixel((0, 0))[3]
    assert abs((128 + over * (255 - 128) / 255) - 255) <= 1


def test_overlays_are_packed_by_age():
    assert snow_overlay.atlas_name("building-house") == "Snow.atlas"
    assert snow_overlay.atlas_name("building-house-tier2-modern-east-asian") == "SnowModern.atlas"
    assert snow_overlay.atlas_name("building-house-antiquity") == "SnowAntiquity.atlas"
