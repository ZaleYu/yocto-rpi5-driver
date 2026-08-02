# Local-Source Out-of-Tree Kernel Module

This project packages a software-only Linux kernel module whose source files
are stored directly inside a custom Yocto layer.

The module is based on the `simple_misc_rw` learning driver. It registers a
misc character device, creates `/dev/simple_misc_rw`, accepts data through
`write()`, and returns the stored data through `read()`.

A separate userspace test application performs an automated write/read
round-trip test. The image automatically loads the module during boot.

![workflow](docs/workflow.png)

---

## 1. Learning Goals

This project demonstrates:

- How to package an out-of-tree Linux kernel module with Yocto
- How `inherit module` integrates a recipe with the selected target kernel
- How a module Makefile uses `KERNEL_SRC`
- How local module source files are supplied with `file://`
- How a `.ko` file becomes a `kernel-module-*` package
- Why the recipe name and generated module package name are different
- How `KERNEL_MODULE_AUTOLOAD` creates boot-time module-load configuration
- How to package a separate userspace test application
- How runtime dependencies connect the test package to the module package
- How to verify the module, device node, application, and kernel logs

---

## 2. Project Scope

```text
simple_misc_rw_drv.c + Makefile
              |
              v
     simple-misc-rw_1.0.bb
              |
              v
        inherit module
              |
              v
   simple_misc_rw_drv.ko
              |
              v
kernel-module-simple-misc-rw-drv
              |
              +----------------------+
              |                      |
              v                      v
   KERNEL_MODULE_AUTOLOAD      simple-misc-rw-test
              |                      |
              +----------+-----------+
                         v
                  core-image-base
                         |
                         v
                  Raspberry Pi 5
                         |
              +----------+-----------+
              |                      |
              v                      v
  simple_misc_rw_drv loaded  /usr/bin/simple-misc-rw-test
              |
              v
      /dev/simple_misc_rw
```

This project does not require:

- GPIO hardware
- Interrupts
- Device Tree
- Device Tree overlays
- I2C or SPI
- Platform devices

---

## 3. Directory Structure

```text
04_kernel_module_local_source/
├── README.md
├── environment.conf
├── setup-workspace.sh
├── build-kernel-module.sh
├── build-test-application.sh
├── build-image.sh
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
│   ├── recipes-kernel/
│   │   └── simple-misc-rw/
│   │       ├── simple-misc-rw_1.0.bb
│   │       └── files/
│   │           ├── simple_misc_rw_drv.c
│   │           └── Makefile
│   │
│   └── recipes-apps/
│       └── simple-misc-rw-test/
│           ├── simple-misc-rw-test_1.0.bb
│           └── files/
│               └── simple_misc_rw_test.c
│
├── docs/
│   └── kernel-module-local-source-flow.md
│
└── validation/
    ├── validate-module-metadata.sh
    ├── validate-artifacts.sh
    ├── collect-build-evidence.sh
    ├── target-module-check.sh
    ├── kernel-module-validation-checklist.md
    └── output/
        └── .gitkeep
```

---

## 4. External Workspace

The Project has an independent Build Directory but reuses the source trees and
caches from the earlier projects:

```text
~/yocto-workspace/
├── sources/
│   ├── poky/
│   └── meta-raspberrypi/
├── builds/
│   ├── 01_rpi5_base_image/
│   ├── 02_custom_layer_hello/
│   ├── 03_systemd_service/
│   └── 04_kernel_module_local_source/
├── downloads/
└── sstate-cache/
```

---

## 5. Selected Components

```text
Yocto release:
    Scarthgap 5.0.18

MACHINE:
    raspberrypi5

Init manager:
    systemd

Image:
    core-image-base

Module recipe:
    simple-misc-rw

Kernel module:
    simple_misc_rw_drv.ko

Generated module package:
    kernel-module-simple-misc-rw-drv

Test recipe and package:
    simple-misc-rw-test

Target test program:
    /usr/bin/simple-misc-rw-test

Device node:
    /dev/simple_misc_rw
```

The underscore characters in the kernel module name are normalized to hyphens
in the generated OpenEmbedded package name.

---

## 6. Prerequisites

Complete these projects first:

```text
00_yocto_host_environment
        |
        v
01_rpi5_base_image
        |
        v
02_custom_layer_hello
        |
        v
03_systemd_service
```

The Stage 3 image should already boot with systemd.

---

## 7. Prepare the Workspace

Run:

```bash
./setup-workspace.sh
```

The script:

1. Creates or reuses Poky and `meta-raspberrypi`.
2. Creates an independent Stage 4 Build Directory.
3. Adds `meta-raspberrypi`.
4. Adds this project's `meta-zale-rpi5`.
5. Selects Raspberry Pi 5 and systemd.
6. Adds the kernel module package and test package to the image.
7. Confirms both recipes are visible to BitBake.
8. Records the exact external source revisions.

To update existing source trees to the configured refs:

```bash
./setup-workspace.sh --update-sources
```

---

## 8. Validate the Metadata

Run:

```bash
./validation/validate-module-metadata.sh
```

The script checks:

- Layer and recipe discovery
- Local driver source and Makefile
- Local test-application source
- `inherit module`
- `KERNEL_MODULE_AUTOLOAD`
- Generated module package name
- Test application runtime dependency
- Image package selections
- BitBake metadata parsing

Expected result:

```text
Result: PASS
```

---

## 9. Build Only the Kernel Module

Run:

```bash
./build-kernel-module.sh
```

Main command:

```bash
bitbake simple-misc-rw
```

This builds the module against the exact kernel selected for
`MACHINE = "raspberrypi5"`.

The important output is:

```text
simple_misc_rw_drv.ko
```

The module class installs it below a kernel-version-specific directory and the
kernel-module-split logic creates:

```text
kernel-module-simple-misc-rw-drv
```

---

## 10. Build Only the Test Application

Run:

```bash
./build-test-application.sh
```

Main command:

```bash
bitbake simple-misc-rw-test
```

The resulting target package installs:

```text
/usr/bin/simple-misc-rw-test
```

The test package declares a runtime dependency on:

```text
kernel-module-simple-misc-rw-drv
```

---

## 11. Build the Complete Image

Run:

```bash
./build-image.sh
```

Main command:

```bash
bitbake core-image-base
```

The image should contain:

```text
/lib/modules/<kernel-version>/.../simple_misc_rw_drv.ko
/usr/bin/simple-misc-rw-test
/etc/modules-load.d/<generated-file>.conf
```

The module-load configuration should contain:

```text
simple_misc_rw_drv
```

---

## 12. Why No Raspberry Pi Kernel Headers Are Installed Manually

A normal native out-of-tree build uses:

```bash
make -C /lib/modules/$(uname -r)/build M=$(pwd) modules
```

That builds against the currently running Ubuntu or Raspberry Pi kernel.

Yocto must instead build against the kernel selected by the target metadata.
The `module` class provides the target kernel source and build paths through
variables such as `KERNEL_SRC` and `KERNEL_PATH`.

Therefore:

```text
Ubuntu running kernel
    is not used for the target module ABI

Yocto Raspberry Pi kernel
    is used for the target module ABI
```

---

## 13. Flash and Boot

Use the Stage 1 safety-checked flashing script:

```bash
../01_rpi5_base_image/flash-image.sh \
    /dev/sdX \
    ~/yocto-workspace/builds/04_kernel_module_local_source/tmp/deploy/images/raspberrypi5/<image>.wic.bz2
```

Replace `/dev/sdX` with the confirmed whole SD-card device.

---

## 14. Manual Target Validation

After the Raspberry Pi 5 boots, run:

```bash
uname -r
lsmod | grep simple_misc_rw_drv
modinfo simple_misc_rw_drv
ls -l /dev/simple_misc_rw
cat /etc/modules-load.d/*.conf | grep simple_misc_rw_drv
simple-misc-rw-test --check
```

Expected test output contains:

```text
Device: /dev/simple_misc_rw
Write payload: yocto-local-source-test
Read payload: yocto-local-source-test
Status: PASS
```

Inspect kernel logs:

```bash
dmesg | grep simple_misc_rw
```

---

## 15. Automated Target Validation

Copy this script to the target:

```text
validation/target-module-check.sh
```

Run:

```bash
chmod +x target-module-check.sh
./target-module-check.sh | tee target-module-check.txt
```

Optional root-only unload/reload test:

```bash
./target-module-check.sh --reload-test |
    tee target-module-reload-check.txt
```

The reload test verifies:

```text
modprobe -r simple_misc_rw_drv
        |
        v
/dev/simple_misc_rw removed
        |
        v
modprobe simple_misc_rw_drv
        |
        v
/dev/simple_misc_rw recreated
        |
        v
round-trip test passes
```

---

## 16. Expected Result

```text
[PASS] Custom layer is visible
[PASS] Module recipe is visible
[PASS] Test recipe is visible
[PASS] Module recipe inherits module
[PASS] Module builds against the target kernel
[PASS] Module package is generated
[PASS] Test application package is generated
[PASS] Image contains both packages
[PASS] Module autoload configuration exists
[PASS] Raspberry Pi 5 boots
[PASS] Module loads automatically
[PASS] /dev/simple_misc_rw exists
[PASS] Userspace round-trip test passes
[PASS] Kernel logs show read/write activity
```

---

## 17. Key Takeaways

- A recipe name is not always the same as its generated package names.
- `inherit module` supplies the standard out-of-tree module build and install
  tasks.
- Kernel modules must be built against the exact target kernel configuration
  and ABI.
- `kernel-module-split` creates one package per `.ko` by default.
- `KERNEL_MODULE_AUTOLOAD` creates boot-time module-load configuration.
- Building a recipe does not automatically install the resulting package into
  every image.
- A userspace test application should verify the driver through its public
  interface instead of adding test-only kernel APIs.
- This software-only module isolates Yocto integration from hardware and
  Device Tree issues.

---

## 18. Next Project

The next project is:

```text
05_kernel_module_git_source
```

It will build the same driver from a pinned commit in an external Git
repository instead of copying the source into the recipe's `files/` directory.
