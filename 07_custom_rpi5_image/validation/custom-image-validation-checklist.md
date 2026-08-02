# Custom Raspberry Pi 5 Image Validation Checklist

## 1. Purpose

Use this checklist to validate the complete `07_custom_rpi5_image` project.

The project passes only when the custom image metadata, packagegroup,
image identity, Driver integration, Device Tree overlay, systemd validation,
and optional physical button event all behave as expected.

---

## 2. Workspace Setup

Run:

```bash
./setup-workspace.sh
```

Confirm:

```text
[ ] Poky source exists
[ ] meta-raspberrypi source exists
[ ] Stage 7 Build Directory exists
[ ] meta-raspberrypi is in bblayers.conf
[ ] meta-zale-rpi5 is in bblayers.conf
[ ] Shared downloads directory is configured
[ ] Shared sstate-cache directory is configured
```

---

## 3. Metadata Validation

Run:

```bash
./validation/validate-image-metadata.sh
```

Confirm:

```text
[ ] zale-rpi5-image recipe is visible
[ ] packagegroup-zale-rpi5 recipe is visible
[ ] zale-image-release recipe is visible
[ ] Driver recipe is visible
[ ] Overlay recipe is visible
[ ] Test recipe is visible
[ ] Custom image requires core-image-base
[ ] Custom image selects packagegroup-zale-rpi5
[ ] Custom image owns IMAGE_BOOT_FILES
[ ] Custom image depends on overlay do_deploy
[ ] Packagegroup inherits packagegroup
[ ] PACKAGE_ARCH is set before inherit packagegroup
[ ] Runtime subgroup exists
[ ] Validation subgroup exists
[ ] local.conf does not contain IMAGE_INSTALL
[ ] local.conf does not contain IMAGE_BOOT_FILES
[ ] local.conf enables dtoverlay=rpi-button
[ ] All recipe metadata parses
```

Expected result:

```text
Result: PASS
```

---

## 4. Driver Source and Patch Validation

Run:

```bash
./fetch-button-source.sh
```

Confirm:

```text
[ ] Driver Git fetch succeeds
[ ] Driver source is checked out at the pinned commit
[ ] Makefile patch applies
[ ] Linux 6.6 remove_new patch applies
[ ] rpi_button_input.c exists
[ ] rpi-button-overlay.dts exists
```

---

## 5. Independent Component Builds

Run:

```bash
./build-button-driver.sh
./build-device-tree-overlay.sh
./build-test-tools.sh
./build-packagegroup.sh
```

Confirm:

```text
[ ] rpi_button_input.ko builds
[ ] kernel-module-rpi-button-input package is generated
[ ] rpi-button.dtbo builds
[ ] rpi-button.dtbo is deployed
[ ] rpi-button-test builds
[ ] rpi-button-validate builds
[ ] rpi-button-validation.service is packaged
[ ] zale-image-release package is built through packagegroup dependencies
[ ] packagegroup-zale-rpi5 is generated
[ ] packagegroup-zale-rpi5-runtime is generated
[ ] packagegroup-zale-rpi5-validation is generated
```

---

## 6. Custom Image Build

Run:

```bash
./build-custom-image.sh
```

Confirm:

```text
[ ] bitbake zale-rpi5-image succeeds
[ ] WIC filename begins with zale-rpi5-image
[ ] WIC block map begins with zale-rpi5-image
[ ] Manifest begins with zale-rpi5-image
[ ] Compressed WIC integrity check passes
```

---

## 7. Manifest Validation

Confirm the manifest contains:

```text
[ ] packagegroup-zale-rpi5
[ ] packagegroup-zale-rpi5-runtime
[ ] packagegroup-zale-rpi5-validation
[ ] zale-image-release
[ ] kernel-module-rpi-button-input
[ ] rpi-button-test
```

---

## 8. Root Filesystem Validation

Confirm the staged root filesystem contains:

```text
[ ] /etc/zale-image-release
[ ] rpi_button_input.ko
[ ] /usr/bin/rpi-button-test
[ ] /usr/bin/rpi-button-validate
[ ] rpi-button-validation.service
[ ] Service enable symlink
[ ] Module autoload configuration
```

Expected image identity fields:

```text
IMAGE_NAME=zale-rpi5-image
PROJECT_STAGE=07_custom_rpi5_image
TARGET_MACHINE=raspberrypi5
FEATURE_SET=rpi-button-driver
PACKAGEGROUP=packagegroup-zale-rpi5
```

---

## 9. Boot Partition Validation

Confirm:

```text
[ ] rpi-button.dtbo exists in DEPLOY_DIR
[ ] Overlay contains compatible = "zale,rpi-button-input"
[ ] Generated config.txt exists
[ ] Generated config.txt contains dtoverlay=rpi-button
[ ] IMAGE_BOOT_FILES maps the overlay to overlays/rpi-button.dtbo
```

---

## 10. Flash and Boot

Flash the custom image using the Stage 1 script:

```bash
../01_rpi5_base_image/flash-image.sh \
    /dev/sdX \
    ~/yocto-workspace/builds/07_custom_rpi5_image/tmp/deploy/images/raspberrypi5/<zale-rpi5-image>.wic.bz2
```

Confirm:

```text
[ ] Correct SD-card disk was selected
[ ] bmaptool completed successfully
[ ] Raspberry Pi 5 boots
[ ] Console or login becomes available
[ ] No kernel panic occurs
```

---

## 11. Target Image Identity

Run:

```bash
cat /etc/zale-image-release
```

Confirm:

```text
[ ] Image name is zale-rpi5-image
[ ] Stage is 07_custom_rpi5_image
[ ] Machine is raspberrypi5
[ ] Feature set is rpi-button-driver
[ ] Packagegroup is packagegroup-zale-rpi5
```

---

## 12. Non-Interactive Target Validation

Copy and run:

```bash
chmod +x target-image-check.sh
./target-image-check.sh | tee target-image-check.txt
```

Confirm:

```text
[ ] Architecture is aarch64
[ ] systemd is PID 1
[ ] Device Tree overlay node exists
[ ] rpi_button_input is loaded
[ ] Module vermagic matches the running kernel
[ ] Platform Driver has a bound device
[ ] Module autoload configuration exists
[ ] rpi-button-validate reports PASS
[ ] rpi-button-validation.service is enabled
[ ] rpi-button-validation.service is active
[ ] Service result is success
[ ] Journal contains PASS
```

---

## 13. Physical Button Validation

Run:

```bash
./target-image-check.sh --event-test --timeout 30 |
    tee target-image-event-check.txt
```

Press and release the HW-483 button.

Confirm:

```text
[ ] KEY_ENTER press event is reported
[ ] KEY_ENTER release event is reported
[ ] Physical event test reports PASS
```

---

## 14. Evidence to Preserve

Recommended reviewed evidence:

```text
validation/output/
├── source-revisions.txt
├── image-metadata-validation.txt
├── fetched-button-source.txt
├── artifact-validation.txt
├── build-summary.txt
├── layers.txt
├── resolved-custom-image-variables.txt
├── image-manifest-entries.txt
├── boot-config-entries.txt
├── overlay-info.txt
├── installed-zale-image-release.txt
├── sha256sums.txt
├── target-image-check.txt
└── target-image-event-check.txt
```

Do not commit:

```text
*.wic
*.wic.bz2
tmp/
downloads/
sstate-cache/
```

---

## 15. Final Result Template

```text
Project:
    07_custom_rpi5_image

Metadata validation:
    PASS / FAIL

Driver build:
    PASS / FAIL

Overlay build:
    PASS / FAIL

Test tools build:
    PASS / FAIL

Packagegroup build:
    PASS / FAIL

Custom image build:
    PASS / FAIL

Image identity:
    PASS / FAIL

Boot validation:
    PASS / FAIL

Driver integration:
    PASS / FAIL

Physical button event:
    PASS / FAIL / NOT RUN

Notes:
    <warnings or observations>
```
