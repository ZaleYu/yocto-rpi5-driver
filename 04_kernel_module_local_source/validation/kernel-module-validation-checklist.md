# Local Kernel Module Validation Checklist

## 1. Metadata

Run:

```bash
./setup-workspace.sh
./validation/validate-module-metadata.sh
```

Confirm:

```text
[ ] Custom layer is configured
[ ] simple-misc-rw recipe is visible
[ ] simple-misc-rw-test recipe is visible
[ ] Driver source is local to the recipe
[ ] Module Makefile uses KERNEL_SRC
[ ] Recipe inherits module
[ ] KERNEL_MODULE_AUTOLOAD is configured
[ ] Test package depends on the generated module package
[ ] Image package list includes both packages
```

---

## 2. Module Recipe Build

Run:

```bash
./build-kernel-module.sh
```

Confirm:

```text
[ ] Target kernel dependencies build successfully
[ ] do_compile succeeds
[ ] simple_misc_rw_drv.ko is generated
[ ] do_install succeeds
[ ] module package is generated
[ ] Package name is kernel-module-simple-misc-rw-drv
```

---

## 3. Test Application Build

Run:

```bash
./build-test-application.sh
```

Confirm:

```text
[ ] C application cross-compiles
[ ] do_install installs /usr/bin/simple-misc-rw-test
[ ] Package is generated
[ ] Runtime dependency resolves
```

---

## 4. Image Build

Run:

```bash
./build-image.sh
```

Confirm:

```text
[ ] WIC image exists
[ ] Image manifest contains kernel-module-simple-misc-rw-drv
[ ] Image manifest contains simple-misc-rw-test
[ ] Root filesystem contains simple_misc_rw_drv.ko
[ ] Root filesystem contains /usr/bin/simple-misc-rw-test
[ ] Root filesystem contains module autoload configuration
```

---

## 5. Target Boot

After flashing and booting:

```bash
uname -m
uname -r
lsmod | grep simple_misc_rw_drv
ls -l /dev/simple_misc_rw
```

Confirm:

```text
[ ] Architecture is aarch64
[ ] Module is loaded automatically
[ ] Device node exists
[ ] Device node is a character device
```

---

## 6. Functional Test

Run:

```bash
simple-misc-rw-test --check
```

Expected:

```text
Status: PASS
```

Additional manual tests:

```bash
simple-misc-rw-test --write "hello-yocto"
simple-misc-rw-test --read
simple-misc-rw-test --round-trip "second-test"
```

Confirm:

```text
[ ] Write succeeds
[ ] Read returns exact stored bytes
[ ] Round-trip comparison succeeds
```

---

## 7. Kernel Log

Run:

```bash
dmesg | grep simple_misc_rw
```

Confirm messages for:

```text
[ ] Module loaded
[ ] Device node created
[ ] Device opened
[ ] Data written
[ ] Data read
[ ] Device closed
```

---

## 8. Optional Reload Test

Run as root:

```bash
./target-module-check.sh --reload-test |
    tee target-module-reload-check.txt
```

Confirm:

```text
[ ] Module unloads
[ ] Device node disappears
[ ] Module reloads
[ ] Device node reappears
[ ] Round-trip test still passes
```

---

## 9. Evidence

Recommended reviewed files:

```text
validation/output/
├── source-revisions.txt
├── module-metadata-validation.txt
├── artifact-validation.txt
├── build-summary.txt
├── module-recipe-discovery.txt
├── test-recipe-discovery.txt
├── resolved-recipe-variables.txt
├── module-package-files.txt
├── test-package-files.txt
├── image-manifest-entries.txt
├── installed-module-info.txt
├── module-autoload-config.txt
├── target-module-check.txt
└── target-module-reload-check.txt
```

Do not commit large generated build directories or WIC images.

---

## 10. Final Result

```text
Project:
    04_kernel_module_local_source

Metadata validation:
    PASS / FAIL

Module recipe build:
    PASS / FAIL

Test application build:
    PASS / FAIL

Image build:
    PASS / FAIL

Module autoload:
    PASS / FAIL

Device node:
    /dev/simple_misc_rw

Functional round-trip:
    PASS / FAIL

Unload/reload test:
    PASS / FAIL / NOT RUN
```
