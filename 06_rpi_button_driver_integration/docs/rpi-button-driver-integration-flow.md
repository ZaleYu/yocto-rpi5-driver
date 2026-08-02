# Raspberry Pi Button Driver Integration Flow

## 1. Purpose

This project is the first complete hardware integration exercise in the
repository. It combines source fetching, kernel-module compilation, Device Tree
deployment, Raspberry Pi firmware configuration, GPIO interrupts, the Linux
input subsystem, systemd validation, and a physical hardware test.

---

## 2. Complete Build Flow

```text
Pinned Driver Git commit
        |
        +-----------------------------+
        |                             |
        v                             v
rpi-button-input recipe      rpi-button-overlay recipe
        |                             |
        | patches                     | dtc-native
        v                             v
rpi_button_input.ko           rpi-button.dtbo
        |                             |
        v                             v
kernel module package         DEPLOY_DIR
        |                             |
        |                             v
        |                    IMAGE_BOOT_FILES
        |                             |
        +---------------+-------------+
                        v
                 core-image-base
                        |
                        v
                     WIC image
```

---

## 3. Boot Flow

```text
Raspberry Pi firmware
        |
        | reads config.txt
        v
dtoverlay=rpi-button
        |
        v
Apply overlays/rpi-button.dtbo
        |
        v
Create Device Tree node:
rpi-button
compatible = "zale,rpi-button-input"
button-gpios = <GPIO23 active-low>
        |
        v
Linux kernel starts
        |
        v
systemd-modules-load
        |
        v
modprobe rpi_button_input
        |
        v
platform bus compatible match
        |
        v
rpi_button_probe()
```

---

## 4. Probe Flow

```text
rpi_button_probe()
        |
        +-- devm_kzalloc()
        |
        +-- devm_gpiod_get("button")
        |
        +-- gpiod_set_debounce(20 ms)
        |
        +-- gpiod_to_irq()
        |
        +-- devm_input_allocate_device()
        |
        +-- input_set_capability(EV_KEY, KEY_ENTER)
        |
        +-- input_register_device()
        |
        '-- devm_request_threaded_irq()
                    |
                    v
             /dev/input/eventX
```

The Driver uses a threaded IRQ because `gpiod_get_value_cansleep()` can sleep
on some GPIO controllers.

---

## 5. Physical Event Flow

```text
HW-483 button
        |
        | press/release electrical edge
        v
GPIO23
        |
        v
GPIO interrupt
        |
        v
rpi_button_irq_thread()
        |
        +-- gpiod_get_value_cansleep()
        |
        +-- input_report_key(KEY_ENTER, state)
        |
        '-- input_sync()
                    |
                    v
          Linux input subsystem
                    |
                    v
          /dev/input/eventX
                    |
                    v
             rpi-button-test
```

With `GPIO_ACTIVE_LOW`, the descriptor API reports logical values:

```text
Physical high -> logical 0 -> released
Physical low  -> logical 1 -> pressed
```

---

## 6. Boot Validation Versus Interactive Validation

### Boot Validation

```text
rpi-button-validation.service
        |
        v
rpi-button-validate --timeout 10
        |
        +-- Overlay node exists
        +-- Module loaded
        +-- Platform device bound
        +-- Input event node exists
        '-- KEY_ENTER capability exists
```

This test never waits for a human.

### Interactive Validation

```text
rpi-button-test
        |
        +-- Find exact input device name
        +-- Wait for KEY_ENTER value 1
        +-- Wait for KEY_ENTER value 0
        '-- Report PASS
```

This test proves the full physical IRQ-to-userspace path.

---

## 7. Why the Overlay Is a Separate Recipe

The kernel module and Device Tree overlay have different outputs:

```text
Kernel module recipe
    -> root filesystem package

Overlay recipe
    -> Raspberry Pi FAT boot partition
```

Keeping them separate makes the responsibilities explicit and allows each
artifact to be built and validated independently.

---

## 8. Why Integration Patches Are Used

The Git Driver source was developed against Raspberry Pi OS kernel 6.18 and a
native Makefile.

This project targets meta-raspberrypi Scarthgap, whose default kernel series is
6.6.

The layer therefore carries two integration patches:

```text
Patch 1
    Native Makefile -> Yocto module-class Makefile

Patch 2
    platform_driver .remove -> .remove_new for Linux 6.6
```

The Driver's GPIO, IRQ, and input-event logic remains unchanged.
