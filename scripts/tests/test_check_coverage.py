"""Which base check-coverage.sh compares a PR's changed lines with.

`xcrun` and `diff-cover` are replaced by scripts on PATH and the build folder
is faked, so no test here builds anything.
"""

from __future__ import annotations

import os
import re
import subprocess
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "scripts" / "check-coverage.sh"


def git(repo: Path, *args: str) -> str:
    return subprocess.run(
        ["git", "-c", "user.name=t", "-c", "user.email=t@example.invalid", "-c", "commit.gpgsign=false", *args],
        cwd=repo, check=True, capture_output=True, text=True,
    ).stdout.strip()


def commit(repo: Path, message: str) -> str:
    git(repo, "commit", "--allow-empty", "--no-verify", "-m", message)
    return git(repo, "rev-parse", "HEAD")


def stub(path: Path, body: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("#!/bin/sh\n" + body)
    path.chmod(0o755)


@pytest.fixture
def repo(tmp_path: Path) -> Path:
    """A checkout with a finished coverage run and an origin/main."""
    path = tmp_path / "repo"
    path.mkdir()
    git(path, "init", "-q", "-b", "work")
    git(path, "update-ref", "refs/remotes/origin/main", commit(path, "main"))
    build = path / "Packages" / "CityCore" / ".build" / "debug"
    stub(build / "CityCorePackageTests", "")
    (build / "default.profdata").write_text("")
    stub(tmp_path / "bin" / "xcrun", "echo DA:1,1\n")
    stub(tmp_path / "bin" / "diff-cover", 'echo "$@" >"$CALLS"\n')
    return path


def check(repo: Path, **env: str) -> subprocess.CompletedProcess[str]:
    bin_dir = repo.parent / "bin"
    return subprocess.run(
        ["bash", str(SCRIPT)], cwd=repo, capture_output=True, text=True, timeout=60, check=False,
        env={"PATH": f"{bin_dir}{os.pathsep}{os.environ['PATH']}", "CALLS": str(repo.parent / "calls"),
             "COVERAGE_REUSE": "1", "COVERAGE_STRICT": "1", **env},
    )


def compared_with(repo: Path) -> str | None:
    calls = repo.parent / "calls"
    if not calls.exists():
        return None
    return re.search(r"--compare-branch=(\S+)", calls.read_text()).group(1)


def test_a_base_that_exists_is_the_one_compared_with(repo: Path) -> None:
    git(repo, "update-ref", "refs/remotes/origin/below", "HEAD")

    result = check(repo, COVERAGE_BASE_REF="origin/below", COVERAGE_BASE_SHA=git(repo, "rev-parse", "HEAD"))

    assert result.returncode == 0, result.stderr
    assert compared_with(repo) == "origin/below"


def test_a_base_merged_into_main_and_deleted_is_compared_with_main(repo: Path) -> None:
    below = commit(repo, "the PR below")
    git(repo, "update-ref", "refs/remotes/origin/main", commit(repo, "main after the merge"))

    result = check(repo, COVERAGE_BASE_REF="origin/below", COVERAGE_BASE_SHA=below)

    assert result.returncode == 0, result.stderr
    assert compared_with(repo) == "origin/main"
    assert "'origin/below' not found" in result.stdout
    assert "comparing with origin/main" in result.stdout


@pytest.mark.parametrize("base_sha", ["", "0" * 40, "not on main"])
def test_a_missing_base_that_was_not_merged_fails(repo: Path, base_sha: str) -> None:
    if base_sha == "not on main":
        base_sha = commit(repo, "never merged")

    result = check(repo, COVERAGE_BASE_REF="origin/typo", COVERAGE_BASE_SHA=base_sha)

    assert result.returncode == 1
    assert "base ref 'origin/typo' not found" in result.stderr
    assert compared_with(repo) is None


def test_ci_passes_the_pull_requests_base_commit() -> None:
    workflow = (ROOT / ".github" / "workflows" / "ci.yml").read_text(encoding="utf-8")

    assert "COVERAGE_BASE_SHA: ${{ github.event.pull_request.base.sha }}" in workflow
