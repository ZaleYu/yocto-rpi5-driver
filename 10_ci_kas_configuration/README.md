# kas-Based CI for Yocto Raspberry Pi 5

This project replaces the manual continuous-integration workspace assembly from
Stage 9 with a version-controlled kas project.

The final Raspberry Pi 5 image is functionally equivalent to the previous
stage. It still contains:

- The Git-sourced Raspberry Pi GPIO button Driver
- The custom Device Tree overlay
- The userspace button test tools
- The systemd Driver validation service
- The reusable boot-validation framework
- The custom packagegroup and product image
- The image identity file

The difference is how the build environment is described and reconstructed.

Stage 9 used shell logic to clone repositories, initialize BitBake, add layers,
and append `local.conf` content. Stage 10 moves those responsibilities into
kas YAML files and a checked-in lockfile.

![workflow](docs/workflow.png)

---

## 1. Learning Goals

This project demonstrates:

- How kas represents an OpenEmbedded project in YAML
- How `repos` replaces manual `git clone` commands
- How `layers` replaces repeated `bitbake-layers add-layer` commands
- How `machine`, `distro`, and `local_conf_header` generate `local.conf`
- How included kas files separate platform, product, and CI concerns
- How command profiles select metadata, component, or full-image builds
- How an adjacent kas lockfile pins repositories to exact commits
- How `kas checkout`, `kas dump`, `kas shell`, `kas build`, and `kas lock` differ
- How the same configuration is used by an Ubuntu VM and GitHub Actions
- Why full Yocto compilation remains on a labeled self-hosted runner
- How CI evidence captures both the source lock and generated BitBake files

---

## 2. Stage 9 Versus Stage 10

Stage 9 explicitly assembled the workspace:

```text
Shell scripts
    |
    +-- git clone Poky
    +-- git clone meta-raspberrypi
    +-- source oe-init-build-env
    +-- bitbake-layers add-layer
    +-- edit local.conf
    '-- bitbake target
```

Stage 10 delegates the same responsibilities to kas:

```text
kas YAML + lockfile
        |
        +-- repository URLs and revisions
        +-- layer selection
        +-- MACHINE and DISTRO
        +-- local.conf fragments
        +-- build targets
        '-- expected artifacts
                |
                v
             kas build
```

The Driver and image recipes remain normal BitBake metadata. kas does not
replace BitBake. It standardizes the steps that prepare and invoke BitBake.

---

## 3. Directory Structure

```text
10_ci_kas_configuration/
├── README.md
├── environment.conf
├── install-kas.sh
├── setup-workspace.sh
├── checkout-kas-workspace.sh
├── dump-kas-configuration.sh
├── update-kas-lockfile.sh
├── open-kas-shell.sh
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
├── kas/
│   ├── kas.yml
│   ├── kas.lock.yml
│   ├── conf/
│   │   ├── rpi5.yml
│   │   ├── product.yml
│   │   └── ci.yml
│   ├── profiles/
│   │   ├── metadata.yml
│   │   ├── components.yml
│   │   └── full-image.yml
│   └── lib/
│       └── kas-common.sh
│
├── github-actions/
│   └── 10-yocto-kas-ci.yml
│
├── ci/
│   ├── README.md
│   ├── install-host-dependencies.sh
│   ├── run-static-validation.sh
│   ├── prepare-kas-workspace.sh
│   ├── run-metadata-validation.sh
│   ├── run-selected-build.sh
│   ├── run-local-ci.sh
│   ├── collect-ci-evidence.sh
│   ├── collect-failure-context.sh
│   ├── validate_kas.py
│   ├── validate_workflow.py
│   ├── config/
│   │   ├── ci.conf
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
│   ├── conf/
│   ├── recipes-bsp/
│   ├── recipes-core/
│   ├── recipes-kernel/
│   ├── recipes-test/
│   └── recipes-validation/
│
├── docs/
│   ├── boot-validation-framework-flow.md
│   ├── kas-configuration-model.md
│   ├── kas-ci-flow.md
│   └── github-runner-strategy.md
│
└── validation/
    ├── validate-kas-configuration.sh
    ├── validate-boot-validation-metadata.sh
    ├── validate-artifacts.sh
    ├── collect-build-evidence.sh
    ├── target-boot-validation-check.sh
    ├── kas-ci-configuration-checklist.md
    ├── boot-validation-checklist.md
    └── output/
        └── .gitkeep
```

---

## 4. Selected Baseline

```text
Yocto release:
    Scarthgap 5.0.18

Poky tag:
    yocto-5.0.18

Poky locked commit:
    44dcf08572ce391d7c0df4f8c7510af5e096baca

meta-raspberrypi branch:
    scarthgap

meta-raspberrypi locked commit:
    e124d8284c8d9d8cda99a9fde3c12f550ca1d6c5

kas:
    5.4

kas configuration format:
    19

Machine:
    raspberrypi5

Distro:
    poky

Image:
    zale-rpi5-image
```

The layer commits are deliberately explicit. Updating a branch without updating
and reviewing the lockfile does not change the build input.

---

## 5. kas Configuration Model

### `kas/kas.yml`

The top-level project file defines:

- The OpenEmbedded build system
- Poky source repository
- Raspberry Pi BSP repository
- The custom layer from this Git repository
- Includes for platform and product configuration

### `kas/kas.lock.yml`

The adjacent lockfile overrides external repositories with exact commit IDs.
kas automatically discovers it when processing `kas/kas.yml`.

### `kas/conf/rpi5.yml`

Defines Raspberry Pi platform policy:

```text
MACHINE = raspberrypi5
DISTRO = poky
INIT_MANAGER = systemd
RPI_EXTRA_CONFIG += dtoverlay=rpi-button
```

### `kas/conf/product.yml`

Defines the custom image target and expected deploy artifacts.

### `kas/conf/ci.yml`

Adds CI-only cache locations, parallelism, and disk monitoring. It forwards:

```text
YOCTO_DOWNLOADS_DIR
YOCTO_SSTATE_DIR
```

into the BitBake environment.

---

## 6. Build Profiles

### Metadata

Configuration:

```text
kas/profiles/metadata.yml
```

Used for:

- kas checkout
- kas dump
- `bitbake -p`
- `bitbake -e zale-rpi5-image`
- Layer and recipe discovery

It does not compile the complete image.

### Components

Configuration:

```text
kas/profiles/components.yml
```

Builds:

```text
rpi-button-input
rpi-button-overlay
rpi-button-test
zale-boot-validation
packagegroup-zale-rpi5
```

### Full Image

Configuration:

```text
kas/profiles/full-image.yml
```

Builds:

```text
zale-rpi5-image
```

and declares the WIC, block map, manifest, and overlay as expected artifacts.

---

## 7. Install kas

Install host dependencies first through Stage 0 or the CI helper.

For local development:

```bash
sudo apt-get install pipx
./install-kas.sh
```

The script installs the project-pinned kas version into an isolated pipx
environment.

Verify:

```bash
kas --version
```

---

## 8. Prepare the kas Workspace

Run:

```bash
./setup-workspace.sh
```

This performs:

```text
Offline project validation
        |
        v
kas checkout full-image profile
        |
        +-- Fetch locked repositories
        +-- Generate bblayers.conf
        +-- Generate local.conf
        '-- Prepare BitBake Build Directory
        |
        v
kas dump resolved configuration
```

Workspace layout:

```text
~/yocto-workspace/
├── kas-work/
│   └── 10_ci_kas_configuration/
│       ├── poky/
│       └── meta-raspberrypi/
├── builds/
│   └── 10_ci_kas_configuration/
├── downloads/
└── sstate-cache/
```

Clean only the Stage 10 Build Directory:

```bash
./setup-workspace.sh --clean-build
```

The shared downloads and sstate cache remain intact.

---

## 9. Inspect the Generated Environment

Checkout without building:

```bash
./checkout-kas-workspace.sh
```

Flatten includes and lockfile overrides:

```bash
./dump-kas-configuration.sh
```

Open an interactive BitBake shell:

```bash
./open-kas-shell.sh
```

Inside the shell, normal commands remain available:

```bash
bitbake-layers show-layers
bitbake-layers show-recipes zale-rpi5-image
bitbake -e zale-rpi5-image
```

---

## 10. Build Components

```bash
./fetch-button-source.sh
./build-button-driver.sh
./build-device-tree-overlay.sh
./build-test-tools.sh
./build-boot-validation.sh
./build-packagegroup.sh
```

Each wrapper uses the same locked kas project and only changes the BitBake
target.

Build the final product image:

```bash
./build-custom-image.sh
```

Equivalent primary command:

```bash
kas build kas/profiles/full-image.yml
```

---

## 11. Update the Source Lock

Run only when intentionally updating Poky or the Raspberry Pi BSP:

```bash
./update-kas-lockfile.sh
```

The script runs `kas lock`, shows the lockfile diff, and requires a separate
metadata/build validation before the update is committed.

Recommended review sequence:

```text
Update branch or tag intent
        |
        v
kas lock
        |
        v
Review commit changes
        |
        v
Metadata validation
        |
        v
Component build
        |
        v
Full image and target validation
        |
        v
Commit source config + lockfile together
```

---

## 12. GitHub Actions Workflow

The maintained workflow source is:

```text
10_ci_kas_configuration/github-actions/10-yocto-kas-ci.yml
```

GitHub discovers workflows only under the repository root. Install it with:

```bash
./install-github-workflow.sh
```

Result:

```text
<repository-root>/.github/workflows/10-yocto-kas-ci.yml
```

Commit both files:

```bash
git add \
    10_ci_kas_configuration \
    .github/workflows/10-yocto-kas-ci.yml

git commit -m "Add kas-based Yocto CI"
git push
```

---

## 13. Runner Strategy

### GitHub-Hosted Metadata Job

Runs automatically on relevant push and pull-request changes:

```text
ubuntu-24.04
    |
    +-- Install Yocto packages and kas
    +-- Validate shell, C, YAML, kas, and workflow files
    +-- kas checkout with lockfile
    +-- kas shell -> bitbake -p
    +-- kas shell -> bitbake -e
    '-- Upload small evidence
```

### Self-Hosted Build Job

Runs only through `workflow_dispatch` for:

```text
components
full-image
```

Required labels:

```text
self-hosted
linux
x64
yocto
```

The runner should provide persistent downloads and sstate storage through the
repository variable:

```text
YOCTO_CI_CACHE_ROOT
```

---

## 14. Run the CI Flow Locally

Metadata only:

```bash
./ci/run-local-ci.sh metadata
```

Component build:

```bash
./ci/run-local-ci.sh components
```

Full image:

```bash
./ci/run-local-ci.sh full-image
```

Optional path overrides:

```bash
export YOCTO_CI_WORK_ROOT="$HOME/yocto-kas-ci-work"
export YOCTO_CI_CACHE_ROOT="$HOME/yocto-ci-cache"

./ci/run-local-ci.sh full-image
```

---

## 15. Evidence

The CI flow preserves small, reviewable files such as:

```text
ci/output/
├── ci-summary.txt
├── ci-build-context.env
├── resolved-kas-<profile>.yml
├── resolved-local.conf
├── resolved-bblayers.conf
├── bitbake-layers.txt
├── resolved-image-variables.txt
├── image.manifest
└── failure-context-<profile>.txt
```

It does not commit or normally upload:

```text
downloads/
sstate-cache/
tmp/
*.wic
*.wic.bz2
```

Uploading the compressed WIC image remains an explicit workflow-dispatch
option.

---

## 16. Target Validation

The target functionality is unchanged from Stage 8 and Stage 9.

After flashing the Stage 10 image:

```bash
zale-boot-validation-summary
```

Run the complete target script:

```bash
./target-boot-validation-check.sh
```

Add the physical button event test:

```bash
./target-boot-validation-check.sh --event-test --timeout 30
```

The image identity must report:

```text
PROJECT_STAGE=10_ci_kas_configuration
FEATURE_SET=rpi-button-driver,boot-validation,kas-ci
```

---

## 17. Expected Result

```text
[PASS] kas YAML validates offline
[PASS] kas lockfile pins external repositories
[PASS] kas checkout creates the Build Directory
[PASS] Generated bblayers.conf contains all required layers
[PASS] Generated local.conf selects Raspberry Pi 5 and systemd
[PASS] BitBake metadata parses
[PASS] Component profile builds
[PASS] zale-rpi5-image builds
[PASS] CI evidence includes resolved kas and BitBake configuration
[PASS] Raspberry Pi 5 boots the Stage 10 image
[PASS] Boot-validation framework reports PASS
[PASS] Physical button press/release reports KEY_ENTER
```

---

## 18. Main Takeaway

Stage 9 proves that a Yocto CI environment can be assembled explicitly.

Stage 10 proves that the same source graph, layer graph, configuration, and
build targets can be represented declaratively and consumed consistently by a
developer workstation and CI runner.

```text
Stage 9
    Learn every manual setup step

Stage 10
    Encode those steps as a reusable kas project
```
