"""ci.yml records coverage only for the package whose coverage is read."""

from __future__ import annotations

import os
import re
import subprocess
import textwrap
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def test_only_citycore_is_tested_with_coverage(tmp_path: Path) -> None:
    workflow = (ROOT / ".github" / "workflows" / "ci.yml").read_text(encoding="utf-8")
    # The step's `run: |` block: the lines indented under it.
    block = re.search(r"^      - name: swift test\n(?:        [^\n]*\n)*?        run: \|\n((?:(?:          [^\n]*)?\n)+)", workflow, re.M)
    # A `swift` that records what it was asked to do.
    swift = tmp_path / "swift"
    swift.write_text('#!/bin/sh\necho "$@" >>"$CALLS"\n')
    swift.chmod(0o755)
    calls = tmp_path / "calls"

    subprocess.run(
        ["bash", "-e", "-c", textwrap.dedent(block.group(1))], cwd=ROOT, check=True, capture_output=True,
        env={"PATH": f"{tmp_path}:{os.environ['PATH']}", "CALLS": str(calls),
             "PACKAGES": "CityCore CityUI CityRender3D"},
    )

    assert calls.read_text().splitlines() == [
        "test --package-path Packages/CityCore --enable-code-coverage",
        "test --package-path Packages/CityUI",
        "test --package-path Packages/CityRender3D",
    ]
