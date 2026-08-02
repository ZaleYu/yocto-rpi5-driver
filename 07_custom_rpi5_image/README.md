# Custom Raspberry Pi 5 Product Image

This project converts the Raspberry Pi 5 Driver integration from an
experimental `local.conf` customization into a version-controlled product
image.

The previous project proved that the GPIO button Driver, Device Tree overlay,
test tools, and systemd validation service work together. This project keeps
that complete hardware stack and adds three product-level Yocto components:

- `packagegroup-zale-rpi5`
- `zale-rpi5-image`
- `zale-image-release`

The final build command is no longer:

```text
bitbake core-image-base
```

It becomes:

```text
bitbake zale-rpi5-image
```

![workflow](docs/workflow.png)

---

## 1. Learning Goals

This project demonstrates:

- Why production package selection should not remain in `local.conf`
- How a custom packagegroup describes a reusable product feature set
- How packagegroups can be divided into runtime and validation subgroups
- Why a machine-specific packagegroup needs `PACKAGE_ARCH = "${MACHINE_ARCH}"`
- How a custom image recipe can reuse `core-image-base`
- How the custom image selects one top-level product packagegroup
- How image-specific boot files belong in the custom image recipe
- Why `RPI_EXTRA_CONFIG` remains a global Raspberry Pi BSP setting
- How to add a product identity file to the target root filesystem
- How the generated artifact name changes from `core-image-base-*` to
  `zale-rpi5-image-*`
- How to validate the product image at metadata, artifact, boot, Driver, and
  physical-event levels

---

## 2. Project Evolution

Stage 6 used Build Directory configuration:

```text
local.conf
├── IMAGE_INSTALL:append
├── IMAGE_BOOT_FILES:append
└── RPI_EXTRA_CONFIG:append
```

Stage 7 uses product metadata:

```text
packagegroup-zale-rpi5.bb
    Defines installed product packages

zale-rpi5-image.bb
    Defines the final product image and boot files

local.conf
    Selects machine, distribution, init manager, caches, and BSP settings
```

The package list and custom-image boot-file mapping are now stored in the Git
repository as part of the custom layer.

---

## 3. Complete Architecture

```text
Pinned Driver Git source
        |
        +----------------------------+
        |                            |
        v                            v
rpi-button-input recipe      rpi-button-overlay recipe
        |                            |
        v                            v
kernel-module package         rpi-button.dtbo
        |                            |
        +-------------+--------------+
                      |
                      v
          packagegroup-zale-rpi5
              |             |
              |             +-- validation subgroup
              |                     '-- rpi-button-test
              |
              '-- runtime subgroup
                      +-- kernel-module-rpi-button-input
                      '-- zale-image-release
                              |
                              v
                      zale-rpi5-image
                              |
                              +-- core-image-base
                              +-- product packagegroup
                              +-- overlay boot-file mapping
                              |
                              v
                  zale-rpi5-image-*.wic.bz2
```

---

## 4. Directory Structure

```text
07_custom_rpi5_image/
├── README.md
├── environment.conf
├── setup-workspace.sh
├── fetch-button-source.sh
├── build-button-driver.sh
├── build-device-tree-overlay.sh
├── build-test-tools.sh
├── build-packagegroup.sh
├── build-custom-image.sh
│
├── config/
│   ├── local.conf.fragment
│   └── bblayers.conf.example
│
├── meta-zale-rpi5/
│   ├── COPYING.MIT
│   ├── conf/
│   │   └── layer.conf
│   │
│   ├── recipes-core/
│   │   ├── images/
│   │   │   └── zale-rpi5-image.bb
│   │   ├── packagegroups/
│   │   │   └── packagegroup-zale-rpi5.bb
│   │   └── zale-image-release/
│   │       └── zale-image-release_1.0.bb
│   │
│   ├── recipes-kernel/
│   │   └── rpi-button-input/
│   │       ├── rpi-button-input_git.bb
│   │       └── files/
│   │           ├── 0001-Makefile-support-Yocto-module-class.patch
│   │           └── 0002-platform-driver-use-remove-new-for-linux-6.6.patch
│   │
│   ├── recipes-bsp/
│   │   └── rpi-button-overlay/
│   │       └── rpi-button-overlay_git.bb
│   │
│   └── recipes-test/
│       └── rpi-button-test/
│           ├── rpi-button-test_1.0.bb
│           └── files/
│               ├── rpi_button_test.c
│               ├── rpi_button_validate.c
│               └── rpi-button-validation.service
│
├── docs/
│   └── custom-rpi5-image-flow.md
│
└── validation/
    ├── validate-image-metadata.sh
    ├── validate-artifacts.sh
    ├── collect-build-evidence.sh
    ├── target-image-check.sh
    ├── custom-image-validation-checklist.md
    └── output/
        └── .gitkeep
```

---

## 5. External Workspace

Large source repositories, downloads, shared state, and generated output remain
outside the Git learning repository:

```text
~/yocto-workspace/
├── sources/
│   ├── poky/
│   └── meta-raspberrypi/
├── builds/
│   └── 07_custom_rpi5_image/
├── downloads/
└── sstate-cache/
```

---

## 6. Selected Baseline

```text
Yocto release:
    Scarthgap 5.0.18

Machine:
    raspberrypi5

Distribution:
    poky

Init manager:
    systemd

Base image:
    core-image-base

Custom image:
    zale-rpi5-image

Product packagegroup:
    packagegroup-zale-rpi5

Image identity package:
    zale-image-release

Driver package:
    kernel-module-rpi-button-input

Validation package:
    rpi-button-test

Device Tree overlay:
    rpi-button.dtbo
```

---

## 7. Product Packagegroup

The custom image installs one top-level package:

```text
packagegroup-zale-rpi5
```

That packagegroup composes:

```text
packagegroup-zale-rpi5
├── packagegroup-zale-rpi5-runtime
│   ├── kernel-module-rpi-button-input
│   └── zale-image-release
│
└── packagegroup-zale-rpi5-validation
    └── rpi-button-test
```

This organization makes later expansion straightforward. For example, a future
production image could omit the validation subgroup while keeping the runtime
subgroup.

---

## 8. Custom Image Recipe

The custom image recipe reuses the proven base image:

```bitbake
require recipes-core/images/core-image-base.bb
```

It then adds the product packagegroup:

```bitbake
IMAGE_INSTALL:append = " packagegroup-zale-rpi5"
```

It also owns the image-specific overlay boot-file mapping:

```bitbake
do_image_wic[depends] += "rpi-button-overlay:do_deploy"
IMAGE_BOOT_FILES:append = " rpi-button.dtbo;overlays/rpi-button.dtbo"
```

The build output is therefore named after the custom image recipe instead of
the reference image.

---

## 9. Why `RPI_EXTRA_CONFIG` Remains in `local.conf`

`IMAGE_INSTALL` and `IMAGE_BOOT_FILES` are image construction variables, so
Stage 7 moves them into version-controlled image metadata.

`RPI_EXTRA_CONFIG` is different. It is consumed by the Raspberry Pi BSP's
`rpi-config` recipe while generating `config.txt`. It must therefore be visible
as a global build/BSP setting.

The Project keeps only this Raspberry Pi firmware setting in the Build
Directory configuration:

```bitbake
RPI_EXTRA_CONFIG:append = "\ndtoverlay=rpi-button"
```

This distinction is intentional:

```text
Product packages
    -> packagegroup and image recipe

Image boot-file contents
    -> image recipe

Raspberry Pi firmware configuration generation
    -> global BSP configuration
```

---

## 10. Image Identity

The `zale-image-release` recipe installs:

```text
/etc/zale-image-release
```

Expected content:

```text
IMAGE_NAME=zale-rpi5-image
IMAGE_VERSION=1.0
PROJECT_STAGE=07_custom_rpi5_image
TARGET_MACHINE=raspberrypi5
DISTRO=poky
FEATURE_SET=rpi-button-driver
PACKAGEGROUP=packagegroup-zale-rpi5
```

This gives the target and validation scripts an explicit way to distinguish the
custom product image from a generic reference image.

---

## 11. Prepare the Workspace

Run:

```bash
./setup-workspace.sh
```

The script:

1. Creates or reuses Poky and `meta-raspberrypi`.
2. Creates the independent Stage 7 Build Directory.
3. Adds `meta-raspberrypi` and `meta-zale-rpi5`.
4. Applies the Stage 7 `local.conf` fragment.
5. Confirms all Driver, overlay, test, release, packagegroup, and image recipes
   are visible.
6. Records exact source revisions.

To update existing external sources to the configured refs:

```bash
./setup-workspace.sh --update-sources
```

---

## 12. Validate Image Metadata

Run:

```bash
./validation/validate-image-metadata.sh
```

The script verifies:

- The custom image requires `core-image-base`
- The custom image installs `packagegroup-zale-rpi5`
- The custom image owns the overlay boot-file mapping
- The packagegroup inherits `packagegroup`
- `PACKAGE_ARCH` is set before `inherit packagegroup`
- Runtime and validation subgroups are present
- The image identity package is present
- `local.conf` no longer contains `IMAGE_INSTALL`
- `local.conf` no longer contains `IMAGE_BOOT_FILES`
- The Raspberry Pi overlay enable line remains configured
- BitBake discovers and parses all relevant recipes

---

## 13. Build Components Separately

Observe Git fetch and patch integration:

```bash
./fetch-button-source.sh
```

Build the Driver:

```bash
./build-button-driver.sh
```

Build the Device Tree overlay:

```bash
./build-device-tree-overlay.sh
```

Build the test tools and systemd service:

```bash
./build-test-tools.sh
```

Build the product packagegroup:

```bash
./build-packagegroup.sh
```

---

## 14. Build the Custom Image

Run:

```bash
./build-custom-image.sh
```

Main BitBake command:

```bash
bitbake zale-rpi5-image
```

Expected deploy path:

```text
~/yocto-workspace/builds/07_custom_rpi5_image/
└── tmp/deploy/images/raspberrypi5/
    ├── zale-rpi5-image-raspberrypi5*.wic.bz2
    ├── zale-rpi5-image-raspberrypi5*.wic.bmap
    ├── zale-rpi5-image-raspberrypi5*.manifest
    └── rpi-button.dtbo
```

---

## 15. Validate Build Artifacts

Run:

```bash
./validation/validate-artifacts.sh
```

The script checks:

- Custom image filename and compressed WIC integrity
- Custom image package manifest
- Product packagegroup and subgroup packages
- Image identity package
- Driver module and test package
- Device Tree overlay and compatible string
- Generated `config.txt`
- `/etc/zale-image-release`
- Module autoload configuration
- systemd validation service installation and enablement

Collect GitHub-friendly evidence:

```bash
./validation/collect-build-evidence.sh
```

---

## 16. Flash and Boot

Use the Stage 1 safety-checked flashing script:

```bash
../01_rpi5_base_image/flash-image.sh \
    /dev/sdX \
    ~/yocto-workspace/builds/07_custom_rpi5_image/tmp/deploy/images/raspberrypi5/<zale-rpi5-image>.wic.bz2
```

Replace `/dev/sdX` with the confirmed whole-disk SD-card device.

---

## 17. Target Validation

After booting the Raspberry Pi 5, inspect the custom image identity:

```bash
cat /etc/zale-image-release
```

Run the complete non-interactive validation:

```bash
chmod +x target-image-check.sh
./target-image-check.sh | tee target-image-check.txt
```

Add a physical press/release test:

```bash
./target-image-check.sh --event-test --timeout 30 |
    tee target-image-event-check.txt
```

---

## 18. Expected Result

```text
[PASS] Custom image recipe is visible
[PASS] Product packagegroup is visible
[PASS] local.conf does not contain IMAGE_INSTALL
[PASS] zale-rpi5-image builds
[PASS] Artifact names use zale-rpi5-image
[PASS] Manifest contains product packagegroups
[PASS] /etc/zale-image-release identifies Stage 7
[PASS] rpi-button.dtbo is available to the boot partition
[PASS] config.txt enables dtoverlay=rpi-button
[PASS] rpi_button_input loads automatically
[PASS] Platform Driver binds
[PASS] Input device is created
[PASS] systemd boot validation succeeds
[PASS] Physical press and release report KEY_ENTER
```

---

## 19. Key Takeaways

- `local.conf` is suitable for developer and Build Directory configuration.
- Product package selection belongs in version-controlled metadata.
- A packagegroup describes a reusable feature set rather than an image format.
- A custom image recipe chooses packagegroups and image-specific construction
  behavior.
- A machine-specific packagegroup must not be treated as `allarch`.
- A custom image can reuse a known-good reference image and add product content.
- Device Tree overlay compilation, boot-partition placement, and firmware
  activation are three separate operations.
- Product identity should be directly observable on the target.
- A build is complete only after metadata, artifacts, boot state, Driver state,
  and hardware events have been validated.

---

## 20. Next Project

The next project is:

```text
08_boot_validation_framework
```

It will formalize reusable boot checks, structured PASS/FAIL evidence, and
failure collection for the complete custom image.
