# Manual GitHub Actions CI for Yocto Raspberry Pi 5

This project adds continuous integration to the complete Raspberry Pi 5 image
created in the earlier stages.

The CI configuration is intentionally assembled by hand. It does not use kas.
Every operation remains visible:

- Install Yocto host packages
- Clone and pin Poky
- Clone and pin meta-raspberrypi
- Initialize a BitBake Build Directory
- Add layers with `bitbake-layers`
- Append controlled `local.conf` settings
- Parse metadata
- Build selected components or the complete image
- Collect reproducibility and failure evidence
- Upload small GitHub Actions artifacts

Stage 10 replaces this explicit setup with kas configuration.

![workflow](docs/workflow.png)

---

## 1. Learning Goals

This project demonstrates:

- Where GitHub Actions workflow files must be installed
- How `push`, `pull_request`, and `workflow_dispatch` are used differently
- How to apply least-privilege workflow permissions
- How workflow concurrency prevents duplicate expensive builds
- Why metadata validation and full image compilation use different runners
- How a supported Ubuntu host is prepared for Yocto Scarthgap
- How to clone exact Poky and BSP refs without kas
- How to share `DL_DIR` and `SSTATE_DIR` on a self-hosted runner
- Why GitHub cache storage is not used for large Yocto caches in this stage
- How to upload small evidence artifacts separately from large WIC images
- How to collect BitBake failure logs even when a job fails
- How to reproduce the workflow locally from the Ubuntu VM

---

## 2. Runner Strategy

A standard GitHub-hosted Ubuntu runner is suitable for static and metadata
checks, but its disk is too small for a dependable complete Raspberry Pi Yocto
image build.

The workflow therefore uses two jobs:

```text
metadata
    runs-on: ubuntu-24.04
    performs:
        static checks
        workflow validation
        manual source setup
        bitbake -p
        bitbake -e zale-rpi5-image

self-hosted-build
    runs-on: [self-hosted, linux, x64, yocto]
    performs:
        component build
        or
        full image build
```

The metadata job runs automatically for relevant pushes and pull requests.

The self-hosted job runs only from `workflow_dispatch` when the selected profile
is `components` or `full-image`.

---

## 3. CI Profiles

### `metadata`

Fastest profile. It validates:

- Shell syntax
- Strict host compilation of test programs
- GitHub Actions YAML structure
- CI security settings
- Layer discovery
- Recipe parsing
- Full BitBake metadata parsing
- Resolved image variables

It does not compile the target image.

### `components`

Runs on the self-hosted Yocto runner and builds:

- `rpi-button-input`
- `rpi-button-overlay`
- `rpi-button-test`
- `zale-boot-validation`
- `packagegroup-zale-rpi5`

It does not create the final WIC image.

### `full-image`

Runs on the self-hosted Yocto runner and executes:

```bash
bitbake zale-rpi5-image
```

The existing artifact and boot-validation integration checks run after the
image build.

---

## 4. Complete Directory Structure

```text
09_ci_manual_configuration/
├── README.md
├── environment.conf
├── setup-workspace.sh
├── install-github-workflow.sh
├── remove-github-workflow.sh
├── fetch-button-source.sh
├── build-button-driver.sh
├── build-device-tree-overlay.sh
├── build-test-tools.sh
├── build-boot-validation.sh
├── build-packagegroup.sh
├── build-custom-image.sh
│
├── github-actions/
│   └── 09-yocto-manual-ci.yml
│
├── ci/
│   ├── README.md
│   ├── install-host-dependencies.sh
│   ├── run-static-validation.sh
│   ├── prepare-manual-workspace.sh
│   ├── run-metadata-validation.sh
│   ├── run-selected-build.sh
│   ├── run-local-ci.sh
│   ├── collect-ci-evidence.sh
│   ├── collect-failure-context.sh
│   ├── validate_workflow.py
│   ├── config/
│   │   ├── ci.conf
│   │   ├── ci-local.conf.fragment
│   │   └── ubuntu-24.04-packages.txt
│   ├── lib/
│   │   └── ci-common.sh
│   └── output/
│       └── .gitkeep
│
├── config/
│   ├── local.conf.fragment
│   └── bblayers.conf.example
│
├── meta-zale-rpi5/
│   ├── COPYING.MIT
│   ├── conf/
│   │   └── layer.conf
│   ├── recipes-bsp/
│   ├── recipes-core/
│   ├── recipes-kernel/
│   ├── recipes-test/
│   └── recipes-validation/
│
├── docs/
│   ├── boot-validation-framework-flow.md
│   ├── manual-ci-flow.md
│   └── github-runner-strategy.md
│
└── validation/
    ├── validate-ci-configuration.sh
    ├── validate-boot-validation-metadata.sh
    ├── validate-artifacts.sh
    ├── collect-build-evidence.sh
    ├── target-boot-validation-check.sh
    ├── ci-manual-configuration-checklist.md
    ├── boot-validation-checklist.md
    └── output/
        └── .gitkeep
```

---

## 5. Why the Workflow Source Is Not Directly Under This Folder's `.github`

GitHub discovers workflows only from the repository root:

```text
<repository-root>/.github/workflows/
```

This project remains an independent educational folder, so the maintained
workflow source is stored at:

```text
09_ci_manual_configuration/github-actions/09-yocto-manual-ci.yml
```

Install it into the repository root with:

```bash
./install-github-workflow.sh
```

The installed path becomes:

```text
<repository-root>/.github/workflows/09-yocto-manual-ci.yml
```

Commit both the project source and the installed repository-level workflow.

---

## 6. Workflow Triggers

The workflow runs the metadata job when these paths change:

```text
09_ci_manual_configuration/**
.github/workflows/09-yocto-manual-ci.yml
```

Supported triggers:

```text
push
pull_request
workflow_dispatch
```

Only `workflow_dispatch` can request `components` or `full-image`.

---

## 7. Security Configuration

The workflow uses:

```yaml
permissions:
  contents: read
```

Checkout also uses:

```yaml
persist-credentials: false
```

This project does not require repository secrets because all fetched source
repositories are public.

A future private-source project would require a separately reviewed credential
strategy.

---

## 8. Concurrency

The workflow defines a concurrency group based on the workflow and Git ref:

```text
yocto-manual-ci-<workflow>-<ref>
```

When a new run starts for the same ref, the previous in-progress run is
cancelled.

This avoids wasting self-hosted runner time on an obsolete commit.

---

## 9. Host Package Installation

The metadata job uses Ubuntu 24.04 and installs the packages listed in:

```text
ci/config/ubuntu-24.04-packages.txt
```

The script also verifies that `en_US.UTF-8` is available.

GitHub-hosted job:

```bash
./ci/install-host-dependencies.sh
```

Self-hosted job:

```bash
./ci/install-host-dependencies.sh --check-only
```

The self-hosted runner is expected to be pre-provisioned. CI fails rather than
silently modifying a persistent machine.

---

## 10. Manual Workspace Preparation

The workflow does not call kas.

`prepare-manual-workspace.sh` explicitly performs:

```text
Clone Poky at yocto-5.0.18
        ↓
Clone meta-raspberrypi at scarthgap
        ↓
source oe-init-build-env
        ↓
bitbake-layers add-layer meta-raspberrypi
        ↓
bitbake-layers add-layer meta-zale-rpi5
        ↓
append project local.conf fragment
        ↓
append DL_DIR and SSTATE_DIR
        ↓
append CI thread and disk-monitor settings
```

Default CI workspace:

```text
${RUNNER_TEMP}/yocto-ci-work/
├── sources/
│   ├── poky/
│   └── meta-raspberrypi/
└── builds/
    └── 09_ci_manual_configuration/
```

Default persistent self-hosted cache:

```text
~/yocto-ci-cache/
├── downloads/
└── sstate-cache/
```

Set repository variable `YOCTO_CI_CACHE_ROOT` to use another persistent path.

---

## 11. Why `actions/cache` Is Not Used

Yocto download and shared-state caches can become much larger than typical
language dependency caches.

This stage avoids uploading them to GitHub cache storage. Instead:

- Hosted metadata runs use temporary caches
- Self-hosted builds reuse local persistent directories
- The build remains able to regenerate missing cache entries

Stage 10 can revisit remote mirrors and formal cache infrastructure after kas
makes the source graph easier to reproduce.

---

## 12. Static Validation

Run locally:

```bash
./ci/run-static-validation.sh
```

It checks:

- Every Bash script with `bash -n`
- Target POSIX shell scripts with `sh -n`
- Test C programs with strict C11 warnings as errors
- Workflow YAML parsing and semantic rules
- Read-only permissions
- Self-hosted runner labels
- Explicit WIC upload policy
- Git whitespace errors

---

## 13. Metadata Validation

Prepare the local Stage 9 workspace first:

```bash
./setup-workspace.sh
```

Validate Stage 9 CI metadata:

```bash
./validation/validate-ci-configuration.sh
```

Validate the complete image and boot-validation metadata:

```bash
./validation/validate-boot-validation-metadata.sh
```

The CI equivalent runs:

```bash
./ci/prepare-manual-workspace.sh
./ci/run-metadata-validation.sh
```

The final metadata operations are:

```bash
bitbake -p
bitbake -e zale-rpi5-image
```

---

## 14. Install the GitHub Workflow

From the Stage 9 directory:

```bash
./install-github-workflow.sh
```

Review the installed file:

```bash
git diff -- .github/workflows/09-yocto-manual-ci.yml
```

Commit it:

```bash
git add \
    09_ci_manual_configuration \
    .github/workflows/09-yocto-manual-ci.yml

git commit -m "Add manual Yocto GitHub Actions CI"
```

---

## 15. Run Metadata CI on GitHub

Push a change below Stage 9 or open a pull request.

Expected job:

```text
Metadata and static validation
```

Expected major steps:

```text
Checkout
Host dependency installation
Static validation
Manual Yocto workspace setup
BitBake metadata parsing
Evidence collection
Artifact upload
```

---

## 16. Configure the Self-Hosted Runner

The build runner must have these labels:

```text
self-hosted
linux
x64
yocto
```

Recommended practical capacity:

```text
CPU:       8 or more logical cores
RAM:       16 GB minimum, 32 GB preferred
Free disk: 150 GB minimum, more for cache growth
OS:        Ubuntu 24.04 LTS
```

The labels are enforced by the workflow. A generic self-hosted machine will not
accidentally receive the Yocto build unless it also has the `yocto` label.

---

## 17. Run Component CI

Open GitHub:

```text
Actions
  → Yocto Manual CI
  → Run workflow
```

Select:

```text
build_profile = components
```

The self-hosted job builds the Driver, overlay, test tools, boot validation, and
packagegroup.

---

## 18. Run Full Image CI

Select:

```text
build_profile = full-image
```

By default, CI uploads only small evidence:

- Build context
- Source revisions
- Layer list
- Resolved configuration
- Package manifest
- Checksums
- Validation reports
- Failure logs when applicable

The compressed WIC image is not uploaded by default.

To upload it, explicitly select:

```text
upload_wic_image = true
```

Image artifacts use a shorter retention period than evidence artifacts.

---

## 19. Local CI Reproduction

The Ubuntu VM can run the same script sequence.

Metadata only:

```bash
./ci/run-local-ci.sh metadata
```

Components:

```bash
./ci/run-local-ci.sh components
```

Complete image:

```bash
./ci/run-local-ci.sh full-image
```

Override workspace and cache paths when needed:

```bash
export YOCTO_CI_WORK_ROOT="$HOME/yocto-ci-work"
export YOCTO_CI_CACHE_ROOT="$HOME/yocto-ci-cache"

./ci/run-local-ci.sh full-image
```

---

## 20. Evidence Artifacts

CI evidence is written to:

```text
ci/output/
validation/output/
```

Typical files include:

```text
ci-summary.txt
ci-build-context.env
static-validation.txt
ci-configuration-validation.txt
ci-layers.txt
bitbake-parse.log
resolved-image-variables.txt
resolved-local.conf
resolved-bblayers.conf
image.manifest
failure-context-*.txt
```

The workflow uploads these files even when a build fails.

---

## 21. Failure Collection

When a CI step fails, `collect-failure-context.sh` records:

- Disk usage
- Memory usage
- Git status
- Final `local.conf`
- Final `bblayers.conf`
- Recent compile, install, rootfs, and WIC task logs
- Available BitBake log paths

This is separate from the target-side boot failure diagnostics introduced in
Stage 8.

```text
CI build failure
    → collect-failure-context.sh

Target boot validation failure
    → zale-boot-validation-failure.service
```

---

## 22. Expected Result

```text
[PASS] Workflow source validates
[PASS] Repository-level workflow is installed
[PASS] Metadata job runs on Ubuntu 24.04
[PASS] Workflow permissions are read-only
[PASS] Pull requests parse the complete BitBake metadata
[PASS] Full builds require the yocto self-hosted label
[PASS] Persistent DL_DIR and SSTATE_DIR are reused
[PASS] Component profile builds all integration packages
[PASS] Full-image profile builds zale-rpi5-image
[PASS] Evidence uploads even after failure
[PASS] WIC upload remains explicit and short-lived
```

---

## 23. Next Project

The next project is:

```text
10_ci_kas_configuration
```

It will replace manual source cloning, layer registration, and Build Directory
assembly with a version-controlled kas YAML configuration while preserving the
same metadata, build profiles, validation, and evidence strategy.
