#!/usr/bin/env python3

"""Perform focused semantic checks on the Stage 9 GitHub Actions workflow."""

from __future__ import annotations

import pathlib
import sys
from typing import Any

import yaml


def fail(message: str) -> None:
    print(f"[FAIL] {message}")
    raise SystemExit(1)


def require(condition: bool, message: str) -> None:
    if not condition:
        fail(message)
    print(f"[PASS] {message}")


def main() -> int:
    project_dir = pathlib.Path(__file__).resolve().parents[1]
    workflow = project_dir / "github-actions" / "09-yocto-manual-ci.yml"

    data: Any = yaml.load(workflow.read_text(encoding="utf-8"), Loader=yaml.BaseLoader)
    require(isinstance(data, dict), "Workflow parses as a YAML mapping.")

    jobs = data.get("jobs", {})
    require("metadata" in jobs, "Workflow defines the metadata job.")
    require("self-hosted-build" in jobs, "Workflow defines the self-hosted build job.")

    permissions = data.get("permissions", {})
    require(permissions.get("contents") == "read", "Workflow uses read-only repository contents permission.")

    metadata = jobs["metadata"]
    require(metadata.get("runs-on") == "ubuntu-24.04", "Metadata job pins Ubuntu 24.04.")

    self_hosted = jobs["self-hosted-build"]
    labels = self_hosted.get("runs-on", [])
    require("self-hosted" in labels and "yocto" in labels, "Full builds require a self-hosted Yocto runner label.")

    workflow_text = workflow.read_text(encoding="utf-8")
    require("actions/checkout@v4" in workflow_text, "Workflow uses the official checkout v4 action.")
    require("actions/upload-artifact@v4" in workflow_text, "Workflow uses the official upload-artifact v4 action.")
    require("secrets." not in workflow_text, "Workflow does not require repository secrets.")
    require("persist-credentials: false" in workflow_text, "Checkout credentials are not persisted.")
    require("upload_wic_image" in workflow_text, "Large WIC upload is an explicit manual option.")

    print("Result: PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
