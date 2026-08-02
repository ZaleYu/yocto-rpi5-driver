# Git Source Validation Checklist

## 1. Metadata

```bash
./setup-workspace.sh
./validation/validate-git-source-metadata.sh
```

Confirm:

```text
[ ] GitHub URL is correct
[ ] HTTPS transport is selected
[ ] Branch validation is main
[ ] SRCREV is a full fixed commit
[ ] AUTOREV is not used
[ ] S selects simple_misc_rw
[ ] Integration patch is included
[ ] Recipe inherits module
[ ] Module autoload is configured
```

---

## 2. Fetch, Unpack, and Patch

```bash
./fetch-driver-source.sh
```

Confirm:

```text
[ ] do_fetch succeeds
[ ] do_unpack succeeds
[ ] do_patch succeeds
[ ] Driver C source exists in resolved S
[ ] Upstream Makefile exists in resolved S
[ ] Resolved SRCREV matches environment.conf
[ ] Checked-out commit matches SRCREV when Git metadata is available
[ ] Makefile contains KERNEL_SRC support
[ ] Makefile contains modules_install
```

---

## 3. Module Build

```bash
./build-kernel-module.sh
```

Confirm:

```text
[ ] Target kernel dependencies resolve
[ ] Patch remains applied
[ ] simple_misc_rw_drv.ko builds
[ ] kernel-module-simple-misc-rw-drv is generated
```

---

## 4. Test Application

```bash
./build-test-application.sh
```

Confirm:

```text
[ ] Test application cross-compiles
[ ] Runtime dependency resolves to the module package
[ ] /usr/bin/simple-misc-rw-test is packaged
```

---

## 5. Image

```bash
./build-image.sh
```

Confirm:

```text
[ ] WIC image exists
[ ] Manifest contains module package
[ ] Manifest contains test package
[ ] Module exists below /lib/modules
[ ] Test app exists below /usr/bin
[ ] Module autoload file exists
```

---

## 6. Target

```bash
./target-module-check.sh
```

Confirm:

```text
[ ] Module is loaded
[ ] Device node exists
[ ] vermagic matches the running kernel
[ ] Autoload configuration exists
[ ] Git-source round-trip test passes
[ ] Kernel logs show Driver activity
```

Optional:

```bash
./target-module-check.sh --reload-test
```

---

## 7. Evidence

Recommended files:

```text
validation/output/
├── source-revisions.txt
├── git-source-metadata-validation.txt
├── fetched-driver-source.txt
├── module-package-files.txt
├── artifact-validation.txt
├── build-summary.txt
├── resolved-git-variables.txt
├── image-manifest-entries.txt
├── sha256sums.txt
└── target-module-check.txt
```

Do not commit BitBake download mirrors, Build Directories, or image binaries.
