"""Which CI jobs a set of changed files selects."""

from __future__ import annotations

import json
import re
from dataclasses import replace
from pathlib import Path

import pytest

import select_ci_jobs
from select_ci_jobs import select

ALL_PACKAGES = [
    "CityAudio", "CityCore", "CityPersistence", "CityRender2D",
    "CityRender3D", "CityUI", "GameDataGen",
]
APP_PACKAGES = [p for p in ALL_PACKAGES if p != "GameDataGen"]


@pytest.fixture
def repo(tmp_path: Path) -> Path:
    """A repository whose package graph matches the real one."""
    deps = {
        "CityCore": [],
        "CityPersistence": ["CityCore"],
        "CityUI": ["CityCore", "CityPersistence", "CityRender2D"],
        "CityRender2D": ["CityCore"],
        "CityRender3D": ["CityCore"],
        "CityAudio": ["CityCore", "CityPersistence", "CityUI"],
        "GameDataGen": [],
    }
    for name, uses in deps.items():
        package = tmp_path / "Packages" / name
        package.mkdir(parents=True)
        lines = ",\n".join(f'        .package(path: "../{u}")' for u in uses)
        (package / "Package.swift").write_text(
            f'let package = Package(\n    name: "{name}",\n    dependencies: [\n{lines}\n    ]\n)\n'
        )
    linked = "".join(f"  {n}:\n    path: Packages/{n}\n" for n in APP_PACKAGES)
    (tmp_path / "project.yml").write_text(f"name: X\npackages:\n{linked}\ntargets:\n  App:\n    type: application\n")
    (tmp_path / "scripts").mkdir()
    (tmp_path / "scripts" / "check-gamedata-fixture-build.sh").write_text(
        "for package in CityCore CityUI CityRender2D; do\n    rsync\ndone\n"
    )
    return tmp_path


def test_a_cityaudio_change_runs_cityaudio_and_the_cityui_tests_that_read_it(repo: Path) -> None:
    jobs = select(["Packages/CityAudio/Sources/CityAudio/Mixer.swift"], repo)

    assert jobs.packages == ["CityAudio", "CityUI"]  # TapSafeControlsTests reads its sources
    assert jobs.apps
    assert not jobs.sprites
    assert not jobs.gamedata_fixture
    assert not jobs.determinism_linux
    assert not jobs.determinism_compare


def test_a_citycore_change_runs_everything_but_the_sprite_pytest(repo: Path) -> None:
    jobs = select(["Packages/CityCore/Sources/CityCore/Tick.swift"], repo)

    assert jobs.packages == ALL_PACKAGES
    assert jobs.apps
    assert jobs.gamedata_fixture
    assert jobs.determinism_linux
    assert jobs.determinism_compare
    assert not jobs.sprites


def test_a_dependency_change_runs_its_transitive_dependents(repo: Path) -> None:
    jobs = select(["Packages/CityUI/Sources/CityUI/HUD.swift"], repo)

    assert jobs.packages == ["CityAudio", "CityUI"]
    assert jobs.gamedata_fixture


def test_a_gamedatagen_change_skips_the_apps_and_the_macos_determinism(repo: Path) -> None:
    jobs = select(["Packages/GameDataGen/Sources/gamedata-gen/main.swift"], repo)

    assert jobs.packages == ["GameDataGen"]
    assert not jobs.apps
    assert jobs.gamedata_fixture
    assert jobs.determinism_linux
    assert not jobs.determinism_compare


def test_a_game_data_catalog_change_runs_the_gamedata_check(repo: Path) -> None:
    jobs = select(["Packages/CityUI/Sources/CityUI/Resources/GameData.xcstrings"], repo)

    assert jobs.packages == ["CityAudio", "CityUI", "GameDataGen"]
    assert jobs.determinism_linux


def test_a_docs_only_change_runs_no_code_jobs(repo: Path) -> None:
    jobs = select([
        "CHANGELOG.md",
        "openspec/specs/x/spec.md",
        ".claude/notes.md",
        "playtests/2026-12-24-release.md",
        "playtests/2026-12-24-release/01-first-hint.png",
    ], repo)

    assert jobs.packages == []
    assert not (jobs.apps or jobs.sprites or jobs.gamedata_fixture)
    assert not (jobs.determinism_linux or jobs.determinism_compare)
    assert not (jobs.audio or jobs.web)


@pytest.mark.parametrize("path", [
    "project.yml",
    "CLI/citybuilder-cli/main.swift",
    "Tools/L10nCheck/Package.swift",
    "Tools/SomethingNew/tool.py",
    "Resources/Sprites.style/world.md",
    "scripts/check-coverage.sh",
    "Makefile",
    ".github/workflows/ci.yml",
    "Packages/README.md",
    # SpritesPipelineCutoverTests reads it.
    "README.md",
])
def test_a_change_outside_the_packages_runs_everything(repo: Path, path: str) -> None:
    jobs = select([path, "Packages/CityAudio/Sources/CityAudio/Mixer.swift"], repo)

    assert jobs == replace(select_ci_jobs.everything(repo), web=False)
    assert jobs.packages == ALL_PACKAGES
    assert jobs.apps and jobs.sprites and jobs.gamedata_fixture
    assert jobs.determinism_linux and jobs.determinism_compare
    assert jobs.audio
    assert not jobs.web


def test_a_rename_across_packages_runs_both_sides(repo: Path) -> None:
    # `git diff --no-renames` lists a move as a delete plus an add.
    jobs = select([
        "Packages/CityRender3D/Sources/CityRender3D/Camera.swift",
        "Packages/CityPersistence/Sources/CityPersistence/Camera.swift",
    ], repo)

    assert jobs.packages == ["CityAudio", "CityPersistence", "CityRender3D", "CityUI"]


def test_no_changed_files_runs_everything(repo: Path) -> None:
    assert select([], repo) == select_ci_jobs.everything(repo)


def test_the_output_is_github_output_lines(repo: Path) -> None:
    lines = select(["Packages/CityAudio/Package.swift"], repo).github_output().splitlines()

    assert "sprites=false" in lines
    assert "audio=false" in lines
    assert "apps=true" in lines
    packages = next(line for line in lines if line.startswith("packages="))
    assert json.loads(packages.removeprefix("packages=")) == ["CityAudio"]


@pytest.mark.parametrize("declaration", [
    '.package(name: "CityCore", path: "../CityCore")',
    '.package(path: "../CityCore/")',
    ".package(path: corePath)",
])
def test_a_local_dependency_the_parser_cannot_read_fails(repo: Path, declaration: str) -> None:
    manifest = repo / "Packages" / "CityUI" / "Package.swift"
    manifest.write_text(manifest.read_text().replace('.package(path: "../CityCore")', declaration))

    with pytest.raises(ValueError, match="CityUI"):
        select(["Packages/CityUI/Sources/CityUI/HUD.swift"], repo)


def test_a_remote_dependency_is_not_a_local_edge(repo: Path) -> None:
    manifest = repo / "Packages" / "GameDataGen" / "Package.swift"
    manifest.write_text(manifest.read_text().replace(
        "dependencies: [\n", 'dependencies: [\n        .package(url: "https://github.com/jpsim/Yams.git", exact: "6.2.2")\n'
    ))

    assert select(["Packages/GameDataGen/Package.swift"], repo).packages == ["GameDataGen"]


def test_a_dependency_on_an_unknown_package_fails(repo: Path) -> None:
    manifest = repo / "Packages" / "CityUI" / "Package.swift"
    manifest.write_text(manifest.read_text().replace("../CityCore", "../Gone"))

    with pytest.raises(ValueError, match="Gone"):
        select(["Packages/CityUI/Sources/CityUI/HUD.swift"], repo)


def test_the_real_manifests_parse() -> None:
    root = Path(__file__).resolve().parents[2]

    assert select(["Packages/CityPersistence/Package.swift"], root).packages == [
        "CityAudio", "CityPersistence", "CityUI",
    ]
    assert select(["Packages/CityCore/Package.swift"], root).packages == sorted(
        p.parent.name for p in (root / "Packages").glob("*/Package.swift")
    )


def test_a_web_change_runs_only_the_web_build(repo: Path) -> None:
    for path in [
        "design/web/src/Hud.tsx",
        "design/web/package.json",
        "design/web/scripts/gen-sprites.mjs",
        ".design-sync/previews/Inspector.tsx",
    ]:
        jobs = select([path], repo)

        assert jobs.web
        assert jobs.packages == []
        assert not (jobs.apps or jobs.sprites or jobs.gamedata_fixture or jobs.audio)
        assert not (jobs.determinism_linux or jobs.determinism_compare)


def test_a_web_change_beside_a_package_change_runs_both(repo: Path) -> None:
    jobs = select(["design/web/src/Hud.tsx", "Packages/CityRender3D/Sources/CityRender3D/Camera.swift"], repo)

    assert jobs.web
    assert jobs.packages == ["CityRender3D"]


def test_a_web_change_beside_a_non_package_change_still_runs_everything(repo: Path) -> None:
    jobs = select(["design/web/src/Hud.tsx", "Makefile"], repo)

    assert jobs == select_ci_jobs.everything(repo)  # web included


@pytest.mark.parametrize("path", [
    "Resources/Buildings.atlas/building-house.png",
    "Resources/Sprites.style/catalog/town.md",
])
def test_inlined_art_runs_the_web_build_and_everything_else(repo: Path, path: str) -> None:
    jobs = select([path], repo)

    assert jobs == select_ci_jobs.everything(repo)
    assert jobs.web


@pytest.mark.parametrize("path", [
    "Packages/CityAudio/Sources/CityAudio/Mixer.swift",
    "Resources/Audio/click.wav",
    "Makefile",
    "CHANGELOG.md",
])
def test_other_changes_skip_the_web_build(repo: Path, path: str) -> None:
    assert not select([path], repo).web


def test_no_changed_files_runs_the_web_build_too(repo: Path) -> None:
    assert select([], repo).web


def test_the_output_has_a_web_flag(repo: Path) -> None:
    assert "web=true" in select(["design/web/src/a.ts"], repo).github_output().splitlines()
    assert "web=false" in select(["Makefile"], repo).github_output().splitlines()


def test_the_workflow_selects_everything_with_the_same_outputs() -> None:
    root = Path(__file__).resolve().parents[2]
    workflow = (root / ".github" / "workflows" / "ci.yml").read_text(encoding="utf-8")
    # Only select_all(): the step echoes other outputs (test_matrix) too.
    body = re.search(r"^ +select_all\(\) \{\n(.*?)^ +\}$", workflow, re.M | re.S)
    assert body is not None, "ci.yml has no select_all() function"
    shell_keys = re.findall(r'echo "([a-z_]+)=', body.group(1))
    output = select_ci_jobs.everything(root).github_output()

    assert shell_keys == [line.split("=", 1)[0] for line in output.splitlines()]


def only(jobs: select_ci_jobs.Jobs) -> set[str]:
    """What a selection turns on: package names and flag names."""
    flags = {name for name, value in vars(jobs).items() if value is True}
    return flags | set(jobs.packages)


@pytest.mark.parametrize("path", [
    "Tools/IsoKit/Sources/IsoKitCore/Recipe.swift",
    "scripts/art/roads.py",
    "scripts/tests/test_art_roads.py",
])
def test_an_art_tool_change_runs_only_the_sprites_job(repo: Path, path: str) -> None:
    assert only(select([path], repo)) == {"sprites"}


def test_the_inlined_goods_icons_also_run_the_web_build(repo: Path) -> None:
    assert only(select(["scripts/art/goods_icons.py"], repo)) == {"sprites", "web"}


@pytest.mark.parametrize("path", [
    "scripts/audio/generate.py",
    # The pytest job renders the sounds again on macOS and compares them.
    "Resources/Audio/click.wav",
])
def test_an_audio_change_runs_the_audio_checks_cityaudio_and_the_apps(repo: Path, path: str) -> None:
    assert only(select([path], repo)) == {"CityAudio", "audio", "sprites", "apps"}


def test_an_app_change_builds_the_apps_and_runs_the_cityui_tests_that_read_them(repo: Path) -> None:
    assert only(select(["Apps/CitybuilderiOS/AppView.swift"], repo)) == {"CityUI", "apps"}


@pytest.mark.parametrize("path", [
    "Apps/CitybuilderMac/Assets.xcassets/AppIcon.appiconset/icon-256.png",
    "Apps/CitybuilderTV/Assets.xcassets/App Icon & Top Shelf Image.brandassets/Contents.json",
])
def test_an_app_icon_change_also_runs_its_pytest_and_the_web_build(repo: Path, path: str) -> None:
    jobs = select([path], repo)

    assert {"CityUI", "apps", "sprites"} <= only(jobs) <= {"CityUI", "apps", "sprites", "web"}


def test_a_test_only_change_runs_that_package_without_its_dependents(repo: Path) -> None:
    jobs = select(["Packages/CityRender2D/Tests/CityRender2DTests/CameraTests.swift"], repo)

    assert only(jobs) == {"CityRender2D"}


def test_a_citycore_test_change_keeps_both_determinism_platforms(repo: Path) -> None:
    jobs = select(["Packages/CityCore/Tests/CityCoreTests/TickTests.swift"], repo)

    assert only(jobs) == {"CityCore", "determinism_linux", "determinism_compare"}


def test_a_gamedatagen_test_change_still_builds_the_fixture_pack(repo: Path) -> None:
    # scripts/check-gamedata-fixture-build.sh copies a pack from these tests.
    jobs = select(["Packages/GameDataGen/Tests/Fixtures/fixture-pack.yaml"], repo)

    assert only(jobs) == {"GameDataGen", "gamedata_fixture", "determinism_linux"}


@pytest.mark.parametrize("path, readers", [
    # CityUI's PlaytestKitTests reads the playtester agents and their skill.
    (".claude/agents/playtester-chaos.md", {"CityUI"}),
    (".claude/skills/playtest/SKILL.md", {"CityUI"}),
    # The sprite pytest reads these two game sources.
    ("Packages/CityRender2D/Sources/CityRender2D/ChimneySmoke.swift",
     {"CityRender2D", "CityUI", "CityAudio", "apps", "gamedata_fixture", "sprites"}),
])
def test_a_file_another_job_reads_selects_that_job_too(repo: Path, path: str, readers: set[str]) -> None:
    assert only(select([path], repo)) == readers


def test_the_generated_goods_also_run_the_sprite_pytest(repo: Path) -> None:
    assert select(["Packages/CityCore/Sources/CityCore/Generated/Good+Generated.swift"], repo).sprites


def test_a_mixed_change_runs_the_union(repo: Path) -> None:
    jobs = select([
        "Tools/IsoKit/Package.swift",
        "Apps/Shared/App.swift",
        "Packages/CityRender3D/Tests/CityRender3DTests/CameraTests.swift",
        "Packages/CityAudio/Tests/CityAudioTests/MixerTests.swift",
        "openspec/specs/x/spec.md",
    ], repo)

    assert only(jobs) == {"sprites", "apps", "CityUI", "CityRender3D", "CityAudio"}


def test_one_unknown_path_among_narrow_ones_runs_everything(repo: Path) -> None:
    jobs = select(["scripts/art/roads.py", "Apps/Shared/App.swift", "Somewhere/new.txt"], repo)

    assert jobs == replace(select_ci_jobs.everything(repo), web=False)


@pytest.mark.parametrize("path", [
    "scripts/art/roads.py",
    "Resources/Sprites.style/catalog/terrain-grass.md",
    "Resources/Kit.atlas/terrain-grass-beach-t3.png",
])
def test_an_svg_source_brief_or_png_change_runs_the_sprites_job(repo: Path, path: str) -> None:
    # The sprites job compares the SVG-rendered PNGs with their generators (`make sprites-svg-verify`).
    assert select([path], repo).sprites
