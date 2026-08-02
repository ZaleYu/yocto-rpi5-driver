# Local-Source Kernel Module Flow

## 1. Purpose

This document explains how a driver source file stored inside a Yocto layer is
compiled against the target Raspberry Pi kernel, split into a module package,
installed into an image, automatically loaded, and tested from userspace.

---

## 2. Source Layout

```text
recipes-kernel/simple-misc-rw/
├── simple-misc-rw_1.0.bb
└── files/
    ├── simple_misc_rw_drv.c
    └── Makefile
```

The recipe uses:

```bitbake
SRC_URI = " \
    file://simple_misc_rw_drv.c \
    file://Makefile \
"
```

The source is local to the Yocto integration project. No network fetch is
required for this driver recipe.

---

## 3. `inherit module`

```text
simple-misc-rw_1.0.bb
        |
        v
inherit module
        |
        +-- Depend on the selected kernel build metadata
        +-- Provide KERNEL_SRC and KERNEL_PATH
        +-- Run the external module compile flow
        +-- Run modules_install into ${D}
        '-- Split installed .ko files into module packages
```

The module is built against the kernel selected by the Raspberry Pi 5 machine
metadata, not the Ubuntu VM's currently running kernel.

---

## 4. Module Makefile Flow

```make
obj-m := simple_misc_rw_drv.o
```

This tells Kbuild to produce:

```text
simple_misc_rw_drv.ko
```

Yocto invokes the external Makefile with the target kernel location:

```text
make -C ${KERNEL_SRC} M=${WORKDIR} modules
```

Conceptually:

```text
Driver C source
    +
Target kernel headers/configuration
    +
Target cross compiler
        |
        v
ARM64 kernel module with matching target ABI
```

---

## 5. Recipe Name, Module Name, and Package Name

These names are related but are not identical:

```text
Recipe:
    simple-misc-rw

Source/object basename:
    simple_misc_rw_drv

Kernel module file:
    simple_misc_rw_drv.ko

Generated package:
    kernel-module-simple-misc-rw-drv
```

The module package uses OpenEmbedded package-name normalization, so underscore
characters become hyphens.

---

## 6. Autoload Flow

The module recipe contains:

```bitbake
KERNEL_MODULE_AUTOLOAD += "simple_misc_rw_drv"
```

Image construction then creates a modules-load configuration:

```text
/etc/modules-load.d/<module-related-name>.conf
```

Its content includes:

```text
simple_misc_rw_drv
```

Boot flow:

```text
systemd PID 1
    |
    v
systemd-modules-load.service
    |
    v
read /etc/modules-load.d/*.conf
    |
    v
modprobe simple_misc_rw_drv
    |
    v
module_init(simple_misc_init)
    |
    v
misc_register()
    |
    v
/dev/simple_misc_rw
```

---

## 7. Userspace Test Package

The test application is packaged separately:

```text
recipes-apps/simple-misc-rw-test/
├── simple-misc-rw-test_1.0.bb
└── files/
    └── simple_misc_rw_test.c
```

It declares:

```bitbake
RDEPENDS:${PN} += "kernel-module-simple-misc-rw-drv"
```

This expresses the runtime relationship:

```text
simple-misc-rw-test
        |
        '-- requires kernel-module-simple-misc-rw-drv
```

---

## 8. Runtime I/O Flow

```text
simple-misc-rw-test
        |
        | open + write
        v
/dev/simple_misc_rw
        |
        v
simple_misc_write()
        |
        v
copy_from_user()
        |
        v
kernel_buffer
        |
        | reopen + read
        v
simple_misc_read()
        |
        v
copy_to_user()
        |
        v
userspace comparison
        |
        v
PASS / FAIL
```

The application closes and reopens the device between write and read so the
read file position begins at zero without requiring an `llseek()` operation.

---

## 9. Validation Layers

### Metadata Validation

Checks the layer, recipes, source files, module class, autoload variable,
package dependency, and image package list.

### Build Validation

Checks that the module and test recipes build and create package metadata.

### Image Validation

Checks the image manifest, module file, test binary, and modules-load
configuration inside the staged root filesystem.

### Target Validation

Checks module load state, device-node type, `modinfo`, userspace round-trip
I/O, kernel logs, and optional unload/reload behavior.

---

## 10. Why This Driver Is Used First

The driver is software-only. A failure can therefore be narrowed to:

```text
Recipe metadata
Module Makefile
Target kernel compatibility
Package installation
Module autoload
Device-node creation
Userspace I/O
```

It does not introduce hardware wiring, pin numbering, Device Tree matching,
GPIO ownership, IRQ configuration, or debounce behavior. Those topics are
introduced later with the Raspberry Pi button driver.
