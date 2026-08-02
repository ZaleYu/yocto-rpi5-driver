# Manual CI Scripts

This directory contains the implementation used by the Stage 9 GitHub Actions
workflow and by local Ubuntu VM reproduction.

## Script Order

```text
install-host-dependencies.sh
        ↓
run-static-validation.sh
        ↓
prepare-manual-workspace.sh
        ↓
run-metadata-validation.sh
        ↓
run-selected-build.sh
        ↓
collect-ci-evidence.sh
```

`collect-failure-context.sh` is executed only after failure.

## Main Entry Point

```bash
./ci/run-local-ci.sh metadata
./ci/run-local-ci.sh components
./ci/run-local-ci.sh full-image
```

## Configuration

```text
config/ci.conf
    profile, thread, and retention defaults

config/ci-local.conf.fragment
    BitBake CI tuning and disk monitoring

config/ubuntu-24.04-packages.txt
    required host package list

lib/ci-common.sh
    common paths and helper functions
```

## Output

Small evidence is stored in:

```text
ci/output/
```

Large BitBake output remains outside the Git repository.
