# Raspberry Pi 5 Base Image Flow

## 1. Purpose

This document explains how the first Raspberry Pi 5 Yocto image moves from
external metadata repositories to a bootable SD card.

No custom software is introduced in this project. The goal is to validate the
standard BSP path first.

---

## 2. Main Components

```text
Poky
├── BitBake
├── OpenEmbedded Core metadata
├── Poky distribution configuration
└── Reference image recipes

meta-raspberrypi
├── Raspberry Pi machine configuration
├── Raspberry Pi Linux kernel metadata
├── Firmware and boot files
├── Device Trees
└── WIC image configuration
```

The two source trees are stored beside each other in the external workspace.

---

## 3. Build Configuration Flow

```text
setup-workspace.sh
        |
        +-- Clone Poky
        |
        +-- Clone meta-raspberrypi
        |
        +-- source oe-init-build-env
        |
        +-- Create Build Directory
        |
        +-- Add meta-raspberrypi layer
        |
        '-- Append local.conf settings
                    |
                    v
        MACHINE = "raspberrypi5"
        DISTRO = "poky"
        LICENSE_FLAGS_ACCEPTED += "synaptics-killswitch"
```

The actual build configuration is stored outside the Git project:

```text
~/yocto-workspace/builds/01_rpi5_base_image/conf/
├── bblayers.conf
└── local.conf
```

---

## 4. BitBake Build Flow

```text
bitbake core-image-base
        |
        v
Parse layers and recipes
        |
        v
Create task dependency graph
        |
        v
Fetch source code
        |
        v
Unpack and patch
        |
        v
Configure and compile
        |
        v
Install into package staging areas
        |
        v
Create binary packages
        |
        v
Construct root filesystem
        |
        v
Combine boot and rootfs partitions
        |
        v
Generate WIC image and deployment files
```

BitBake executes many independent tasks. It can reuse matching results from the
shared-state cache instead of rebuilding every task.

---

## 5. Output Flow

```text
Build Directory
└── tmp/deploy/images/raspberrypi5/
    ├── Linux kernel image
    ├── Raspberry Pi 5 DTB
    ├── Boot firmware files
    ├── Root filesystem artifacts
    ├── Package manifest
    ├── WIC block map
    └── Compressed WIC disk image
                    |
                    v
              bmaptool copy
                    |
                    v
                 SD card
                    |
                    v
              Raspberry Pi 5
```

The `.wic.bz2` file represents the complete deployable storage image. It is not
copied into the Git repository because it is generated, large, and reproducible
from source and configuration.

---

## 6. Raspberry Pi 5 Boot Flow

```text
Power applied
    |
    v
Raspberry Pi boot firmware
    |
    v
Read boot configuration and boot files
    |
    v
Load Linux kernel
    |
    v
Load Raspberry Pi 5 Device Tree
    |
    v
Kernel initializes CPU, memory, and devices
    |
    v
Mount root filesystem from SD card
    |
    v
Start PID 1 / init system
    |
    v
Start console and reach login or shell
```

A successful result therefore requires more than a successful compile. The
complete chain must work from firmware to userspace.

---

## 7. Validation Layers

### Host Artifact Validation

Checks that the build produced:

- Compressed WIC image
- WIC block map
- Image package manifest
- Kernel image
- Raspberry Pi 5 Device Tree

### Deployment Validation

Checks that:

- Correct SD-card device was selected
- Device was not mounted
- `bmaptool` completed without error
- Data was synchronized

### Target Boot Validation

Checks that:

- Device Tree reports Raspberry Pi 5
- Architecture is `aarch64`
- Linux kernel is running
- Poky root filesystem is mounted
- PID 1 is running
- No obvious fatal kernel error pattern is present

---

## 8. Why This Project Comes First

Later projects add several possible sources of failure:

```text
Custom layer
Custom recipe
Application packaging
systemd service
Kernel module
Device Tree overlay
GPIO hardware
Validation service
```

By proving the unmodified Raspberry Pi 5 BSP image first, later failures can be
classified more accurately:

```text
Base image still boots
    |
    +-- New recipe fails
    |       -> Packaging or recipe problem
    |
    +-- Module fails to load
    |       -> Kernel-module integration problem
    |
    '-- Hardware driver does not probe
            -> Device Tree, GPIO, IRQ, or driver problem
```

This creates a known-good system baseline for every later exercise.
