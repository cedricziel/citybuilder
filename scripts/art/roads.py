"""Road tiles that join their neighbours (capability `iso-art-kit`).

A road tile is drawn over the terrain and is transparent where there is no road. Its connection
mask has four arm bits, one per edge neighbour that is paved (a road, or the town center's
footprint), and four corner bits, set when two adjacent arms are paved and so is the diagonal tile
between them:

    arms:    +u = 1, +v = 2, -u = 4, -v = 8
    corners: (+u,+v) = 16, (-u,+v) = 32, (-u,-v) = 64, (+u,-v) = 128

Arms are bands of one fixed width running from the tile centre to an edge midpoint, so neighbours
meet without a step; a corner fills the quadrant between its arms right up to the shared vertex,
which closes 2 x 2 blocks of road. Corners only exist where the diagonal is paved too, so a filled
quadrant always meets filled quadrants across both of its edges.

Two surfaces: worn earth with gravel and wheel ruts, and cobbles for the plaza ring round the town
center. Both are tile-periodic and lit like the terrain (`art.ground`).

Every sprite also has a `-winter` twin of the same shape: frozen ground, colder and darker, with a
little frost, a thin lip of snow at the outer edge, wheel tracks on single lanes and snow in the
cobble joints.
"""

from __future__ import annotations

import base64
import functools
import io

import numpy as np
from PIL import Image

from art import ground

HALF = 0.24  # half the road's width, in tile units
SOFT = 0.05  # width of the edge fade
ARMS = ((1, (1, 0)), (2, (0, 1)), (4, (-1, 0)), (8, (0, -1)))
CORNERS = ((16, 1, 2), (32, 4, 2), (64, 4, 8), (128, 1, 8))
SURFACES = ("earth", "plaza")
SCALE = 4  # rasterise at 4x the @1x tile, then let rsvg scale down
WINTER = "-winter"
SNOW = np.array([0.85, 0.865, 0.90])


def masks() -> list[int]:
    """Every mask a road can have: any arms, plus any subset of the corners its arms allow."""
    out = []
    for arms in range(16):
        allowed = [bit for bit, a, b in CORNERS if arms & a and arms & b]
        for subset in range(1 << len(allowed)):
            out.append(arms | sum(bit for i, bit in enumerate(allowed) if subset >> i & 1))
    return out


def _uv() -> tuple[np.ndarray, np.ndarray]:
    u = (np.arange(ground.SIZE) + 0.5) / ground.SIZE
    return np.meshgrid(u, u, indexing="ij")


def distance(mask: int, uu: np.ndarray, vv: np.ndarray) -> np.ndarray:
    """Signed distance in tile units to the road edge at points (u, v), negative on the road. Points
    may lie just outside the tile."""
    du, dv = uu - 0.5, vv - 0.5
    dist = np.hypot(du, dv) - HALF
    for bit, (au, av) in ARMS:
        if mask & bit:
            along, across = du * au + dv * av, np.abs(du * av - dv * au)
            dist = np.minimum(dist, np.where(along > 0, across - HALF, np.hypot(du, dv) - HALF))
    for bit, a, b in CORNERS:
        if mask & bit:
            (_, (au, av)), (_, (bu, bv)) = ARMS[[1, 2, 4, 8].index(a)], ARMS[[1, 2, 4, 8].index(b)]
            inside = np.maximum(-(du * au + dv * av), -(du * bu + dv * bv))  # <= 0 inside the quadrant
            dist = np.minimum(dist, inside)
    return dist


def coverage(mask: int, uu: np.ndarray, vv: np.ndarray) -> np.ndarray:
    """Road cover 0..1, faded over `SOFT` at the edge."""
    return np.clip(0.5 - distance(mask, uu, vv) / SOFT, 0, 1)


def _stones() -> np.ndarray:
    """Cobbles: a running-bond grid of rounded stones, 8 x 8 per tile so the pattern repeats per tile.
    1 on a stone's crown, 0 in the joints."""
    uu, vv = _uv()
    rows = 8
    row = np.floor(vv * rows)
    cell_u, cell_v = (uu * rows + 0.5 * (row % 2)) % 1 - 0.5, (vv * rows) % 1 - 0.5
    return np.clip(1 - (np.abs(cell_u) ** 3 + np.abs(cell_v) ** 3) * 9, 0, 1)


@functools.cache
def surface(name: str) -> np.ndarray:
    """Lit, tile-periodic RGB for a road surface."""
    uu, vv = _uv()
    if name == "earth":
        tone = 0.5 + 0.28 * ground.noise("road-earth", 0.35) + 0.12 * ground.noise("road-grit", 0.03, sharp=1.0)
        albedo = ground.mix([(0.44, 0.37, 0.27), (0.57, 0.49, 0.36), (0.68, 0.61, 0.47)], tone)
        gravel = ground.noise("road-gravel", 0.025, sharp=1.0) > 0.55
        albedo[gravel] = (0.64, 0.61, 0.56)
        height = 0.015 * ground.noise("road-bumps", 0.1) + 0.02 * gravel
        return ground.shade(ground.Surface(height, albedo))
    stone = _stones()
    height = 0.05 * np.sqrt(stone)
    tone = 0.5 + 0.25 * ground.noise("cobble-tone", 0.08) + 0.1 * ground.noise("cobble-wear", 0.4)
    albedo = ground.mix([(0.58, 0.52, 0.43), (0.70, 0.63, 0.51), (0.80, 0.73, 0.60)], tone)
    albedo[stone < 0.05] = (0.44, 0.40, 0.33)  # joints
    return ground.shade(ground.Surface(height, albedo))


def _calm(rgb: np.ndarray) -> np.ndarray:
    """Damps the tile-sized blotches of a periodic texture, which read as a repeat over wide paving."""
    cycles = np.fft.fftfreq(ground.SIZE) * ground.SIZE
    keep = np.exp(-((np.hypot(*np.meshgrid(cycles, cycles, indexing="ij")) / 8) ** 2))
    low = np.real(np.fft.ifft2(np.fft.fft2(rgb, axes=(0, 1)) * keep[..., None], axes=(0, 1)))
    mean = rgb.mean((0, 1))
    return mean + (rgb - low) + 0.3 * (low - mean)


def _cold(rgb: np.ndarray, tint: tuple[float, float, float]) -> np.ndarray:
    """Greyer and darker, the grey part tinted."""
    grey, value = 0.55, 0.74
    lum = rgb @ np.array([0.3, 0.59, 0.11])
    return rgb * (1 - grey) * value + lum[..., None] * np.array(tint) * grey * value


@functools.cache
def _frozen(name: str) -> np.ndarray:
    """The frozen surface under its lip and ruts, tile-periodic."""
    if name == "plaza":
        joints = np.clip((0.3 - _stones()) / 0.3, 0, 1)
        return _snowed(_cold(surface(name), (0.95, 0.98, 1.06)), 0.75 * joints)
    frost = np.clip(0.5 + (ground.noise("w-grain", 0.035) - 0.3) / 0.3, 0, 1)
    drift = np.clip(0.5 + (ground.noise("w-patch", 0.5) - 0.2) / 0.6, 0, 1)
    rgb = _snowed(_cold(_calm(surface(name)), (1.02, 0.97, 0.95)), 0.32 * frost)
    return _snowed(rgb, 0.05 * drift)


def _snowed(rgb: np.ndarray, amount: np.ndarray) -> np.ndarray:
    return rgb + (SNOW - rgb) * amount[..., None]


def _ruts(mask: int, u: np.ndarray, v: np.ndarray) -> np.ndarray:
    """Two wheel tracks along a single-width road; none where it widens (any corner) or at a junction."""
    arms = [way for bit, way in ARMS if mask & bit]
    if mask & 0xF0 or not arms:
        return np.zeros_like(u)
    du, dv = u - 0.5, v - 0.5
    across = np.full_like(u, np.inf)
    for au, av in arms:
        across = np.minimum(across, np.where(du * au + dv * av > -0.02, np.abs(du * av - dv * au), np.inf))
    if len(arms) >= 3:
        across = np.where(np.hypot(du, dv) < 0.2, np.inf, across)
    return np.clip(0.5 + (0.028 - np.abs(across - 0.1)) / 0.025, 0, 1)


def winter_colour(mask: int, surface_name: str, u: np.ndarray, v: np.ndarray) -> np.ndarray:
    """RGB of a frozen road at points (u, v). The texture wraps, but ruts and the lip of snow follow
    the point itself, so the bleed past the diamond never copies the far edge's snow."""
    iu, iv = _texels(u, v)
    rgb = _frozen(surface_name)[iu, iv] * (1 - 0.16 * _ruts(mask, u, v))[..., None]
    ragged = ground.noise("w-edge", 0.12)[iu, iv]
    lip = np.clip(0.5 + (0.05 + 0.035 * ragged + distance(mask, u, v)) / 0.03, 0, 1)
    return np.clip(_snowed(rgb, 0.9 * lip), 0, 1)


def _texels(u: np.ndarray, v: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    iu, iv = ((np.mod(c, 1) * ground.SIZE).astype(int) % ground.SIZE for c in (u, v))
    return iu, iv


def tile_image(mask: int, surface_name: str, winter: bool = False) -> Image.Image:
    """The tile at 4x (256 x 128), anchored like terrain, with a 1-point bleed past the diamond."""
    width, height = 64 * SCALE, 32 * SCALE
    ys, xs = np.mgrid[0:height, 0:width]
    sx, sy = (xs + 0.5 - width / 2) / (width / 2), (ys + 0.5) / (height / 2)
    uu, vv = (sx + sy) / 2, (sy - sx) / 2
    bleed = 1 / 32  # one point, in tile units along an edge
    inside = (uu > -bleed) & (uu < 1 + bleed) & (vv > -bleed) & (vv < 1 + bleed)
    dist = distance(mask, uu, vv)
    alpha = np.clip(0.5 - dist / SOFT, 0, 1) * inside
    # Wear: the crown is trodden lighter, the verges darker where grass and mud meet the road.
    trodden = np.clip(-dist / HALF, 0, 1)
    if winter:
        rgb = winter_colour(mask, surface_name, uu, vv) * (0.9 + 0.12 * trodden)[..., None]
    else:
        rgb = surface(surface_name)[_texels(uu, vv)] * (0.86 + 0.2 * trodden)[..., None]
    rgba = np.concatenate([np.clip(rgb, 0, 1), alpha[..., None]], axis=-1)
    return Image.fromarray((rgba * 255 + 0.5).astype(np.uint8), "RGBA")


def svg(mask: int, surface_name: str, winter: bool = False) -> str:
    buffer = io.BytesIO()
    tile_image(mask, surface_name, winter).save(buffer, format="PNG", optimize=True)
    uri = "data:image/png;base64," + base64.b64encode(buffer.getvalue()).decode()
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" width="64" height="32" viewBox="0 0 64 32">\n'
        f'<image width="64" height="32" href="{uri}"/>\n</svg>\n'
    )


def name(mask: int, surface_name: str) -> str:
    return f"building-road-c{mask}" if surface_name == "earth" else f"building-road-plaza-c{mask}"


def sources() -> dict[str, str]:
    """Every road sprite: each mask on each surface, the base sprite (a straight +u/-u road, the
    build rail's icon) and three construction stages, each with its winter twin."""
    shapes = {name(mask, s): (mask, s) for s in SURFACES for mask in masks()}
    shapes["building-road"] = (1 | 4, "earth")
    for stage, mask in enumerate((0, 1 | 4, 1 | 4)):
        shapes[f"building-road-constructing-{stage}"] = (mask, "earth")
    return {
        stem + suffix: svg(mask, surface_name, winter=bool(suffix))
        for stem, (mask, surface_name) in shapes.items()
        for suffix in ("", WINTER)
    }


def is_winter(sprite: str) -> bool:
    """Whether a sprite or file name is a winter road."""
    return sprite.startswith("building-road") and sprite.split("@")[0].removesuffix(".png").endswith(WINTER)
