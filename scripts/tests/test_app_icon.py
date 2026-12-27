"""The app icon: three layers composed from the IsoKit house, written to every platform's asset catalog."""

from __future__ import annotations

from pathlib import Path

import numpy as np
import pytest
from PIL import Image

from art import app_icon

REPO = Path(__file__).resolve().parents[2]


def _house() -> Image.Image:
    """A stand-in for the 8x render: a 2x2 cell (1536 x 1152) with an opaque block over the footprint."""
    house = Image.new("RGBA", (1536, 1152), (0, 0, 0, 0))
    house.paste((180, 60, 40, 255), (400, 300, 1136, 1100))
    return house


def test_layers_stack_into_an_opaque_icon() -> None:
    layers = app_icon.compose(_house(), (0.5, 0.25))
    assert np.asarray(layers.back.getchannel("A")).min() == 255
    assert np.asarray(layers.flat().getchannel("A")).min() == 255
    # The plot and the house leave the sky's corners to the back layer.
    for layer in (layers.middle, layers.front):
        assert layer.getpixel((0, 0))[3] == 0


def test_the_plot_is_meadow() -> None:
    """The plot's top face carries the game's lit grass, so it is green and not one flat colour."""
    middle = np.asarray(app_icon.plot((app_icon.N, app_icon.N)).convert("RGB"), dtype=float)
    cx, by, half = app_icon.PLOT
    face = middle[round(by - half * 0.6) : round(by - half * 0.4), cx - 60 : cx + 60]
    r, g, b = face.reshape(-1, 3).mean(axis=0)
    assert g > r and g > b
    assert face.std() > 2


def test_the_chimney_anchor_comes_from_the_game() -> None:
    x, y = app_icon.chimney_anchor(REPO)
    assert 0 < x < 1 and 0 < y < 1


def test_every_icon_is_written(tmp_path: Path) -> None:
    app_icon.write(app_icon.compose(_house(), (0.5, 0.25)), tmp_path)
    ios = Image.open(tmp_path / "Apps/CitybuilderiOS/Assets.xcassets/AppIcon.appiconset/icon-1024.png")
    assert ios.size == (1024, 1024) and ios.mode == "RGB"  # App Store Connect rejects an alpha channel
    for size in (16, 32, 64, 128, 256, 512, 1024):
        mac = Image.open(tmp_path / f"Apps/CitybuilderMac/Assets.xcassets/AppIcon.appiconset/icon-{size}.png")
        assert mac.size == (size, size)
        assert mac.getpixel((0, 0))[3] == 0  # the rounded rect leaves its corners clear
    brand = tmp_path / "Apps/CitybuilderTV/Assets.xcassets/App Icon & Top Shelf Image.brandassets"
    for layer, mode in (("back", "RGB"), ("middle", "RGBA"), ("front", "RGBA")):
        name = layer.capitalize()
        small = Image.open(brand / f"App Icon.imagestack/{name}.imagestacklayer/Content.imageset/{layer}-400x240@2x.png")
        store = Image.open(brand / f"App Icon - App Store.imagestack/{name}.imagestacklayer/Content.imageset/{layer}-1280x768@1x.png")
        assert (small.size, small.mode) == ((800, 480), mode)  # only the back layer is opaque
        assert (store.size, store.mode) == ((1280, 768), mode)
    shelf = Image.open(brand / "Top Shelf Image Wide.imageset/top-shelf-2320x720@2x.png")
    assert (shelf.size, shelf.mode) == ((4640, 1440), "RGB")


def test_tvos_art_stays_inside_the_safe_zone(tmp_path: Path) -> None:
    """tvOS crops and scales the stack on focus, so the plot, the house and its smoke keep 10% clear."""
    app_icon.write(app_icon.compose(_house(), (0.5, 0.25)), tmp_path)
    brand = tmp_path / "Apps/CitybuilderTV/Assets.xcassets/App Icon & Top Shelf Image.brandassets"
    stacks = {
        "App Icon.imagestack": "400x240@2x",
        "App Icon - App Store.imagestack": "1280x768@1x",
    }
    for stack, size in stacks.items():
        layers = [
            Image.open(brand / f"{stack}/{name.capitalize()}.imagestacklayer/Content.imageset/{name}-{size}.png")
            for name in ("middle", "front")
        ]
        width, height = layers[0].size
        left, top, right, bottom = app_icon.visible_bounds(*layers)
        assert left >= 0.1 * width - 1 and right <= 0.9 * width + 1
        assert top >= 0.1 * height - 1 and bottom <= 0.9 * height + 1


def test_the_real_house_and_its_smoke_fit_the_master() -> None:
    """Nothing in the front layer is cut off by the master's top edge, so the tvOS fit has whole smoke."""
    render = REPO / ".build/art/app-icon/building-house-tier2@8x.png"
    if not render.exists():
        pytest.skip("run `make app-icon` first")
    front = app_icon.compose(Image.open(render).convert("RGBA"), app_icon.chimney_anchor(REPO)).front
    _, top, _, _ = app_icon.visible_bounds(front)
    assert top > 0


def test_a_faint_halo_round_the_house_does_not_move_the_plot() -> None:
    """The richer render's shadow fades out to the edges of its cell; the tvOS fit must not follow it."""
    haloed = Image.new("RGBA", (1664, 1152), (0, 0, 0, 24))
    haloed.alpha_composite(_house(), (64, 0))
    plain = app_icon.compose(_house(), (0.5, 0.25))
    halo = app_icon.compose(haloed, (0.5, 0.25))
    for size in ((400, 240), (1920, 720)):
        before, after = app_icon.safe_fit(plain, *size)[0], app_icon.safe_fit(halo, *size)[0]
        assert before.tobytes() == after.tobytes()
