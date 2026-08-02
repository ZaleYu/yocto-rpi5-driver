# systemd Service Integration

This project extends the custom `zale-hello` application with a systemd service.

The application is packaged together with `zale-hello.service`. Yocto installs
and enables the unit during image construction. When the Raspberry Pi 5 boots,
systemd starts the service, the application writes a runtime readiness marker,
and its output is stored in the system journal.

This project does not add a kernel module or Device Tree overlay yet.

![workflow](docs/workflow.png)

---

## 1. Learning Goals

This project demonstrates:

- How to select systemd as the Yocto initialization manager
- How `INIT_MANAGER = "systemd"` changes the image initialization stack
- How a recipe inherits the Yocto `systemd` class
- How a recipe installs a systemd unit file
- How `SYSTEMD_SERVICE:${PN}` associates a unit with a package
- How `SYSTEMD_AUTO_ENABLE` enables a service during image construction
- How `WantedBy=multi-user.target` creates the boot-time enable relationship
- How `Type=oneshot` and `RemainAfterExit=yes` behave
- How `ExecStart` and `ExecStop` implement a service lifecycle
- How service output becomes available through `journalctl`
- How to validate service installation, enablement, startup, shutdown, and restart

---

## 2. Project Scope

```text
zale-hello.c
    +
zale-hello.service
        |
        v
zale-hello_2.0.bb
        |
        +-- Cross-compile application
        |
        +-- Install /usr/bin/zale-hello
        |
        +-- Install systemd unit
        |
        '-- Enable zale-hello.service
                    |
                    v
            core-image-base
                    |
                    v
          Raspberry Pi 5 boot
                    |
                    v
                 systemd
                    |
                    v
        zale-hello.service starts
                    |
                    +-- Journal messages
                    |
                    '-- /run/zale-hello-service.ready
```

Not included yet:

- Out-of-tree kernel module
- Device Tree overlay
- GPIO hardware
- Custom image recipe
- Boot-validation framework
- CI build

---

## 3. Directory Structure

```text
03_systemd_service/
├── README.md
├── environment.conf
├── setup-workspace.sh
├── build-service-package.sh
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
│   └── recipes-example/
│       └── zale-hello/
│           ├── zale-hello_2.0.bb
│           └── files/
│               ├── zale-hello.c
│               └── zale-hello.service
│
├── docs/
│   └── systemd-service-flow.md
│
└── validation/
    ├── validate-service-metadata.sh
    ├── validate-artifacts.sh
    ├── collect-build-evidence.sh
    ├── target-systemd-check.sh
    ├── systemd-validation-checklist.md
    └── output/
        └── .gitkeep
```

---

## 4. External Workspace

This project has an independent Build Directory and reuses the external source
repositories and shared caches from the earlier projects.

```text
~/yocto-workspace/
├── sources/
│   ├── poky/
│   └── meta-raspberrypi/
│
├── builds/
│   ├── 01_rpi5_base_image/
│   ├── 02_custom_layer_hello/
│   └── 03_systemd_service/
│
├── downloads/
└── sstate-cache/
```

Stage 2 and Stage 3 therefore remain independently reproducible while avoiding
duplicate downloads and unnecessary recompilation.

---

## 5. Selected Baseline

```text
Yocto release:
    Scarthgap 5.0.18

Poky ref:
    yocto-5.0.18

Raspberry Pi BSP ref:
    scarthgap

MACHINE:
    raspberrypi5

DISTRO:
    poky

Initialization manager:
    systemd

Base image:
    core-image-base

Custom layer:
    meta-zale-rpi5

Application package:
    zale-hello

Service:
    zale-hello.service

Runtime marker:
    /run/zale-hello-service.ready
```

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
```

The Stage 2 application should already build and run successfully on the
Raspberry Pi 5.

Required Ubuntu packages include:

```bash
sudo apt-get install libcrypt-dev bmap-tools
```

---

## 7. Prepare the Workspace

Run:

```bash
./setup-workspace.sh
```

The script:

1. Creates or reuses the shared Yocto workspace.
2. Creates or reuses Poky and `meta-raspberrypi`.
3. Creates the independent Stage 3 Build Directory.
4. Adds `meta-raspberrypi`.
5. Adds this project's `meta-zale-rpi5`.
6. Appends the Stage 3 settings to `local.conf`.
7. Selects systemd as the init manager.
8. Adds `zale-hello` to `core-image-base`.
9. Confirms that BitBake can discover the recipe.
10. Records exact source revisions.

To fetch and move existing source trees to the configured refs:

```bash
./setup-workspace.sh --update-sources
```

By default, existing source trees remain at their current commits.

---

## 8. Validate the Metadata

Run:

```bash
./validation/validate-service-metadata.sh
```

The validation checks:

- Custom layer structure
- Recipe visibility
- C source visibility
- Service file visibility
- Scarthgap layer compatibility
- `INIT_MANAGER = "systemd"`
- systemd in `DISTRO_FEATURES`
- `inherit systemd`
- Required systemd distro feature
- `SYSTEMD_SERVICE`
- `SYSTEMD_AUTO_ENABLE`
- `ExecStart`
- `ExecStop`
- `WantedBy=multi-user.target`
- BitBake metadata parsing

Expected result:

```text
Result: PASS
```

---

## 9. Understand the systemd Configuration

The project-specific configuration contains:

```bitbake
INIT_MANAGER = "systemd"
```

This changes the image from the Poky default SysV initialization path to
systemd.

The recipe contains:

```bitbake
inherit features_check systemd

REQUIRED_DISTRO_FEATURES = "systemd"

SYSTEMD_SERVICE:${PN} = "zale-hello.service"
SYSTEMD_AUTO_ENABLE = "enable"
```

Conceptually:

```text
INIT_MANAGER = "systemd"
        |
        v
systemd added to DISTRO_FEATURES
        |
        v
Yocto systemd class becomes active
        |
        v
Recipe unit file is packaged and enabled
```

---

## 10. Understand the Service

The unit uses:

```ini
[Service]
Type=oneshot
ExecStart=/usr/bin/zale-hello --service-start
ExecStop=/usr/bin/zale-hello --service-stop
RemainAfterExit=yes
```

### `Type=oneshot`

systemd waits for `ExecStart` to finish.

The application performs a short initialization operation and exits.

### `RemainAfterExit=yes`

After the successful start command exits, systemd keeps the unit in:

```text
active (exited)
```

This represents a completed initialization state rather than a continuously
running daemon.

### `ExecStop`

When the service stops, the application removes its runtime readiness marker.

### `WantedBy=multi-user.target`

Enabling the unit creates a relationship from `multi-user.target` to the
service, causing it to start during the normal multi-user boot sequence.

---

## 11. Runtime Readiness Marker

During service startup, the application creates:

```text
/run/zale-hello-service.ready
```

Example content:

```text
service=zale-hello.service
application=zale-hello
version=2.0
machine=aarch64
status=ready
```

The marker is stored below `/run`, which is runtime state. It is created again
after every boot and is not stored permanently in the image.

When the service stops:

```bash
systemctl stop zale-hello.service
```

`ExecStop` removes the marker.

When the service starts again:

```bash
systemctl start zale-hello.service
```

`ExecStart` recreates it.

---

## 12. Build Only the Service Package

Run:

```bash
./build-service-package.sh
```

Main command:

```bash
bitbake zale-hello
```

This validates:

- Application compilation
- Unit-file installation
- Package generation
- systemd metadata processing

It does not prove that the package is present in the complete Raspberry Pi
image.

---

## 13. Build the Complete Image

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
/usr/bin/zale-hello

systemd unit directory/
└── zale-hello.service

/etc/systemd/system/multi-user.target.wants/
└── zale-hello.service -> installed unit
```

The exact systemd unit directory can be `/lib/systemd/system` or
`/usr/lib/systemd/system`, depending on the distribution directory layout.

---

## 14. Validate the Image

Run:

```bash
./validation/validate-artifacts.sh
```

The script checks:

- WIC image
- WIC block map
- Image manifest
- `zale-hello` package
- systemd package
- ARM64 application
- Installed service unit
- Enabled service symlink
- systemd PID 1 executable
- `systemctl`
- `journalctl`
- Absence of the runtime marker from the static image

Collect small text evidence:

```bash
./validation/collect-build-evidence.sh
```

---

## 15. Flash the Image

Use the safety-checked Stage 1 script:

```bash
../01_rpi5_base_image/flash-image.sh \
    /dev/sdX \
    ~/yocto-workspace/builds/03_systemd_service/tmp/deploy/images/raspberrypi5/<image>.wic.bz2
```

Replace `/dev/sdX` with the confirmed whole-disk SD-card device.

---

## 16. Validate on Raspberry Pi 5

After booting the Stage 3 image, run:

```bash
cat /proc/1/comm
systemctl is-enabled zale-hello.service
systemctl is-active zale-hello.service
systemctl status zale-hello.service --no-pager
cat /run/zale-hello-service.ready
journalctl -b -u zale-hello.service --no-pager
```

Expected PID 1:

```text
systemd
```

Expected service state:

```text
enabled
active
```

Because the unit is a oneshot service with `RemainAfterExit=yes`, status should
normally show:

```text
Active: active (exited)
```

---

## 17. Automated Target Validation

Copy this script to the Raspberry Pi 5:

```text
validation/target-systemd-check.sh
```

Run the non-destructive checks:

```bash
chmod +x target-systemd-check.sh
./target-systemd-check.sh | tee target-systemd-check.txt
```

Run the optional lifecycle test as root:

```bash
./target-systemd-check.sh --restart-test |
    tee target-systemd-restart-check.txt
```

The restart test verifies:

```text
systemctl stop
    |
    v
marker removed
    |
    v
systemctl start
    |
    v
marker recreated
    |
    v
service active
```

---

## 18. Expected Result

```text
[PASS] INIT_MANAGER selects systemd
[PASS] systemd is present in DISTRO_FEATURES
[PASS] recipe inherits the systemd class
[PASS] service package builds
[PASS] core-image-base builds
[PASS] image manifest contains zale-hello
[PASS] image manifest contains systemd
[PASS] service unit is installed
[PASS] service enable symlink exists
[PASS] Raspberry Pi 5 boots with systemd as PID 1
[PASS] zale-hello.service is enabled
[PASS] zale-hello.service is active
[PASS] runtime marker exists
[PASS] journal contains startup output
[PASS] stop/start lifecycle test passes
```

---

## 19. Common Problems

### systemd Class Appears Inactive

Check:

```bash
bitbake -e core-image-base | grep '^INIT_MANAGER='
bitbake -e core-image-base | grep '^DISTRO_FEATURES='
```

Expected values include:

```text
INIT_MANAGER="systemd"
DISTRO_FEATURES="... systemd ..."
```

### Recipe Fails the Required Distro Feature Check

Confirm `local.conf` contains:

```bitbake
INIT_MANAGER = "systemd"
```

Then rerun:

```bash
./setup-workspace.sh
```

### Service File Is Not Packaged

Confirm the recipe:

- Includes the service in `SRC_URI`
- Installs it into `${D}${systemd_system_unitdir}`
- Inherits `systemd`
- Sets `SYSTEMD_SERVICE:${PN}`

### Service Is Installed but Disabled

Check the recipe:

```bitbake
SYSTEMD_AUTO_ENABLE = "enable"
```

Check the image root filesystem for:

```text
/etc/systemd/system/multi-user.target.wants/zale-hello.service
```

### Service Fails at Boot

Inspect:

```bash
systemctl status zale-hello.service --no-pager
journalctl -b -u zale-hello.service --no-pager
```

Also test the executable directly:

```bash
/usr/bin/zale-hello --service-start
echo $?
```

### Marker File Is Missing

Check:

```bash
systemctl is-active zale-hello.service
systemctl show zale-hello.service \
    -p ActiveState -p SubState -p Result -p ExecMainStatus
```

Then inspect the journal.

### Service Is `active (exited)`

This is the expected state for this project.

The application is not a long-running daemon. It performs a one-time startup
operation and systemd preserves the active state because
`RemainAfterExit=yes`.

---

## 20. Key Takeaways

- The initialization manager is selected at the distribution or build
  configuration level.
- A systemd unit file is ordinary source input to a recipe.
- The recipe must install the unit into the target package staging area.
- The Yocto `systemd` class processes unit metadata and enablement.
- `SYSTEMD_SERVICE:${PN}` identifies the unit owned by the package.
- `SYSTEMD_AUTO_ENABLE` controls boot-time enablement.
- Installing a service and enabling a service are different operations.
- `Type=oneshot` is suitable for short initialization tasks.
- `RemainAfterExit=yes` allows a completed oneshot task to remain logically
  active.
- `/run` is appropriate for volatile runtime readiness state.
- `systemctl` validates unit state.
- `journalctl` validates service execution and diagnostics.
- Runtime target validation remains necessary even after a successful image
  build.

---

## 21. Next Project

The next project is:

```text
04_kernel_module_local_source
```

It will package a software-only out-of-tree Linux kernel module whose source
files are stored locally inside the Yocto recipe.
