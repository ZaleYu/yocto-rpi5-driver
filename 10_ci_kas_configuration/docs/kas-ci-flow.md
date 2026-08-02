# kas CI Flow

## 1. Purpose

This document describes how the same checked-in kas files are consumed by a
developer workstation and GitHub Actions.

---

## 2. Pull Request and Push Flow

```text
Git push or pull request
        |
        v
GitHub-hosted Ubuntu 24.04 runner
        |
        +-- Install Yocto host dependencies
        +-- Install pinned kas release
        +-- Run offline static validation
        +-- kas checkout metadata profile
        +-- kas dump resolved configuration
        +-- kas shell -> bitbake -p
        +-- kas shell -> bitbake -e
        '-- Upload small evidence
```

This job proves that the source graph resolves and the complete metadata parses.
It intentionally does not build the full Raspberry Pi image.

---

## 3. Manual Component Build

```text
workflow_dispatch
build_profile = components
        |
        v
Self-hosted runner [self-hosted, linux, x64, yocto]
        |
        +-- Verify preinstalled dependencies
        +-- Validate kas and workflow files
        +-- kas checkout components profile
        +-- Parse metadata
        +-- kas build components profile
        '-- Upload evidence
```

The component profile isolates failures before the expensive image rootfs and
WIC stages.

---

## 4. Manual Full-Image Build

```text
workflow_dispatch
build_profile = full-image
        |
        v
Self-hosted Yocto runner
        |
        +-- Reuse persistent DL_DIR
        +-- Reuse persistent SSTATE_DIR
        +-- kas build zale-rpi5-image
        +-- Validate image artifacts
        +-- Collect manifest and checksums
        +-- Upload evidence
        '-- Optionally upload compressed WIC image
```

The WIC upload remains opt-in because it is significantly larger than text
validation evidence.

---

## 5. Failure Flow

```text
Any CI step fails
        |
        v
collect-failure-context.sh
        |
        +-- kas version
        +-- runner disk and memory
        +-- lockfile
        +-- generated local.conf
        +-- generated bblayers.conf
        +-- recent do_compile logs
        +-- recent do_install logs
        +-- recent do_rootfs logs
        '-- recent do_image_wic logs
                |
                v
        Upload evidence artifact
```

The failure collector is best-effort and does not hide the original job
failure.

---

## 6. Local CI Flow

```bash
./ci/run-local-ci.sh metadata
./ci/run-local-ci.sh components
./ci/run-local-ci.sh full-image
```

The local command runs the same high-level scripts as GitHub Actions:

```text
install/check dependencies
        |
run static validation
        |
prepare kas workspace
        |
parse metadata
        |
build selected profile
        |
collect evidence
```

---

## 7. Separation of Responsibilities

```text
meta-zale-rpi5
    Product recipes and runtime behavior

kas/*.yml
    Repositories, layers, machine, distro, targets, and source locks

ci/*.sh
    Runner orchestration, evidence, and failure handling

github-actions/*.yml
    GitHub triggers, runner selection, permissions, and artifact policy
```

This separation prevents GitHub-specific logic from leaking into the Yocto
product layer.
