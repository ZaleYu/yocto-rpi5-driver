# Boot Validation Framework Flow

## 1. Purpose

Stage 9 retains the boot-validation framework introduced in Stage 8. This
inherited runtime subsystem provides structured PASS/FAIL evidence and automatic
failure diagnostics for the image built by manual CI.

---

## 2. Build-Time Composition

```text
zale-image-release
        +
rpi-button-test
        +
kernel-module-rpi-button-input
        +
zale-boot-validation
        |
        v
packagegroup-zale-rpi5-validation
        |
        v
packagegroup-zale-rpi5
        |
        v
zale-rpi5-image
```

The boot-validation package is selected through the product packagegroup, not
through `local.conf`.

---

## 3. Installed Framework

```text
/usr/libexec/zale-validation/
├── zale-validation-lib.sh
└── zale-boot-validation

/usr/bin/
└── zale-boot-validation-summary

/etc/zale-validation/
└── boot-validation.conf

/usr/lib/systemd/system/
├── zale-boot-validation.service
└── zale-boot-validation-failure.service

/usr/lib/tmpfiles.d/
└── zale-validation.conf
```

---

## 4. systemd Boot Ordering

```text
systemd PID 1
        |
        v
systemd-modules-load.service
        |
        v
rpi_button_input loaded
        |
        v
rpi-button-validation.service
        |
        v
zale-boot-validation.service
```

The main unit contains:

```ini
After=systemd-modules-load.service rpi-button-validation.service
Wants=rpi-button-validation.service
```

`After=` controls ordering.

`Wants=` pulls the component service into the same boot transaction without
making its activation failure an unbreakable dependency chain.

---

## 5. Main Validation Flow

```text
zale-boot-validation --boot
        |
        +-- Load boot-validation.conf
        |
        +-- Load zale-validation-lib.sh
        |
        +-- Remove stale result/diagnostic state
        |
        +-- Validate image identity
        |
        +-- Validate PID 1 and root filesystem
        |
        +-- Validate required systemd units
        |
        +-- Detect unexpected failed units
        |
        +-- Validate Device Tree compatible string
        |
        +-- Validate kernel module and vermagic
        |
        +-- Validate platform Driver binding
        |
        +-- Run rpi-button-validate
        |
        v
validation_finish()
```

---

## 6. PASS Path

```text
FAIL_COUNT == 0
        |
        +-- Write boot-validation.env
        |
        +-- Preserve boot-validation.log
        |
        +-- Create /run/zale-boot-validation.ready
        |
        +-- Return exit status 0
        |
        v
systemd state: active (exited)
```

The ready marker is created only after every required check passes.

---

## 7. FAIL Path

```text
FAIL_COUNT > 0
        |
        +-- Write RESULT=FAIL
        |
        +-- Do not create ready marker
        |
        +-- Return nonzero exit status
        |
        v
zale-boot-validation.service failed
        |
        v
OnFailure=zale-boot-validation-failure.service
        |
        v
zale-boot-validation --collect-failure
        |
        v
failure-diagnostics.txt
```

The diagnostics service is installed but not enabled under a target. It is
activated only through the main service's failure relationship.

---

## 8. Result Data Model

### Summary

```text
/var/lib/zale-validation/boot-validation.env
```

This file uses simple `KEY=value` records so shell scripts, CI jobs, and humans
can parse it without adding `jq` or another JSON dependency.

### Detailed Log

```text
/var/lib/zale-validation/boot-validation.log
```

Each line includes a UTC timestamp and one PASS, WARN, or FAIL record.

### Failure Bundle

```text
/var/lib/zale-validation/failure-diagnostics.txt
```

This file captures the immediate runtime context before it changes.

---

## 9. Persistent and Volatile State

```text
Persistent across reboot:
    /var/lib/zale-validation/*

Volatile for current boot only:
    /run/zale-boot-validation.ready
```

The persistent result answers:

```text
What happened during the latest validation run?
```

The volatile marker answers:

```text
Has the current boot passed validation?
```

---

## 10. Rerun Flow

```text
target-boot-validation-check.sh --rerun
        |
        +-- Remove old result files
        +-- reset-failed
        +-- restart main service
        +-- wait for completion
        +-- inspect new result
        '-- report PASS/FAIL
```

This allows validation development without reflashing or rebooting after every
script change.

---

## 11. Failure Injection Flow

```text
Temporarily change EXPECTED_MACHINE
        |
        v
restart zale-boot-validation.service
        |
        v
Image identity check fails
        |
        v
Main service exits nonzero
        |
        v
OnFailure collector runs
        |
        v
Inspect failure-diagnostics.txt
```

Failure injection proves the failure path instead of testing only the PASS
path.

---

## 12. Validation Responsibility Boundaries

```text
rpi-button-validate
    validates one Driver integration

zale-boot-validation
    validates the complete image and prerequisite results

target-boot-validation-check.sh
    validates that the boot framework itself produced trustworthy evidence

Future OEQA runtime test
    controls validation remotely from the Yocto build host
```

These responsibilities remain separate to keep failure diagnosis precise.
