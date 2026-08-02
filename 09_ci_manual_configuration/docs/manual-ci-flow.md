# Manual GitHub Actions CI Flow

## 1. Purpose

Stage 9 automates the complete Yocto project without hiding workspace creation
behind kas.

The purpose is to make every CI responsibility visible before introducing a
higher-level configuration tool.

## 2. Repository Workflow Installation

```text
Stage 9 maintained workflow source
        |
        v
install-github-workflow.sh
        |
        v
repository root/.github/workflows/
        |
        v
GitHub discovers the workflow
```

A nested `.github/workflows` directory inside the Stage 9 project would not be
discovered when the learning projects share one repository.

## 3. Automatic Metadata Path

```text
push or pull request
        |
        v
ubuntu-24.04 hosted runner
        |
        +-- install host packages
        +-- static validation
        +-- clone pinned Poky
        +-- clone pinned BSP
        +-- add custom layer
        +-- generate Build Directory configuration
        +-- bitbake -p
        '-- bitbake -e zale-rpi5-image
                    |
                    v
            upload small evidence
```

This path provides fast feedback without attempting a complete image build on a
small hosted disk.

## 4. Manual Self-Hosted Path

```text
workflow_dispatch
        |
        +-- components
        |       |
        |       v
        |   build recipes and packagegroup
        |
        '-- full-image
                |
                v
        bitbake zale-rpi5-image
                |
                v
        artifact validation
                |
                v
        evidence upload
```

The job is routed only to:

```text
[self-hosted, linux, x64, yocto]
```

## 5. Source Preparation Without kas

```text
prepare-manual-workspace.sh
        |
        +-- git clone/fetch Poky
        +-- checkout yocto-5.0.18
        +-- git clone/fetch meta-raspberrypi
        +-- checkout scarthgap
        +-- source oe-init-build-env
        +-- bitbake-layers add-layer BSP
        +-- bitbake-layers add-layer product layer
        +-- append local.conf fragments
        '-- record exact revisions
```

## 6. Cache Strategy

```text
Temporary runner workspace
    source checkout + Build Directory

Persistent self-hosted cache
    DL_DIR + SSTATE_DIR
```

The build can regenerate all cache content. Cache loss affects performance, not
correctness.

## 7. Evidence and Failure Flow

```text
successful or failed job
        |
        v
collect-ci-evidence.sh
        |
        v
small GitHub artifact

failed job
        |
        v
collect-failure-context.sh
        |
        +-- disk and memory
        +-- final BitBake configuration
        '-- recent task logs
```

## 8. Relationship to Target Boot Validation

CI proves that the source graph and image build are reproducible.

Stage 8 target validation proves that the generated image behaves correctly on
Raspberry Pi 5 hardware.

```text
CI validation
    build-time confidence

Target boot validation
    runtime hardware confidence
```

Both are required for a complete embedded Linux delivery workflow.
