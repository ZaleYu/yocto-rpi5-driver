#!/usr/bin/env python3

"""Offline validation of the modular kas configuration and lockfile."""

from __future__ import annotations

import re
import sys
from pathlib import Path
from typing import Any

import yaml


FULL_COMMIT = re.compile(r"^[0-9a-f]{40}$")


def load_yaml(path: Path) -> dict[str, Any]:
    data = yaml.safe_load(path.read_text(encoding="utf-8"))
    if not isinstance(data, dict):
        raise AssertionError(f"{path.name} must contain a YAML mapping")
    return data


def require(condition: bool, message: str) -> None:
    if not condition:
        raise AssertionError(message)
    print(f"[PASS] {message}")


def main() -> int:
    project = Path(__file__).resolve().parents[1]
    kas_dir = project / "kas"

    paths = {
        "main": kas_dir / "kas.yml",
        "lock": kas_dir / "kas.lock.yml",
        "rpi5": kas_dir / "conf" / "rpi5.yml",
        "product": kas_dir / "conf" / "product.yml",
        "ci": kas_dir / "conf" / "ci.yml",
        "metadata": kas_dir / "profiles" / "metadata.yml",
        "components": kas_dir / "profiles" / "components.yml",
        "full": kas_dir / "profiles" / "full-image.yml",
    }

    for name, path in paths.items():
        require(path.is_file(), f"kas file exists: {path.relative_to(project)}")
        paths[name] = path

    docs = {name: load_yaml(path) for name, path in paths.items()}

    for name, doc in docs.items():
        version = doc.get("header", {}).get("version")
        require(version == 19, f"{paths[name].name} uses kas format version 19.")

    main_doc = docs["main"]
    repos = main_doc.get("repos", {})
    require(main_doc.get("build_system") == "openembedded", "Project selects the OpenEmbedded build system.")
    require(repos.get("poky", {}).get("tag") == "yocto-5.0.18", "Poky source tracks the selected Yocto release tag.")
    require(repos.get("meta-raspberrypi", {}).get("branch") == "scarthgap", "Raspberry Pi BSP tracks the Scarthgap branch.")
    require("10_ci_kas_configuration/meta-zale-rpi5" in repos.get("zale-rpi5-project", {}).get("layers", {}), "The current repository contributes the Stage 10 custom layer.")

    includes = main_doc.get("header", {}).get("includes", [])
    require(includes == ["10_ci_kas_configuration/kas/conf/rpi5.yml", "10_ci_kas_configuration/kas/conf/product.yml"], "Main kas file uses repository-root-relative BSP and product includes in deterministic order.")

    lock_repos = docs["lock"].get("overrides", {}).get("repos", {})
    for repo_name in ("poky", "meta-raspberrypi"):
        commit = lock_repos.get(repo_name, {}).get("commit", "")
        require(bool(FULL_COMMIT.fullmatch(commit)), f"Lockfile pins {repo_name} to a full commit ID.")

    require(docs["rpi5"].get("machine") == "raspberrypi5", "BSP configuration selects raspberrypi5.")
    require(docs["rpi5"].get("distro") == "poky", "BSP configuration selects poky.")
    rpi_local = "\n".join(docs["rpi5"].get("local_conf_header", {}).values())
    require('INIT_MANAGER = "systemd"' in rpi_local, "BSP configuration selects systemd.")
    require("dtoverlay=rpi-button" in rpi_local, "BSP configuration enables the button overlay.")

    require(docs["product"].get("target") == "zale-rpi5-image", "Product configuration selects the custom image.")
    require("image" in docs["product"].get("artifacts", {}), "Product configuration declares the image artifact.")

    ci_env = docs["ci"].get("env", {})
    require("YOCTO_DOWNLOADS_DIR" in ci_env and "YOCTO_SSTATE_DIR" in ci_env, "CI configuration forwards shared cache paths.")
    ci_local = "\n".join(docs["ci"].get("local_conf_header", {}).values())
    require("BB_DISKMON_DIRS" in ci_local, "CI configuration monitors runner disk space.")

    require(docs["components"].get("target") == [
        "rpi-button-input",
        "rpi-button-overlay",
        "rpi-button-test",
        "zale-boot-validation",
        "packagegroup-zale-rpi5",
    ], "Component profile contains the expected ordered target list.")
    require(docs["full"].get("target") == "zale-rpi5-image", "Full-image profile builds the custom image.")

    print("Result: PASS")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:  # noqa: BLE001
        print(f"[FAIL] {exc}", file=sys.stderr)
        raise SystemExit(1)
