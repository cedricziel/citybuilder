"""What ci.yml's own shell steps do, run as the workflow runs them."""

from __future__ import annotations

import json
import os
import shutil
import subprocess
import textwrap
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
WORKFLOW = ROOT / ".github" / "workflows" / "ci.yml"


def step_script(name: str) -> str:
    """The `run: |` block of the step called `name`."""
    lines = WORKFLOW.read_text(encoding="utf-8").splitlines()
    step = next(i for i, line in enumerate(lines) if line.strip() == f"- name: {name}")
    run = next(i for i in range(step, len(lines)) if lines[i].strip() == "run: |")
    indent = len(lines[run]) - len(lines[run].lstrip())
    body = []
    for line in lines[run + 1:]:
        if line.strip() and len(line) - len(line.lstrip()) <= indent:
            break
        body.append(line)
    return textwrap.dedent("\n".join(body))


def bash(script: str, cwd: Path, **env: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        ["bash", "-e", "-c", script], cwd=cwd, capture_output=True, text=True,
        env={"PATH": os.environ["PATH"], **env},
    )


@pytest.fixture
def pr_checkout(tmp_path: Path) -> tuple[Path, str]:
    """A repository with one commit past `base`, touching CityRender3D only."""
    repo = tmp_path / "repo"
    for source in [
        "project.yml", "scripts/select_ci_jobs.py", "scripts/check-gamedata-fixture-build.sh",
        *(str(m.relative_to(ROOT)) for m in ROOT.glob("Packages/*/Package.swift")),
    ]:
        (repo / source).parent.mkdir(parents=True, exist_ok=True)
        shutil.copy(ROOT / source, repo / source)

    def git(*args: str) -> str:
        return subprocess.run(
            ["git", "-c", "user.name=ci", "-c", "user.email=ci@invalid", "-c", "commit.gpgsign=false", *args],
            cwd=repo, check=True, capture_output=True, text=True,
        ).stdout.strip()

    git("init", "-q")
    git("add", ".")
    git("commit", "-qm", "base")
    base = git("rev-parse", "HEAD")
    changed = repo / "Packages/CityRender3D/Sources/CityRender3D/Camera.swift"
    changed.parent.mkdir(parents=True)
    changed.write_text("// changed\n")
    git("add", ".")
    git("commit", "-qm", "change")
    return repo, base


def selected(checkout: tuple[Path, str], event: str, head_ref: str = "") -> dict[str, str]:
    repo, base = checkout
    output = repo.parent / "output"
    result = bash(
        step_script("Select jobs from the changed files"), repo,
        EVENT_NAME=event, HEAD_REF=head_ref, PR_BASE_SHA=base,
        RUNNER_TEMP=str(repo.parent), GITHUB_OUTPUT=str(output),
    )
    assert result.returncode == 0, result.stderr
    return dict(line.split("=", 1) for line in output.read_text().splitlines())


def test_a_pull_request_runs_what_its_files_need(pr_checkout: tuple[Path, str]) -> None:
    jobs = selected(pr_checkout, "pull_request", "feat/camera")

    assert json.loads(jobs["packages"]) == ["CityRender3D"]
    assert jobs["sprites"] == "false"


@pytest.mark.parametrize("event, head_ref", [
    ("push", ""),
    ("schedule", ""),
    ("workflow_dispatch", ""),
    ("pull_request", "release-please--branches--main--components--citybuilder"),
])
def test_main_the_release_pr_and_full_runs_run_everything(
    pr_checkout: tuple[Path, str], event: str, head_ref: str
) -> None:
    jobs = selected(pr_checkout, event, head_ref)

    assert len(json.loads(jobs["packages"])) == 7
    assert {jobs[flag] for flag in ("apps", "sprites", "gamedata_fixture", "determinism_linux",
                                    "determinism_compare", "audio", "web")} == {"true"}
