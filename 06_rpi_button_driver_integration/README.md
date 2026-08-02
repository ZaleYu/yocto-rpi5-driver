# Raspberry Pi Button Driver Integration

This project integrates a real Raspberry Pi GPIO button Driver into a Yocto
image.

Unlike the previous software-only module projects, this project requires all of
the following pieces to work together:

- Pinned external Driver source
- Out-of-tree kernel-module recipe
- Kernel-version compatibility patches
- Device Tree overlay recipe
- Raspberry Pi boot-partition integration
- Raspberry Pi `config.txt` integration
- GPIO descriptor API
- GPIO interrupt
- Linux input subsystem
- Interactive userspace event test
- Non-interactive systemd boot validation

The hardware example uses an HW-483 button module connected to GPIO23.

![workflow](docs/workflow.png)

---

## 1. Learning Goals

This project demonstrates:

- How Device Tree creates a platform device for non-discoverable hardware
- How a platform Driver matches a Device Tree `compatible` string
- How a custom `.dtbo` is built outside the kernel tree
- How `IMAGE_BOOT_FILES` places an overlay in the Raspberry Pi boot partition
- How `RPI_EXTRA_CONFIG` adds `dtoverlay=` to generated `config.txt`
- How an out-of-tree Driver is built against the Yocto target kernel
- How to maintain kernel-version compatibility as layer patches
- How `KERNEL_MODULE_AUTOLOAD` loads the Driver during boot
- How GPIO23 becomes an IRQ source
- How the Driver reports `KEY_ENTER` through the Linux input subsystem
- Why boot validation and physical-event validation must remain separate

---

## 2. Hardware Connection

```text
HW-483 Button Module        Raspberry Pi 5

S / OUT   ----------------> GPIO23 / physical pin 16
+ / VCC   ----------------> 3.3 V  / physical pin 17
- / GND   ----------------> GND    / physical pin 20
```

Important:

```text
Raspberry Pi GPIO uses 3.3 V logic.
Do not drive GPIO23 with 5 V.
```

The overlay configures the signal as active low:

```text
Not pressed -> physical high -> logical 0
Pressed     -> physical low  -> logical 1
```

---

## 3. Complete Architecture

```text
Git Driver source
        |
        +-- rpi_button_input.c
        +-- Makefile
        +-- rpi-button-overlay.dts
        |
        +--------------------------+
        |                          |
        v                          v
Kernel module recipe       Overlay recipe
        |                          |
        v                          v
rpi_button_input.ko        rpi-button.dtbo
        |                          |
        v                          v
Root filesystem package    FAT boot partition
        |                          |
        +-------------+------------+
                      v
               Raspberry Pi 5
                      |
                      v
               Physical GPIO23
                      |
                      v
              /dev/input/eventX
```

---

## 4. Directory Structure

```text
06_rpi_button_driver_integration/
├── README.md
├── environment.conf
├── setup-workspace.sh
├── fetch-button-source.sh
├── build-button-driver.sh
├── build-device-tree-overlay.sh
├── build-test-tools.sh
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
│   └── recipes-test/
│       └── rpi-button-test/
│           ├── rpi-button-test_1.0.bb
│           └── files/
│               ├── rpi_button_test.c
│               ├── rpi_button_validate.c
│               └── rpi-button-validation.service
│
├── docs/
│   └── rpi-button-driver-integration-flow.md
│
└── validation/
    ├── validate-integration-metadata.sh
    ├── validate-artifacts.sh
    ├── collect-build-evidence.sh
    ├── target-button-check.sh
    ├── rpi-button-validation-checklist.md
    └── output/
        └── .gitkeep
```

---

## 5. Selected Baseline

```text
Yocto:
    Scarthgap 5.0.18

Raspberry Pi BSP kernel series:
    Linux 6.6

MACHINE:
    raspberrypi5

Driver repository:
    https://github.com/ZaleYu/rpi-linux-device-driver.git

Pinned commit:
    f86f95d2aa062fc99313bbafa13b95e8312dc1f9

Driver subdirectory:
    rpi_button_input

Kernel module:
    rpi_button_input.ko

Generated module package:
    kernel-module-rpi-button-input

Device Tree overlay:
    rpi-button.dtbo

Overlay enable line:
    dtoverlay=rpi-button

Input device name:
    Raspberry Pi GPIO Button

Input event:
    EV_KEY / KEY_ENTER

GPIO:
    GPIO23
```

---

## 6. Why Two Integration Patches Are Required

The Git Driver source was developed and validated with Raspberry Pi OS kernel
6.18.

The Scarthgap Raspberry Pi BSP selects the Linux 6.6 kernel series.

### Patch 1: Makefile Integration

The upstream Makefile uses:

```text
/lib/modules/$(uname -r)/build
```

That builds against the kernel running on the build machine.

Yocto must build against the selected Raspberry Pi target kernel, so the patch:

- Uses `KERNEL_SRC`
- Adds `modules_install`
- Makes the default target build only the `.ko`
- Leaves overlay compilation to a separate recipe

### Patch 2: Platform Callback Compatibility

The upstream Driver uses a void-return `.remove` callback suitable for the newer
kernel.

Linux 6.6 names the void callback:

```c
.remove_new
```

The layer patch changes only the callback field. The Driver logic remains
unchanged.

---

## 7. Why the Overlay Is Separate

The module belongs in the root filesystem:

```text
/lib/modules/<kernel-version>/...
```

The overlay belongs in the Raspberry Pi FAT boot partition:

```text
overlays/rpi-button.dtbo
```

The overlay recipe therefore uses `inherit deploy nopackages`, while the Driver
recipe uses `inherit module`.

---

## 8. Boot-Partition Integration

The build configuration contains:

```bitbake
do_image_wic[depends] += "rpi-button-overlay:do_deploy"

IMAGE_BOOT_FILES:append = \
    " rpi-button.dtbo;overlays/rpi-button.dtbo"

RPI_EXTRA_CONFIG:append = "\ndtoverlay=rpi-button"
```

This performs three different jobs:

```text
Build overlay before WIC
        |
        v
Copy overlay into FAT partition
        |
        v
Tell Raspberry Pi firmware to apply it
```

---

## 9. Prepare the Workspace

```bash
./setup-workspace.sh
```

Then validate metadata:

```bash
./validation/validate-integration-metadata.sh
```

---

## 10. Observe Source Fetch and Patches

```bash
./fetch-button-source.sh
```

This independently runs fetch, unpack, and patch tasks and verifies the resolved
source tree.

---

## 11. Build Components Separately

```bash
./build-button-driver.sh
./build-device-tree-overlay.sh
./build-test-tools.sh
```

Expected outputs include:

```text
kernel-module-rpi-button-input package
rpi-button.dtbo
rpi-button-test package
```

---

## 12. Build the Complete Image

```bash
./build-image.sh
```

The image should contain:

```text
/lib/modules/<kernel>/.../rpi_button_input.ko
/usr/bin/rpi-button-test
/usr/bin/rpi-button-validate
systemd rpi-button-validation.service
module autoload configuration
```

The boot partition should contain:

```text
overlays/rpi-button.dtbo
config.txt with dtoverlay=rpi-button
```

---

## 13. Flash and Boot

Use the Stage 1 flashing script:

```bash
../01_rpi5_base_image/flash-image.sh \
    /dev/sdX \
    ~/yocto-workspace/builds/06_rpi_button_driver_integration/tmp/deploy/images/raspberrypi5/<image>.wic.bz2
```

---

## 14. Non-Interactive Boot Validation

The enabled service runs:

```text
/usr/bin/rpi-button-validate --timeout 10
```

It verifies:

- Overlay node and compatible string
- Module load state
- Platform Driver binding
- Input event device
- `EV_KEY`
- `KEY_ENTER`

It does not wait for a physical press.

Check:

```bash
systemctl status rpi-button-validation.service --no-pager
journalctl -b -u rpi-button-validation.service --no-pager
```

---

## 15. Interactive Hardware Validation

First discover the input device:

```bash
rpi-button-test --discover
```

Then wait for one press and release:

```bash
rpi-button-test --timeout 30
```

Expected:

```text
Event: KEY_ENTER pressed
Event: KEY_ENTER released
Status: PASS
```

---

## 16. Complete Target Validation

Non-interactive checks:

```bash
./target-button-check.sh
```

Include the physical event test:

```bash
./target-button-check.sh --event-test --timeout 30
```

---

## 17. Expected Result

```text
[PASS] Driver source fetched from pinned commit
[PASS] Linux 6.6 patches applied
[PASS] Module package generated
[PASS] Overlay compiled and deployed
[PASS] Overlay copied into boot partition
[PASS] config.txt enables the overlay
[PASS] Module loads automatically
[PASS] Platform Driver probes
[PASS] Input event node is created
[PASS] Boot validation service succeeds
[PASS] Physical press reports KEY_ENTER value 1
[PASS] Physical release reports KEY_ENTER value 0
```

---

## 18. Next Project

The next project is:

```text
07_custom_rpi5_image
```

It will replace the temporary `IMAGE_INSTALL:append` configuration with a
version-controlled packagegroup and custom image recipe.
