# Custom Raspberry Pi 5 Image Flow

## 1. Purpose

This document explains the transition from an experimental image customization
to a version-controlled product image.

The hardware integration is already proven by the previous project. Stage 7
changes how the final software composition is described and reproduced.

---

## 2. Experimental Composition

The earlier Build Directory selected packages directly:

```text
local.conf
    |
    +-- IMAGE_INSTALL:append
    |       +-- kernel-module-rpi-button-input
    |       '-- rpi-button-test
    |
    +-- IMAGE_BOOT_FILES:append
    |       '-- rpi-button.dtbo
    |
    '-- RPI_EXTRA_CONFIG:append
            '-- dtoverlay=rpi-button
```

This is useful during bring-up because it is quick to change, but the product
content is coupled to one Build Directory.

---

## 3. Product Composition

Stage 7 moves image composition into the custom layer:

```text
meta-zale-rpi5
    |
    +-- packagegroup-zale-rpi5.bb
    |       '-- package selection
    |
    +-- zale-rpi5-image.bb
    |       +-- base image selection
    |       +-- product packagegroup
    |       '-- boot-file mapping
    |
    '-- zale-image-release_1.0.bb
            '-- target image identity
```

The Build Directory still selects the target machine, distribution, init
manager, cache paths, and Raspberry Pi firmware option.

---

## 4. Packagegroup Flow

```text
packagegroup-zale-rpi5
        |
        +-- packagegroup-zale-rpi5-runtime
        |       +-- kernel-module-rpi-button-input
        |       '-- zale-image-release
        |
        '-- packagegroup-zale-rpi5-validation
                '-- rpi-button-test
```

The top-level packagegroup is the public product feature set.

The runtime subgroup contains software required by the product during normal
operation.

The validation subgroup contains diagnostics and test tools used to demonstrate
and verify the integration.

---

## 5. Machine-Specific Architecture

The packagegroup depends on:

```text
kernel-module-rpi-button-input
```

That package is built for the selected target kernel and machine. The
packagegroup therefore sets:

```bitbake
PACKAGE_ARCH = "${MACHINE_ARCH}"
```

before:

```bitbake
inherit packagegroup
```

Conceptually:

```text
Machine-specific module package
        |
        v
Machine-specific packagegroup
        |
        v
Raspberry Pi 5 product image
```

Treating the packagegroup as architecture-independent could create package-feed
or dependency-resolution mismatches.

---

## 6. Custom Image Flow

```text
core-image-base.bb
        |
        | required by
        v
zale-rpi5-image.bb
        |
        +-- IMAGE_INSTALL:append
        |       '-- packagegroup-zale-rpi5
        |
        +-- do_image_wic dependency
        |       '-- rpi-button-overlay:do_deploy
        |
        +-- IMAGE_BOOT_FILES
        |       '-- overlays/rpi-button.dtbo
        |
        '-- IMAGE_ROOTFS_EXTRA_SPACE
                '-- validation/log capacity
```

The image recipe inherits all normal `core-image-base` behavior and adds the
product-specific feature set.

---

## 7. Overlay Build and Boot Flow

```text
rpi-button-overlay_git.bb
        |
        v
dtc-native
        |
        v
rpi-button.dtbo
        |
        v
do_deploy
        |
        v
DEPLOY_DIR/rpi-button.dtbo
        |
        v
IMAGE_BOOT_FILES
        |
        v
FAT boot partition/overlays/rpi-button.dtbo
```

At the same time, the global Raspberry Pi configuration provides:

```text
dtoverlay=rpi-button
```

Boot flow:

```text
Raspberry Pi firmware
        |
        +-- reads config.txt
        |
        +-- loads overlays/rpi-button.dtbo
        |
        v
Device Tree node created
        |
        v
Linux platform Driver match
```

The overlay file must be present and the `dtoverlay=` line must also be present.
Either one without the other is incomplete.

---

## 8. Image Identity Flow

```text
zale-image-release_1.0.bb
        |
        v
do_install()
        |
        v
${D}/etc/zale-image-release
        |
        v
zale-image-release package
        |
        v
packagegroup-zale-rpi5-runtime
        |
        v
zale-rpi5-image root filesystem
        |
        v
/etc/zale-image-release
```

The identity file proves that the target booted the custom image rather than an
earlier `core-image-base` artifact.

---

## 9. Metadata Validation Flow

```text
validate-image-metadata.sh
        |
        +-- custom image exists
        +-- packagegroup exists
        +-- release recipe exists
        +-- PACKAGE_ARCH precedes inherit packagegroup
        +-- runtime and validation groups exist
        +-- image selects packagegroup
        +-- image owns IMAGE_BOOT_FILES
        +-- local.conf does not own IMAGE_INSTALL
        +-- local.conf does not own IMAGE_BOOT_FILES
        +-- RPI_EXTRA_CONFIG enables overlay
        '-- all recipes parse
```

This validation occurs before expensive compilation.

---

## 10. Artifact Validation Flow

```text
zale-rpi5-image build
        |
        +-- .wic.bz2
        +-- .wic.bmap
        +-- .manifest
        +-- rpi-button.dtbo
        +-- rootfs staging directory
        |
        v
validate-artifacts.sh
        |
        +-- product packagegroups in manifest
        +-- release identity in rootfs
        +-- module in rootfs
        +-- test tools in rootfs
        +-- service enabled
        +-- overlay deployed
        '-- config.txt enables overlay
```

---

## 11. Target Validation Flow

```text
Raspberry Pi 5 boots zale-rpi5-image
        |
        +-- /etc/zale-image-release
        +-- systemd as PID 1
        +-- Device Tree overlay node
        +-- rpi_button_input module
        +-- platform Driver binding
        +-- Linux input event node
        +-- boot validation service
        |
        v
Optional physical button press/release
        |
        v
EV_KEY / KEY_ENTER
        |
        v
PASS
```

---

## 12. Main Design Principle

```text
Build configuration
    selects how and where to build

Packagegroup
    selects a reusable software feature set

Image recipe
    selects the final root filesystem and image construction

BSP configuration
    controls Raspberry Pi firmware behavior

Validation
    proves the generated product works on real hardware
```
