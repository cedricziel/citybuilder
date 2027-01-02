"""The light of a street lamp at night, as SVG: a pool on the ground and a halo round the lantern. The map adds it
over the night shade, so black would show nothing and the picture carries only light."""

from __future__ import annotations

NAME = "decor-lamp-light"
# The lamp stands on the middle of its tile. Each culture's lantern hangs `(across, up)` points from there, as
# `Tools/IsoKit` builds it: the pool stays on the tile, the halo follows the lantern. The cell's bottom centre is
# the middle of the pool's front edge.
WIDTH, HEIGHT, POOL = 160, 96, 40
LANTERNS = {
    "": (0, 29),
    "-mediterranean": (0, 23),
    "-east-asian": (4, 19),
    "-middle-eastern": (0, 23),
}


def _svg(across: float, up: float) -> str:
    middle, ground = WIDTH / 2, HEIGHT - POOL
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{WIDTH}" height="{HEIGHT}" viewBox="0 0 {WIDTH} {HEIGHT}">\n'
        '<defs><radialGradient id="pool"><stop offset="0" stop-color="#ffa144" stop-opacity="0.62"/>'
        '<stop offset="0.45" stop-color="#ff9a3c" stop-opacity="0.3"/><stop offset="1" stop-color="#ff9030" stop-opacity="0"/></radialGradient>\n'
        '<radialGradient id="halo"><stop offset="0" stop-color="#ffe0a0" stop-opacity="0.95"/>'
        '<stop offset="0.3" stop-color="#ffbe64" stop-opacity="0.5"/><stop offset="1" stop-color="#ffa040" stop-opacity="0"/></radialGradient></defs>\n'
        f'<ellipse cx="{middle:g}" cy="{ground}" rx="{WIDTH / 2:g}" ry="{POOL}" fill="url(#pool)"/>\n'
        f'<circle cx="{middle + across:g}" cy="{ground - up:g}" r="18" fill="url(#halo)"/>\n</svg>\n'
    )


def sources() -> dict[str, str]:
    return {NAME + culture: _svg(*lantern) for culture, lantern in LANTERNS.items()}
