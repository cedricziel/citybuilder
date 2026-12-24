"""What the time-limited test run does when a package's tests freeze (#549).

`swift` and the debugging tools are replaced by scripts on PATH, so no test
here builds or debugs anything.
"""

from __future__ import annotations

import os
import subprocess
from pathlib import Path

import pytest

SCRIPT = Path(__file__).resolve().parents[1] / "ci" / "swift-test-with-limit.sh"

# Each line of $STUB/plan is what one `swift test` run does. The limits in `run`
# leave room for a loaded machine: a healthy stub run must not look frozen.
SWIFT = r"""
[ "$1" = build ] && exit 0
run=$(( $(cat "$STUB/runs" 2>/dev/null || echo 0) + 1 ))
echo "$run" > "$STUB/runs"
# Buffered output is lost when a run is killed, as a real one's is.
[ "$NSUnbufferedIO" = YES ] || exec >/dev/null
echo '◇ Test run started.'
echo '◇ Test quick() started.'
echo '✔ Test quick() passed after 0.001 seconds.'
echo '✘ Test known() recorded a known issue at A.swift:1:1: flaky'
echo '✔ Test known() passed after 0.001 seconds with 1 known issue.'
case $(sed -n "${run}p" "$STUB/plan") in
pass) exit 0 ;;
fail)
    echo '✘ Test broken() failed after 0.001 seconds with 1 issue.'
    exit 1 ;;
hang)
    echo '◇ Test "a voice stops at 100%" started.'
    echo '◇ Test waits() started.'
    sleep 120 ;;
issue-then-hang)
    echo '◇ Test broken() started.'
    echo '✘ Test broken() recorded an issue at A.swift:2:2: Expectation failed'
    echo '◇ Test waits() started.'
    sleep 120 ;;
esac
"""


def stub(directory: Path, name: str, body: str) -> None:
    path = directory / name
    path.write_text("#!/bin/sh\n" + body)
    path.chmod(0o755)


@pytest.fixture
def tools(tmp_path: Path) -> Path:
    directory = tmp_path / "bin"
    directory.mkdir()
    stub(directory, "swift", SWIFT)
    stub(directory, "sample", 'echo "sample of $1"\n')
    stub(directory, "lldb", 'echo "lldb $*"\n')
    stub(directory, "swift-inspect", 'echo "swift-inspect $*"\n')
    return directory


def run(
    tmp_path: Path, tools: Path, *plan: str, tool_limit: int = 30
) -> subprocess.CompletedProcess[str]:
    (tmp_path / "plan").write_text("\n".join(plan) + "\n")
    env = os.environ | {
        "PATH": f"{tools}{os.pathsep}{os.environ['PATH']}",
        "STUB": str(tmp_path),
        "FREEZE_DIAGNOSTICS": str(tmp_path / "diagnostics"),
        "FREEZE_TOOL_LIMIT": str(tool_limit),
    }
    return subprocess.run(
        ["/bin/sh", str(SCRIPT), "Packages/CityAudio", "3"],
        env=env, capture_output=True, text=True, timeout=150, check=False,
    )


def runs(tmp_path: Path) -> int:
    return int((tmp_path / "runs").read_text())


def saved(tmp_path: Path, pattern: str) -> str:
    files = sorted((tmp_path / "diagnostics").glob(pattern))
    assert files, f"no {pattern} in the diagnostics"
    return "".join(file.read_text() for file in files)


def test_a_passing_run_runs_once_and_saves_nothing(tmp_path: Path, tools: Path) -> None:
    result = run(tmp_path, tools, "pass")

    assert result.returncode == 0
    assert runs(tmp_path) == 1
    assert not (tmp_path / "diagnostics").exists()
    assert "::warning" not in result.stdout


def test_a_failing_test_fails_without_a_second_run(tmp_path: Path, tools: Path) -> None:
    result = run(tmp_path, tools, "fail", "pass")

    assert result.returncode == 1
    assert runs(tmp_path) == 1
    assert "::warning" not in result.stdout


def test_a_frozen_run_is_recorded_and_passes_on_the_second_run_with_a_warning(
    tmp_path: Path, tools: Path
) -> None:
    result = run(tmp_path, tools, "hang", "pass")

    assert result.returncode == 0, result.stdout
    assert runs(tmp_path) == 2
    warnings = [line for line in result.stdout.splitlines() if line.startswith("::warning")]
    assert len(warnings) == 1
    assert "waits()" in warnings[0]
    assert '"a voice stops at 100%25"' in warnings[0]
    assert "quick()" not in warnings[0]
    assert "waits()" in saved(tmp_path, "run-1/still-running.txt")
    assert "◇ Test waits() started." in saved(tmp_path, "run-1/log.txt")
    assert "sample of " in saved(tmp_path, "run-1/sample-*.txt")
    assert "_dispatch_main_q" in saved(tmp_path, "run-1/lldb-*.txt")
    assert "dump-concurrency" in saved(tmp_path, "run-1/tasks-*.txt")


def test_a_run_that_freezes_twice_fails(tmp_path: Path, tools: Path) -> None:
    result = run(tmp_path, tools, "hang", "hang", "pass")

    assert result.returncode == 1
    assert runs(tmp_path) == 2
    assert "waits()" in saved(tmp_path, "run-2/still-running.txt")
    assert "::warning" not in result.stdout


def test_a_test_that_failed_before_the_freeze_is_not_retried(
    tmp_path: Path, tools: Path
) -> None:
    result = run(tmp_path, tools, "issue-then-hang", "pass")

    assert result.returncode == 1
    assert runs(tmp_path) == 1
    assert "waits()" in saved(tmp_path, "run-1/still-running.txt")


def test_a_failure_in_the_second_run_fails(tmp_path: Path, tools: Path) -> None:
    result = run(tmp_path, tools, "hang", "fail")

    assert result.returncode == 1
    assert runs(tmp_path) == 2
    assert "::warning" not in result.stdout


def test_a_debugger_that_cannot_attach_does_not_stop_the_second_run(
    tmp_path: Path, tools: Path
) -> None:
    stub(tools, "lldb", 'echo "error: attach failed: Not allowed to attach" >&2\nexit 1\n')

    result = run(tmp_path, tools, "hang", "pass")

    assert result.returncode == 0, result.stdout
    assert "Not allowed to attach" in saved(tmp_path, "run-1/lldb-*.txt")


def test_a_debugger_that_hangs_is_stopped(tmp_path: Path, tools: Path) -> None:
    stub(tools, "lldb", "exec sleep 45\n")

    result = run(tmp_path, tools, "hang", "pass", tool_limit=2)

    assert result.returncode == 0, result.stdout
    assert "stopped after 2 seconds" in saved(tmp_path, "run-1/lldb-*.txt")
