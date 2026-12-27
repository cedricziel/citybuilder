"""What ci.yml's own shell steps do, run as the workflow runs them."""

from __future__ import annotations

import json
import os
import re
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
    ("pull_request", "Release-Please--probe"),
])
def test_main_the_release_pr_and_full_runs_run_everything(
    pr_checkout: tuple[Path, str], event: str, head_ref: str
) -> None:
    jobs = selected(pr_checkout, event, head_ref)

    assert len(json.loads(jobs["packages"])) == 7
    assert {jobs[flag] for flag in ("apps", "sprites", "gamedata_fixture", "determinism_linux",
                                    "determinism_compare", "audio", "web")} == {"true"}


RELEASE_REF = "release-please--branches--main--components--citybuilder"
# GitHub's `startsWith` ignores case, so the shell has to as well.
MIXED_CASE_REF = "Release-Please--probe"


def job_key(job: str, key: str) -> str:
    """A job's `key:` value, a `>-` block joined into one line."""
    workflow = WORKFLOW.read_text(encoding="utf-8")
    block = re.search(rf"^  {job}:\n((?:(?:    .*)?\n)*)", workflow, re.M).group(1)
    value = re.search(rf"^    {key}: (>-\n(?:      .*\n)+|.*\n)", block, re.M).group(1)
    return " ".join(line.strip() for line in value.removeprefix(">-").strip().splitlines())


def evaluate(expression: str, head_ref: str, draft: bool | None):
    """A GitHub expression over the few names ci.yml's conditions use."""
    python = expression.removeprefix("${{").removesuffix("}}")
    for old, new in [
        ("github.event.pull_request.draft", "draft"),
        ("github.head_ref", "head_ref"), ("&&", " and "), ("||", " or "),
    ]:
        python = python.replace(old, new)
    python = re.sub(r"!(?!=)", " not ", python)
    return eval(python.strip(), {
        "startsWith": lambda text, start: text.lower().startswith(start.lower()),
        "head_ref": head_ref, "draft": draft,
    })


@pytest.mark.parametrize("head_ref, draft, runs", [
    ("feat/x", True, True),  # other drafts are tested
    ("feat/x", False, True),
    (RELEASE_REF, True, False),
    (RELEASE_REF, False, True),
    (MIXED_CASE_REF, False, True),
    ("", None, True),  # push, schedule, manual
])
def test_which_pull_requests_run_ci(head_ref: str, draft: bool | None, runs: bool) -> None:
    assert bool(evaluate(job_key("changes", "if"), head_ref, draft)) is runs


def ci_ok(selection: str, results: str, head_ref: str = "feat/x", draft: str = "false") -> int:
    return bash(
        step_script("Require every selected job to succeed"), ROOT,
        SELECTION=selection, RESULTS=results, HEAD_REF=head_ref, DRAFT=draft,
    ).returncode


def test_ci_ok_fails_on_a_draft_release_pr() -> None:
    assert ci_ok("skipped", "skipped skipped", head_ref=RELEASE_REF, draft="true") != 0
    # Even if every job had somehow passed.
    assert ci_ok("success", "success success", head_ref=RELEASE_REF, draft="true") != 0


def test_ci_ok_judges_the_jobs_otherwise() -> None:
    assert ci_ok("success", "success skipped") == 0
    assert ci_ok("success", "success skipped", head_ref=RELEASE_REF) == 0
    assert ci_ok("success", "success skipped", draft="true") == 0
    assert ci_ok("success", "success failure") != 0
    assert ci_ok("success", "success cancelled") != 0
    assert ci_ok("skipped", "skipped skipped") != 0


def test_ci_ok_reads_a_release_branch_the_way_github_does() -> None:
    assert ci_ok("success", "success success", head_ref=MIXED_CASE_REF, draft="true") != 0


def test_no_job_runs_without_the_selection() -> None:
    workflow = WORKFLOW.read_text(encoding="utf-8")
    jobs = re.findall(r"^  ([a-z0-9-]+):$", workflow.split("\njobs:\n", 1)[1], re.M)

    for job in set(jobs) - {"changes"}:
        assert re.search(r"\bchanges\b", job_key(job, "needs")), job


def test_marking_ready_starts_no_run_and_release_please_opens_drafts() -> None:
    workflow = WORKFLOW.read_text(encoding="utf-8")
    config = json.loads((ROOT / "release-please-config.json").read_text(encoding="utf-8"))

    # A run on the same commit replaces the earlier one's checks: marking a
    # tested PR ready would drop its ci-ok and block it.
    assert "ready_for_review" not in workflow
    assert config["draft-pull-request"] is True


def test_only_the_long_fixture_run_is_a_release_build() -> None:
    commands = [
        line.strip() for line in WORKFLOW.read_text(encoding="utf-8").splitlines()
        if "DeterminismFixture" in line and line.strip().startswith("swift run")
    ]
    release = [command for command in commands if " -c release " in command]

    assert len(commands) == 4  # both lengths on macOS and on Linux
    # The long drift check is nearly all the job's time; the short run stays
    # a debug build, so its bytes are compared in that configuration too.
    assert release == [command for command in commands if "DeterminismFixture 36000 " in command]
