# kas CI Configuration Checklist

## 1. Repository Placement

The Project must be located at:

```text
yocto-rpi5-driver-demo/
└── 10_ci_kas_configuration/
```

Confirm:

```text
[ ] kas string includes resolve from the repository root
[ ] Current custom layer path is 10_ci_kas_configuration/meta-zale-rpi5
[ ] Workflow source is stored below github-actions/
```

---

## 2. Install kas

```bash
sudo apt-get install pipx
./install-kas.sh
kas --version
```

Confirm:

```text
[ ] pipx is available
[ ] kas reports version 5.4
[ ] ~/.local/bin is in PATH
```

---

## 3. Offline Validation

```bash
./validation/validate-kas-configuration.sh
./ci/run-static-validation.sh
```

Confirm:

```text
[ ] All kas files use format version 19
[ ] Main config selects OpenEmbedded
[ ] Poky tag is yocto-5.0.18
[ ] Raspberry Pi BSP branch is scarthgap
[ ] Lockfile contains full commit IDs
[ ] Machine is raspberrypi5
[ ] Distro is poky
[ ] systemd is selected
[ ] Button overlay is enabled
[ ] Metadata, components, and full-image profiles are valid
[ ] Workflow YAML parses
[ ] Workflow uses read-only permission
[ ] Full builds require the labeled self-hosted runner
```

---

## 4. kas Checkout

```bash
./checkout-kas-workspace.sh
./dump-kas-configuration.sh
```

Confirm:

```text
[ ] Poky is checked out at the locked commit
[ ] meta-raspberrypi is checked out at the locked commit
[ ] Generated bblayers.conf contains all required layers
[ ] Generated local.conf selects Raspberry Pi 5
[ ] Generated local.conf contains systemd configuration
[ ] Generated local.conf maps the shared download and sstate paths
```

---

## 5. Metadata Profile

```bash
./ci/run-local-ci.sh metadata
```

Confirm:

```text
[ ] bitbake -p succeeds
[ ] bitbake -e zale-rpi5-image succeeds
[ ] zale-rpi5-image recipe is discovered
[ ] Resolved kas YAML is preserved
[ ] Generated local.conf and bblayers.conf are preserved
```

---

## 6. Component Profile

```bash
./ci/run-local-ci.sh components
```

Confirm:

```text
[ ] rpi-button-input builds
[ ] rpi-button-overlay builds
[ ] rpi-button-test builds
[ ] zale-boot-validation builds
[ ] packagegroup-zale-rpi5 builds
```

---

## 7. Full-Image Profile

```bash
./ci/run-local-ci.sh full-image
```

Confirm:

```text
[ ] zale-rpi5-image builds
[ ] Compressed WIC image exists
[ ] WIC block map exists
[ ] Image manifest exists
[ ] rpi-button.dtbo exists
[ ] Artifact validation reports PASS
```

---

## 8. GitHub Workflow Installation

```bash
./install-github-workflow.sh
```

Confirm:

```text
[ ] .github/workflows/10-yocto-kas-ci.yml exists
[ ] Installed workflow matches the maintained source
[ ] Workflow is committed together with Stage 10
```

---

## 9. GitHub Metadata Job

After push or pull request, confirm:

```text
[ ] ubuntu-24.04 runner starts
[ ] Dependencies install
[ ] Static validation passes
[ ] Locked kas checkout succeeds
[ ] Metadata parsing succeeds
[ ] Evidence artifact uploads
```

---

## 10. Self-Hosted Build

Confirm runner labels:

```text
self-hosted
linux
x64
yocto
```

Run `workflow_dispatch` with `components`, then `full-image`.

Confirm:

```text
[ ] Persistent cache root is configured
[ ] Component build succeeds
[ ] Full-image build succeeds
[ ] Evidence uploads
[ ] WIC remains opt-in
```

---

## 11. Lockfile Update

```bash
./update-kas-lockfile.sh
```

Confirm before commit:

```text
[ ] Every changed commit is reviewed
[ ] Metadata profile passes
[ ] Component profile passes
[ ] Full image passes
[ ] Raspberry Pi target validation passes
[ ] kas source config and lockfile are committed together
```

---

## 12. Target Validation

After flashing the Stage 10 image:

```bash
./validation/target-boot-validation-check.sh
```

Optional hardware event:

```bash
./validation/target-boot-validation-check.sh \
    --event-test \
    --timeout 30
```

Confirm:

```text
[ ] Image identity reports 10_ci_kas_configuration
[ ] Boot validation reports PASS
[ ] Driver module is loaded
[ ] Device Tree overlay is active
[ ] Platform Driver is bound
[ ] Input device exists
[ ] Physical press/release reports KEY_ENTER
```
