"""Select the CI jobs a change's files need.

Reads changed paths (one per line, from `git diff --no-renames
--name-only` of a PR against its base) on stdin and prints GitHub step
outputs. It only ever sees an ordinary PR: ci.yml selects everything
itself for every other run (see its "Select jobs" step).

- Docs only (`openspec/`, `.claude/`, `playtests/`, top-level `*.md` but
  README.md): no code jobs.
- A file under `Packages/<P>/` affects P and every package that depends
  on P, directly or transitively, per the `.package(path:)` entries in
  each `Packages/*/Package.swift`. CityCore affects every package:
  GameDataGen writes CityCore's generated sources. CityUI's
  `GameData.xcstrings` is GameDataGen output too, so it also selects
  GameDataGen and its `gamedata-check`.
- A file under `Packages/<P>/Tests/` runs P's tests alone: nothing
  builds on a package's tests.
- `design/web/` (the React recreation of the HUD, which the app does
  not use) and `.design-sync/` (its design-system previews) select only
  the web build. So do the art it inlines (`Resources/*.atlas/`, the
  sprite catalog, the SVG goods icons, the macOS app icon); that art
  also selects whatever else the rules here give it.
- `Tools/IsoKit/`, `scripts/art/` and `scripts/tests/`: the sprite job,
  which runs their tests. No package or app reads them.
- `scripts/audio/` and `Resources/Audio/`: the audio render check on
  Linux, the sprite job (its pytest renders them again on macOS), and
  CityAudio as if its sources had changed.
- `Apps/`: the app builds, and CityUI's tests, which read the app
  sources. An app icon also runs the sprite job's pytest.
- A test or a job that reads a file from outside its own package also
  runs when that file changes (`CITYUI_READS`, `SPRITE_READS`).
- Anything else (`project.yml`, the rest of `Resources/` and
  `scripts/`, `CLI/`, the Makefile, workflows, any new folder) selects
  everything.

The app builds run when a package listed under `packages:` in
`project.yml` is affected. The gamedata fixture build runs when
GameDataGen or a package `scripts/check-gamedata-fixture-build.sh`
builds is affected. Linux determinism runs for CityCore or GameDataGen;
the macOS-vs-Linux comparison needs the CityCore test job's output, so
it runs for CityCore only. The web build runs for the paths above, and
when everything is selected without a diff.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from dataclasses import dataclass, replace
from pathlib import Path

# README.md is not docs-only: SpritesPipelineCutoverTests reads it.
DOCS_ONLY = re.compile(r"^(openspec/|\.claude/|playtests/|(?!README\.md$)[^/]+\.md$)")
PACKAGE_CALL = re.compile(r"\.package\(([^)]*)\)")
LOCAL_DEPENDENCY = re.compile(r'\s*path:\s*"\.\./([^"/]+)"\s*')
# The web build's own sources and the design-system previews it
# typechecks, and what gen-sprites.mjs inlines into its bundle: the sprite
# atlases, the footprints in the sprite catalog, the SVG goods icons and
# the app icon.
WEB_BUILD = re.compile(
    r"^(design/web/|\.design-sync/|Resources/[^/]+\.atlas/|Resources/Sprites\.style/catalog/"
    r"|scripts/art/goods_icons\.py$|Apps/CitybuilderMac/Assets\.xcassets/AppIcon\.appiconset/)"
)
WEB_ONLY = re.compile(r"^(design/web/|\.design-sync/)")
# Outside Packages/, only these folders are known to need less than
# everything. Before adding one, check what else reads it: tests walking
# up from `#filePath`, app build phases, package resources, symlinks.
SPRITE_SOURCES = re.compile(r"^(Tools/IsoKit|scripts/art|scripts/tests)/")
AUDIO_SOURCES = re.compile(r"^(scripts/audio|Resources/Audio)/")
APP_SOURCES = re.compile(r"^Apps/")
# What the package graph does not show. CityUI: PlaytestKitTests and
# ShellWiringTests read the app sources and the playtester agents,
# TapSafeControlsTests reads CityAudio's sources.
CITYUI_READS = re.compile(r"^(Apps/|\.claude/(agents|skills/playtest)/|Packages/CityAudio/Sources/)")
# The sprite pytest: the app icons and two game sources.
SPRITE_READS = re.compile(
    r"^(Apps/[^/]+/Assets\.xcassets/App ?Icon"
    r"|Packages/CityRender2D/Sources/CityRender2D/ChimneySmoke\.swift$"
    r"|Packages/CityCore/Sources/CityCore/Generated/Good\+Generated\.swift$)"
)
# Files GameDataGen writes outside its own package.
GAMEDATA_OUTPUTS = re.compile(r"^Packages/CityUI/Sources/CityUI/Resources/GameData\.xcstrings$")
FIXTURE_PACKAGES = re.compile(r"^for package in ([^;]+); do$", re.M)


@dataclass(frozen=True)
class Jobs:
    packages: list[str]
    apps: bool
    sprites: bool
    gamedata_fixture: bool
    determinism_linux: bool
    determinism_compare: bool
    audio: bool
    web: bool

    def github_output(self) -> str:
        def flag(value: bool) -> str:
            return "true" if value else "false"

        return "\n".join([
            f"packages={json.dumps(self.packages)}",
            f"apps={flag(self.apps)}",
            f"sprites={flag(self.sprites)}",
            f"gamedata_fixture={flag(self.gamedata_fixture)}",
            f"determinism_linux={flag(self.determinism_linux)}",
            f"determinism_compare={flag(self.determinism_compare)}",
            f"audio={flag(self.audio)}",
            f"web={flag(self.web)}",
        ]) + "\n"


def _local_dependencies(manifest: Path) -> set[str]:
    """The packages a manifest's `.package(path: "../X")` entries name.

    Raises on any other form of a local dependency rather than dropping
    an edge, which would deselect the dependent's tests."""
    uses = set()
    for args in PACKAGE_CALL.findall(manifest.read_text(encoding="utf-8")):
        if "path:" not in args:
            continue
        match = LOCAL_DEPENDENCY.fullmatch(args)
        if match is None:
            raise ValueError(
                f"{manifest.parent.name}: cannot read `.package({args})`; "
                'write it as `.package(path: "../Name")`'
            )
        uses.add(match.group(1))
    return uses


def dependencies(root: Path) -> dict[str, set[str]]:
    """Each package's direct local dependencies."""
    graph = {
        manifest.parent.name: _local_dependencies(manifest)
        for manifest in (root / "Packages").glob("*/Package.swift")
    }
    for name, uses in graph.items():
        if unknown := uses - graph.keys():
            raise ValueError(f"{name} depends on unknown packages: {sorted(unknown)}")
    return graph


def app_packages(root: Path) -> set[str]:
    """Packages the Xcode project links, from `project.yml`'s `packages:`."""
    text = (root / "project.yml").read_text(encoding="utf-8")
    block = re.search(r"^packages:\n((?:[ \t].*\n|\n)*)", text, re.M)
    if block is None:
        raise ValueError("project.yml has no top-level packages: section")
    return set(re.findall(r"^  ([A-Za-z0-9_]+):", block.group(1), re.M))


def fixture_packages(root: Path) -> set[str]:
    text = (root / "scripts" / "check-gamedata-fixture-build.sh").read_text(encoding="utf-8")
    match = FIXTURE_PACKAGES.search(text)
    if match is None:
        raise ValueError("check-gamedata-fixture-build.sh: no `for package in ...` loop")
    return set(match.group(1).split()) | {"GameDataGen"}


def everything(root: Path) -> Jobs:
    return Jobs(
        packages=sorted(dependencies(root)),
        apps=True,
        sprites=True,
        gamedata_fixture=True,
        determinism_linux=True,
        determinism_compare=True,
        audio=True,
        web=True,
    )


def select(changed: list[str], root: Path) -> Jobs:
    graph = dependencies(root)
    if not changed:
        return everything(root)
    web = any(WEB_BUILD.match(path) for path in changed)

    sources: set[str] = set()  # packages whose dependents run too
    tested: set[str] = set()  # packages whose tests alone run
    apps = sprites = audio = False
    for path in changed:
        if CITYUI_READS.match(path):
            tested.add("CityUI")
        if DOCS_ONLY.match(path) or WEB_ONLY.match(path):
            continue
        sprites = sprites or bool(SPRITE_READS.match(path))
        parts = path.split("/")
        if parts[0] == "Packages" and len(parts) > 2 and parts[1] in graph:
            if len(parts) > 3 and parts[2] == "Tests":
                tested.add(parts[1])
                continue
            sources.add(parts[1])
            if GAMEDATA_OUTPUTS.match(path):
                sources.add("GameDataGen")
        elif SPRITE_SOURCES.match(path):
            sprites = True
        elif AUDIO_SOURCES.match(path):
            sources.add("CityAudio")
            audio = sprites = True
        elif APP_SOURCES.match(path):
            apps = True
        else:
            return replace(everything(root), web=web)

    affected = set(graph) if "CityCore" in sources else set(sources)
    while True:
        dependents = {name for name, uses in graph.items() if uses & affected} - affected
        if not dependents:
            break
        affected |= dependents
    packages = affected | tested
    return Jobs(
        packages=sorted(packages),
        apps=apps or bool(affected & app_packages(root)),
        sprites=sprites,
        # The fixture build copies its pack from GameDataGen's tests.
        gamedata_fixture=bool(affected & fixture_packages(root)) or "GameDataGen" in tested,
        determinism_linux=bool(packages & {"CityCore", "GameDataGen"}),
        determinism_compare="CityCore" in packages,
        audio=audio,
        web=web,
    )


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parent.parent)
    args = parser.parse_args(argv)
    jobs = select([line for line in sys.stdin.read().splitlines() if line], args.root)
    sys.stdout.write(jobs.github_output())
    return 0


if __name__ == "__main__":
    sys.exit(main())
