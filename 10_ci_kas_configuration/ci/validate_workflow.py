#!/usr/bin/env python3

"""Offline semantic validation for the Stage 10 GitHub Actions workflow."""

from __future__ import annotations

import re
import sys
from pathlib import Path

import yaml


class WorkflowLoader(yaml.SafeLoader):
    """YAML loader that does not interpret 'on' as a YAML 1.1 boolean."""


for first_char, resolvers in list(WorkflowLoader.yaml_implicit_resolvers.items()):
    WorkflowLoader.yaml_implicit_resolvers[first_char] = [
        resolver
        for resolver in resolvers
        if resolver[0] != "tag:yaml.org,2002:bool"
    ]


def require(condition: bool, message: str) -> None:
    if not condition:
        raise AssertionError(message)
    print(f"[PASS] {message}")


def main() -> int:
    project_dir = Path(__file__).resolve().parents[1]
    workflow = project_dir / "github-actions" / "10-yocto-kas-ci.yml"
    text = workflow.read_text(encoding="utf-8")
    data = yaml.load(text, Loader=WorkflowLoader)

    require(isinstance(data, dict), "Workflow YAML parses as a mapping.")
    require(data.get("name") == "Yocto kas CI", "Workflow name is correct.")
    require("on" in data, "Workflow contains trigger configuration.")
    require(data.get("permissions", {}).get("contents") == "read", "Workflow uses read-only content permission.")

    jobs = data.get("jobs", {})
    require(set(jobs) == {"metadata", "self-hosted-build"}, "Workflow contains the expected two jobs.")
    require(jobs["metadata"].get("runs-on") == "ubuntu-24.04", "Metadata job pins Ubuntu 24.04.")
    require(jobs["self-hosted-build"].get("runs-on") == ["self-hosted", "linux", "x64", "yocto"], "Compilation job requires the labeled self-hosted runner.")

    require("prepare-kas-workspace.sh" in text, "Workflow delegates repository checkout and configuration to kas.")
    require("kas" in text.lower(), "Workflow visibly identifies the kas build path.")
    require("prepare-manual-workspace.sh" not in text, "Legacy manual workspace helper is absent.")
    require("bitbake-layers add-layer" not in text, "Workflow does not manually add layers.")
    require("git clone" not in text, "Workflow does not manually clone Yocto repositories.")
    require("persist-credentials: false" in text, "Checkout credentials are not persisted.")
    require("upload_wic_image:" in text, "Large WIC upload remains an explicit option.")
    require("compression-level: 0" in text, "Compressed WIC artifacts are not recompressed.")
    require("retention-days: 14" in text and "retention-days: 3" in text, "Evidence and image artifacts use separate retention periods.")
    require(not re.search(r"uses:\s*actions/cache@", text), "Large Yocto caches are not uploaded through actions/cache.")

    print("Result: PASS")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:  # noqa: BLE001
        print(f"[FAIL] {exc}", file=sys.stderr)
        raise SystemExit(1)
