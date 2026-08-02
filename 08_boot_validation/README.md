# Raspberry Pi 5 Boot Validation Framework

This project adds a reusable boot-validation framework to the custom Raspberry
Pi 5 Yocto image created in the previous project.

The previous image already integrated:

- A custom `zale-rpi5-image` recipe
- `packagegroup-zale-rpi5`
- A pinned GPIO button Driver
- A Device Tree overlay
- Module autoload
- Linux input-event test tools
- A Driver-specific systemd validation service

This project does not add another hardware feature. Instead, it validates the
complete image after boot, writes machine-readable PASS/FAIL evidence, creates a
runtime readiness marker, and automatically collects diagnostics when any check
fails.

![workflow](docs/workflow.png)

---

## 1. Learning Goals

This project demonstrates:

- How to separate component validation from whole-image validation
- How to run a systemd oneshot validator after prerequisite services
- How `After=` controls ordering without creating a hard dependency
- How `Wants=` pulls a prerequisite validation service into the transaction
- How `OnFailure=` starts a dedicated diagnostics collector
- Why the failure collector must be installed but not enabled independently
- How to create persistent validation directories with `systemd-tmpfiles`
- How to write both human-readable logs and machine-readable result files
- How to expose a `/run` readiness marker for dependent services
- How to distinguish static image validation from runtime boot validation
- How to rerun validation without rebuilding or rebooting the image
- How to preserve evidence suitable for GitHub, CI, and failure analysis

---

## 2. Validation Layers

```text
Build-time metadata validation
        |
        v
Image artifact validation
        |
        v
Raspberry Pi 5 boot
        |
        v
Driver-specific validation
        |
        v
Whole-image boot validation
        |
        +-- PASS -> ready marker + result files
        |
        '-- FAIL -> OnFailure diagnostics collection
```

The framework deliberately keeps these layers separate.

A successful BitBake build proves that metadata and compilation are valid. It
does not prove that the target booted, that systemd started the expected units,
or that the Driver bound to the Device Tree node.

---

## 3. Directory Structure

```text
08_boot_validation/
├── README.md
├── environment.conf
├── setup-workspace.sh
├── fetch-button-source.sh
├── build-button-driver.sh
├── build-device-tree-overlay.sh
├── build-test-tools.sh
├── build-boot-validation.sh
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
│   ├── recipes-test/
│   │   └── rpi-button-test/
│   │       ├── rpi-button-test_1.0.bb
│   │       └── files/
│   │           ├── rpi_button_test.c
│   │           ├── rpi_button_validate.c
│   │           └── rpi-button-validation.service
│   │
│   └── recipes-validation/
│       └── zale-boot-validation/
│           ├── zale-boot-validation_1.0.bb
│           └── files/
│               ├── boot-validation.conf
│               ├── zale-validation-lib.sh
│               ├── zale-boot-validation
│               ├── zale-boot-validation-summary
│               ├── zale-boot-validation.service
│               ├── zale-boot-validation-failure.service
│               └── zale-validation-tmpfiles.conf
│
├── docs/
│   └── boot-validation-framework-flow.md
│
└── validation/
    ├── validate-boot-validation-metadata.sh
    ├── validate-artifacts.sh
    ├── collect-build-evidence.sh
    ├── target-boot-validation-check.sh
    ├── boot-validation-checklist.md
    └── output/
        └── .gitkeep
```

---

## 4. External Workspace

```text
~/yocto-workspace/
├── sources/
│   ├── poky/
│   └── meta-raspberrypi/
├── builds/
│   └── 08_boot_validation/
├── downloads/
└── sstate-cache/
```

External source trees, downloads, shared state, and generated image files remain
outside the Git repository.

---

## 5. Selected Baseline

```text
Yocto release:
    Scarthgap 5.0.18

Machine:
    raspberrypi5

Init manager:
    systemd

Custom image:
    zale-rpi5-image

Product packagegroup:
    packagegroup-zale-rpi5

Boot-validation package:
    zale-boot-validation

Main validation service:
    zale-boot-validation.service

Failure collector:
    zale-boot-validation-failure.service

Persistent result directory:
    /var/lib/zale-validation

Runtime readiness marker:
    /run/zale-boot-validation.ready
```

---

## 6. Why There Are Two Validation Services

### Main Service

```text
zale-boot-validation.service
```

The main service runs the checks and returns:

```text
0       all required checks passed
nonzero one or more required checks failed
```

It is enabled under `multi-user.target`.

### Failure Service

```text
zale-boot-validation-failure.service
```

The failure service is not enabled by itself. The main unit contains:

```ini
OnFailure=zale-boot-validation-failure.service
```

Therefore, diagnostics collection runs only after a real validation failure.

This separation prevents diagnostic commands from complicating the normal PASS
path.

---

## 7. Service Ordering

The main unit uses:

```ini
After=systemd-modules-load.service rpi-button-validation.service
Wants=rpi-button-validation.service
```

The intended sequence is:

```text
systemd-modules-load.service
        |
        v
rpi_button_input module
        |
        v
rpi-button-validation.service
        |
        v
zale-boot-validation.service
```

The Driver-specific service validates the button stack first. The Stage 8
service then validates the complete image and the result of that component
service.

---

## 8. Boot Checks

The framework validates:

1. `/etc/zale-image-release` exists.
2. The image name is `zale-rpi5-image`.
3. The stage is `08_boot_validation`.
4. The machine is `raspberrypi5`.
5. systemd is PID 1.
6. The root filesystem is mounted read-write.
7. The kernel boot ID is available.
8. Required systemd units are enabled where applicable.
9. Required systemd units completed successfully.
10. No unexpected failed systemd units exist.
11. The Device Tree compatible string is correct.
12. `rpi_button_input` is loaded.
13. Module vermagic matches the running kernel when `modinfo` is available.
14. The platform Driver has a bound device.
15. `rpi-button-validate` reports PASS.

The physical button press is not required during automatic boot validation.
Interactive hardware validation remains a separate optional test.

---

## 9. Result Files

### Machine-Readable Summary

```text
/var/lib/zale-validation/boot-validation.env
```

Example:

```text
VALIDATION_NAME=zale-boot-validation
VALIDATION_VERSION=1.0
TIMESTAMP_UTC=2026-07-30T00:30:00Z
BOOT_ID=<boot-id>
IMAGE_NAME=zale-rpi5-image
PROJECT_STAGE=08_boot_validation
TARGET_MACHINE=raspberrypi5
RESULT=PASS
PASS_COUNT=18
WARN_COUNT=0
FAIL_COUNT=0
DURATION_SECONDS=1
LOG_FILE=/var/lib/zale-validation/boot-validation.log
FAILURE_DIAGNOSTICS=/var/lib/zale-validation/failure-diagnostics.txt
```

### Detailed Log

```text
/var/lib/zale-validation/boot-validation.log
```

This contains timestamped PASS, WARN, and FAIL records.

### Failure Diagnostics

```text
/var/lib/zale-validation/failure-diagnostics.txt
```

This file is created only after failure and contains:

- Validation result and log
- Failed systemd units
- Main validation service status
- Button validation service status
- Both current-boot journals
- Recent kernel messages
- Loaded modules
- Platform Driver sysfs entries
- Linux input-device information

### Runtime Readiness Marker

```text
/run/zale-boot-validation.ready
```

The marker is created only after PASS. It is volatile and disappears after
reboot.

---

## 10. Persistent Directory Creation

The package installs:

```text
/usr/lib/tmpfiles.d/zale-validation.conf
```

Content:

```text
d /var/lib/zale-validation 0755 root root -
```

`systemd-tmpfiles` creates the persistent result directory during boot. The
validator also creates the directory defensively before writing results.

---

## 11. Prepare the Workspace

```bash
./setup-workspace.sh
```

To update external source repositories to the configured refs:

```bash
./setup-workspace.sh --update-sources
```

---

## 12. Validate Metadata

```bash
./validation/validate-boot-validation-metadata.sh
```

This checks the recipes, packagegroup, service ordering, `OnFailure=` link,
result paths, tmpfiles rule, package dependencies, image identity, recipe
discovery, and final BitBake variables.

Expected:

```text
Result: PASS
```

---

## 13. Build Components

```bash
./fetch-button-source.sh
./build-button-driver.sh
./build-device-tree-overlay.sh
./build-test-tools.sh
./build-boot-validation.sh
./build-packagegroup.sh
```

The new Stage 8 component is built with:

```bash
bitbake zale-boot-validation
```

---

## 14. Build the Image

```bash
./build-custom-image.sh
```

Main command:

```bash
bitbake zale-rpi5-image
```

The package manifest should include:

```text
packagegroup-zale-rpi5
packagegroup-zale-rpi5-runtime
packagegroup-zale-rpi5-validation
zale-image-release
zale-boot-validation
kernel-module-rpi-button-input
rpi-button-test
```

---

## 15. Flash and Boot

Use the Stage 1 safety-checked script:

```bash
../01_rpi5_base_image/flash-image.sh \
    /dev/sdX \
    ~/yocto-workspace/builds/08_boot_validation/tmp/deploy/images/raspberrypi5/<zale-rpi5-image>.wic.bz2
```

---

## 16. Inspect the Boot Result

```bash
systemctl status zale-boot-validation.service --no-pager
zale-boot-validation-summary
```

Show the detailed log:

```bash
zale-boot-validation-summary log
```

Show every available report:

```bash
zale-boot-validation-summary all
```

---

## 17. Complete Target Validation

Copy the project target script to the Raspberry Pi 5 and run:

```bash
chmod +x target-boot-validation-check.sh
./target-boot-validation-check.sh |
    tee target-boot-validation-check.txt
```

Rerun the systemd validation without rebooting:

```bash
sudo ./target-boot-validation-check.sh --rerun |
    tee target-boot-validation-rerun.txt
```

Add a physical press/release test:

```bash
./target-boot-validation-check.sh \
    --event-test \
    --timeout 30 |
    tee target-boot-validation-event.txt
```

---

## 18. Failure Injection Exercise

A useful learning exercise is to temporarily change one expected value in:

```text
/etc/zale-validation/boot-validation.conf
```

For example:

```text
EXPECTED_MACHINE=incorrect-machine
```

Then run:

```bash
sudo systemctl restart zale-boot-validation.service
```

Expected behavior:

```text
Main validation service -> failed
        |
        v
OnFailure starts diagnostics service
        |
        v
failure-diagnostics.txt created
```

Restore the original configuration after the test.

---

## 19. Expected PASS Result

```text
[PASS] Image identity is correct
[PASS] systemd is PID 1
[PASS] Root filesystem is read-write
[PASS] Required units completed successfully
[PASS] No unexpected failed units exist
[PASS] Device Tree overlay is active
[PASS] Kernel module is loaded
[PASS] Platform Driver is bound
[PASS] Button validation reports PASS
[PASS] Machine-readable result reports PASS
[PASS] Runtime ready marker exists
[PASS] Failure diagnostics are absent
```

---

## 20. Key Takeaways

- Build success and boot success are different validation domains.
- Component validation and whole-image validation should be separate.
- A systemd service exit status can act as the authoritative boot result.
- `OnFailure=` provides a clean failure-only diagnostics path.
- Result files should support both humans and automation.
- `/var/lib` is suitable for persistent validation state.
- `/run` is suitable for volatile readiness state.
- Automatic boot checks must not wait for human interaction.
- Failure evidence should be collected at the time of failure.
- A validation framework should be rerunnable without rebuilding the image.

---

## 21. Next Project

```text
09_oeqa_runtime_test
```

The next project can move validation control to the Yocto build host using
`testimage` and OEQA runtime tests.
