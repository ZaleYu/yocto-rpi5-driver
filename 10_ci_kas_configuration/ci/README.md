# kas CI Helpers

## 1. Purpose

This directory contains the scripts used by the Stage 10 GitHub Actions
workflow and by the local CI simulation command.

The scripts intentionally keep CI orchestration separate from the Yocto layer.
The layer defines the product. The kas files define the source and build graph.
The CI scripts select a profile, prepare runner storage, invoke kas, and collect
small reviewable evidence.

---

## 2. CI Profiles

```text
metadata
    Checkout locked repositories
    Generate BitBake configuration
    Parse metadata
    Do not compile the image

components
    Build Driver, overlay, test tools,
    boot validation, and packagegroup

full-image
    Build zale-rpi5-image
    Validate generated artifacts
```

---

## 3. Main Scripts

### `install-host-dependencies.sh`

Installs or verifies Ubuntu 24.04 packages and kas 5.4.

```bash
./ci/install-host-dependencies.sh
./ci/install-host-dependencies.sh --check-only
```

### `run-static-validation.sh`

Runs checks that do not require Yocto source checkout:

- `bash -n` for Bash scripts
- `sh -n` for target POSIX shell scripts
- Strict C11 host compilation
- kas YAML semantic validation
- GitHub Actions workflow validation
- `git diff --check` when a Git worktree is available

### `prepare-kas-workspace.sh`

Runs `kas checkout` for the selected profile and records the resolved kas
configuration. It does not manually run `git clone`, `oe-init-build-env`, or
`bitbake-layers add-layer`.

### `run-metadata-validation.sh`

Uses `kas shell` to run:

```bash
bitbake -p
bitbake -e zale-rpi5-image
bitbake-layers show-layers
bitbake-layers show-recipes zale-rpi5-image
```

### `run-selected-build.sh`

Runs `kas build` for `components` or `full-image`.

### `collect-ci-evidence.sh`

Collects small text files such as:

- Resolved kas configuration
- Generated `local.conf`
- Generated `bblayers.conf`
- Image manifest
- Deploy artifact names
- CI runner context

### `collect-failure-context.sh`

Collects recent BitBake task logs and generated configuration when a workflow
step fails.

### `run-local-ci.sh`

Executes the same orchestration locally:

```bash
./ci/run-local-ci.sh metadata
./ci/run-local-ci.sh components
./ci/run-local-ci.sh full-image
```

---

## 4. Storage Model

```text
YOCTO_CI_WORK_ROOT
├── kas-work/
│   └── 10_ci_kas_configuration/
└── builds/
    └── 10_ci_kas_configuration/

YOCTO_CI_CACHE_ROOT
├── downloads/
└── sstate-cache/
```

The Build Directory is project-specific. The download and sstate directories
can persist across self-hosted runner jobs.

---

## 5. Environment Variables

```text
CI_BUILD_PROFILE
    metadata | components | full-image

YOCTO_CI_WORK_ROOT
    Temporary source and Build Directory root

YOCTO_CI_CACHE_ROOT
    Persistent download and shared-state cache root

CI_CLEAN_SHARED_STATE
    Despite the historical name, Stage 10 uses this input only to remove the
    project-specific Build Directory. It does not remove downloads or sstate.
```

---

## 6. Evidence Policy

Small text evidence is uploaded by default.

The compressed WIC image is uploaded only when all of the following are true:

```text
Workflow was started manually
        +
Profile is full-image
        +
upload_wic_image is true
        +
Build succeeded
```

The workflow does not use `actions/cache` for the large Yocto download and
sstate directories. A self-hosted runner should retain those directories on
local storage.
