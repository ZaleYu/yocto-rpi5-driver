# systemd Service Integration Flow

## 1. Purpose

This document explains how a C application and a systemd unit move through the
Yocto packaging process and become an automatically started service on a
Raspberry Pi 5.

---

## 2. Init Manager Selection

Poky normally selects its default initialization manager unless the build
configuration overrides it.

This project sets:

```bitbake
INIT_MANAGER = "systemd"
```

Conceptually:

```text
local.conf
    |
    v
INIT_MANAGER = "systemd"
    |
    v
Include systemd init-manager configuration
    |
    +-- systemd enters DISTRO_FEATURES
    +-- systemd packages enter the image dependency graph
    +-- systemd becomes PID 1
    '-- udev is provided through the systemd stack
```

The init-manager choice is an image-wide policy decision. It is not a property
of only one application recipe.

---

## 3. Recipe Inputs

```text
zale-hello_2.0.bb
    |
    +-- file://zale-hello.c
    |
    '-- file://zale-hello.service
```

Both files are copied into the recipe work area by BitBake.

The C file becomes the target executable.

The service file becomes package metadata installed in the target filesystem.

---

## 4. systemd Class Integration

The recipe contains:

```bitbake
inherit features_check systemd

REQUIRED_DISTRO_FEATURES = "systemd"

SYSTEMD_SERVICE:${PN} = "zale-hello.service"
SYSTEMD_AUTO_ENABLE = "enable"
```

### `features_check`

The feature check prevents the recipe from silently producing a systemd
service package when systemd is not enabled by the distribution.

### `systemd`

The class adds package processing for unit files and service enablement.

### `SYSTEMD_SERVICE:${PN}`

This associates `zale-hello.service` with the recipe's main package.

### `SYSTEMD_AUTO_ENABLE`

This asks the packaging logic to enable the unit in the target image.

---

## 5. Installation Flow

```text
do_compile()
    |
    v
${B}/zale-hello
    |
    v
do_install()
    |
    +-- ${D}${bindir}/zale-hello
    |
    '-- ${D}${systemd_system_unitdir}/zale-hello.service
                    |
                    v
              do_package()
                    |
                    v
             zale-hello package
```

`${D}` is the package destination root.

The recipe never writes directly into the Ubuntu build host's `/usr/bin` or
systemd directories.

---

## 6. Image Enablement Flow

```text
zale-hello package
        |
        v
do_rootfs
        |
        +-- Install /usr/bin/zale-hello
        |
        +-- Install zale-hello.service
        |
        '-- Create enable relationship
                    |
                    v
/etc/systemd/system/multi-user.target.wants/
└── zale-hello.service -> installed unit
```

Installing a unit file and enabling it are different operations.

An installed but disabled service can be started manually.

An installed and enabled service is also pulled into the normal boot target.

---

## 7. Boot Flow

```text
Raspberry Pi 5 firmware
        |
        v
Linux kernel
        |
        v
Mount root filesystem
        |
        v
systemd becomes PID 1
        |
        v
multi-user.target transaction
        |
        v
zale-hello.service
        |
        v
ExecStart=/usr/bin/zale-hello --service-start
        |
        +-- Write journal output
        |
        '-- Create /run/zale-hello-service.ready
```

The service is not a long-running daemon.

It performs one startup action and exits successfully.

Because the unit uses:

```ini
Type=oneshot
RemainAfterExit=yes
```

systemd keeps the logical state as:

```text
active (exited)
```

---

## 8. Stop Flow

```text
systemctl stop zale-hello.service
        |
        v
ExecStop=/usr/bin/zale-hello --service-stop
        |
        +-- Remove readiness marker
        |
        '-- Unit becomes inactive
```

This creates a visible and testable service lifecycle.

---

## 9. Restart Flow

```text
systemctl restart zale-hello.service
        |
        +-- ExecStop
        |       '-- marker removed
        |
        '-- ExecStart
                '-- marker recreated
```

The optional target restart test validates both service actions.

---

## 10. Journal Flow

The application writes normal output to standard output and errors to standard
error.

The unit explicitly selects:

```ini
StandardOutput=journal
StandardError=journal
```

Therefore:

```text
zale-hello stdout/stderr
        |
        v
systemd journal
        |
        v
journalctl -b -u zale-hello.service
```

The journal is the primary diagnostic interface for startup errors.

---

## 11. Build-Time and Runtime Validation

### Build-Time Validation

```text
validate-service-metadata.sh
    |
    +-- Recipe visible
    +-- Service visible
    +-- systemd selected
    +-- Metadata parses
    '-- Unit directives validated

validate-artifacts.sh
    |
    +-- Package in manifest
    +-- systemd in manifest
    +-- Binary in rootfs
    +-- Unit in rootfs
    '-- Enable symlink in rootfs
```

### Runtime Validation

```text
target-systemd-check.sh
    |
    +-- PID 1 is systemd
    +-- Service enabled
    +-- Service active
    +-- Result successful
    +-- Marker valid
    +-- Journal accessible
    '-- Optional stop/start test
```

---

## 12. Why This Stage Precedes Kernel Modules

A later kernel-module project can use systemd for:

- Module-dependent validation services
- Test application startup
- Boot-time health checks
- Log collection
- Failure reporting

Learning systemd independently keeps future driver-integration failures easier
to diagnose.
