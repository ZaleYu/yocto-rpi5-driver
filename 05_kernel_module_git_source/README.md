# Git-Sourced Out-of-Tree Kernel Module

This project packages the same software-only `simple_misc_rw` Linux kernel
module used by the previous project, but the driver source is no longer copied
into the Yocto layer.

BitBake fetches the driver from the public
`ZaleYu/rpi-linux-device-driver` Git repository at a fixed commit. The Yocto
layer stores only integration metadata, a small Makefile compatibility patch,
and a separate userspace validation application.

![workflow](docs/workflow.png)

---

## 1. Learning Goals

This project demonstrates:

- How the BitBake Git fetcher obtains source from GitHub
- How `branch`, `protocol`, and `SRCREV` control a Git fetch
- Why a fixed commit is preferred over `${AUTOREV}`
- How BitBake stores Git mirrors in `DL_DIR`
- How source is unpacked below `${WORKDIR}/git`
- How `${S}` selects one project from a multi-project repository
- How a Yocto layer carries integration patches without modifying upstream
- How `do_fetch`, `do_unpack`, and `do_patch` differ
- How `inherit module` builds the fetched source against the target kernel
- How source provenance is recorded for later validation and CI

---

## 2. Source Strategy

```text
Driver Git repository
    github.com/ZaleYu/rpi-linux-device-driver
                |
                | fixed SRCREV
                v
BitBake Git fetcher
                |
                v
DL_DIR/git2 Git mirror
                |
                v
${WORKDIR}/git working tree
                |
                v
${S} = ${WORKDIR}/git/simple_misc_rw
                |
                +-- simple_misc_rw_drv.c
                +-- Makefile
                |
                v
Yocto integration patch
                |
                v
inherit module
                |
                v
simple_misc_rw_drv.ko
```

The userspace test application remains local to this Yocto project because it
is integration and validation software rather than part of the original driver
repository.

---

## 3. Directory Structure

```text
05_kernel_module_git_source/
├── README.md
├── environment.conf
├── setup-workspace.sh
├── fetch-driver-source.sh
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
│   │       ├── simple-misc-rw_git.bb
│   │       └── files/
│   │           └── 0001-Makefile-support-Yocto-module-class.patch
│   │
│   └── recipes-apps/
│       └── simple-misc-rw-test/
│           ├── simple-misc-rw-test_1.0.bb
│           └── files/
│               └── simple_misc_rw_test.c
│
├── docs/
│   └── kernel-module-git-source-flow.md
│
└── validation/
    ├── validate-git-source-metadata.sh
    ├── validate-artifacts.sh
    ├── collect-build-evidence.sh
    ├── target-module-check.sh
    ├── git-source-validation-checklist.md
    └── output/
        └── .gitkeep
```

The module recipe intentionally does **not** contain local copies of:

```text
simple_misc_rw_drv.c
Makefile
```

Those files must come from the pinned external Git commit.

---

## 4. External Workspace

```text
~/yocto-workspace/
├── sources/
│   ├── poky/
│   └── meta-raspberrypi/
│
├── builds/
│   └── 05_kernel_module_git_source/
│
├── downloads/
│   └── git2/
│       └── github.com.ZaleYu.rpi-linux-device-driver.git/
│
└── sstate-cache/
```

The Driver repository is fetched by BitBake into the shared download cache. It
is not manually cloned beside Poky.

---

## 5. Selected Source Revision

```text
Repository:
    https://github.com/ZaleYu/rpi-linux-device-driver

Branch validation:
    main

Pinned commit:
    f86f95d2aa062fc99313bbafa13b95e8312dc1f9

Driver subdirectory:
    simple_misc_rw
```

The recipe uses a full 40-character commit ID. A moving branch name alone is
not a reproducible source revision.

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
        |
        v
04_kernel_module_local_source
```

Stage 4 should already prove that the module and userspace test design work
when the source is local to the recipe.

---

## 7. Prepare the Workspace

Run:

```bash
./setup-workspace.sh
```

The script prepares Poky, `meta-raspberrypi`, an independent Build Directory,
and this project's custom layer. It does not fetch the Driver repository
directly. Driver fetching belongs to the module recipe.

---

## 8. Validate Git Metadata

Run:

```bash
./validation/validate-git-source-metadata.sh
```

The script checks:

- GitHub repository URL
- HTTPS transport
- `main` branch validation
- Fixed 40-character `SRCREV`
- Absence of `${AUTOREV}`
- `${S}` pointing to `simple_misc_rw`
- Integration patch in `SRC_URI`
- `inherit module`
- Module autoload configuration
- Test package runtime dependency
- Recipe visibility and metadata parsing

---

## 9. Fetch, Unpack, and Patch the Driver

Run:

```bash
./fetch-driver-source.sh
```

Main tasks:

```bash
bitbake -c fetch simple-misc-rw
bitbake -c unpack simple-misc-rw
bitbake -c patch simple-misc-rw
```

The script then verifies that:

- The checked-out Git commit matches `SRCREV`
- `simple_misc_rw_drv.c` exists in `${S}`
- The upstream Makefile exists
- The Yocto compatibility patch was applied
- `modules_install` is available for the module class

---

## 10. Why an Integration Patch Is Needed

The upstream driver Makefile was written for native Raspberry Pi development:

```makefile
KDIR := /lib/modules/$(shell uname -r)/build
```

That path refers to the kernel currently running on the machine executing
`make`.

A Yocto cross-build must instead use the Raspberry Pi target kernel selected by
BitBake. The integration patch changes the wrapper Makefile to accept:

```makefile
KERNEL_SRC
```

and adds the `modules_install` target expected by the Yocto `module` class.

The patch changes build integration only. It does not change the driver's
runtime logic.

---

## 11. Build the Module

Run:

```bash
./build-kernel-module.sh
```

Main command:

```bash
bitbake simple-misc-rw
```

Expected generated package:

```text
kernel-module-simple-misc-rw-drv
```

---

## 12. Build the Test Application

Run:

```bash
./build-test-application.sh
```

Main command:

```bash
bitbake simple-misc-rw-test
```

Expected target path:

```text
/usr/bin/simple-misc-rw-test
```

---

## 13. Build the Image

Run:

```bash
./build-image.sh
```

The generated image contains:

```text
simple_misc_rw_drv.ko
simple-misc-rw-test
module autoload configuration
systemd userspace
```

---

## 14. Target Validation

After flashing and booting the image:

```bash
lsmod | grep simple_misc_rw_drv
ls -l /dev/simple_misc_rw
modinfo simple_misc_rw_drv
simple-misc-rw-test --check
```

Expected functional result:

```text
Write payload: yocto-git-source-test
Read payload: yocto-git-source-test
Status: PASS
```

Run the complete target validation script:

```bash
./target-module-check.sh
```

Optional root-only module lifecycle test:

```bash
./target-module-check.sh --reload-test
```

---

## 15. Reproducibility Rule

Do not replace the fixed revision with:

```bitbake
SRCREV = "${AUTOREV}"
```

A moving revision means that two builds made from the same Yocto project
commit can fetch different Driver source.

To intentionally update the Driver:

1. Select and review a new Driver commit.
2. Update `SRCREV` in the recipe.
3. Update `DRIVER_GIT_SRCREV` in `environment.conf`.
4. Run metadata validation.
5. Run fetch/unpack/patch validation.
6. Rebuild and retest the module and image.
7. Commit both metadata changes together.

---

## 16. Expected Result

```text
[PASS] Git recipe metadata is valid
[PASS] Driver repository fetch succeeds
[PASS] Checked-out commit matches SRCREV
[PASS] Driver subdirectory is selected through S
[PASS] Yocto Makefile patch applies
[PASS] Module builds against the target kernel
[PASS] Module package is generated
[PASS] Test package is generated
[PASS] Image contains both packages
[PASS] Module loads automatically
[PASS] /dev/simple_misc_rw exists
[PASS] Userspace round-trip test passes
```

---

## 17. Key Takeaways

- The Git repository URL identifies where source is fetched from.
- `branch` constrains revision validation but does not pin the source by itself.
- `SRCREV` selects the exact commit.
- `DL_DIR` stores a reusable Git mirror.
- `${WORKDIR}/git` is the default checkout location.
- `${S}` identifies the actual component source directory.
- A Yocto layer can maintain integration patches without forking upstream.
- Fixed source revisions are essential for reproducible image and CI builds.

---

## 18. Next Project

The next project is:

```text
06_rpi_button_driver_integration
```

It will fetch and package a real Raspberry Pi GPIO/input driver, add a Device
Tree overlay, and provide both interactive and boot-time validation.
