"""The soft oval shadow under a bird, as SVG. The birds themselves are IsoKit renders (`bird-*`)."""

from __future__ import annotations

NAME = "bird-shadow"


def sources() -> dict[str, str]:
    svg = (
        '<svg xmlns="http://www.w3.org/2000/svg" width="16" height="8" viewBox="0 0 16 8">\n'
        '<defs><radialGradient id="soft"><stop offset="0.35" stop-color="#000"/>'
        '<stop offset="1" stop-color="#000" stop-opacity="0"/></radialGradient></defs>\n'
        '<ellipse cx="8" cy="4" rx="8" ry="4" fill="url(#soft)"/>\n</svg>\n'
    )
    return {NAME: svg}
