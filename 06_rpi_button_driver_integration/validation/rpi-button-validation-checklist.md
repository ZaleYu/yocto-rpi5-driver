# Raspberry Pi Button Driver Validation Checklist

## 1. Hardware Wiring

Use the HW-483 button module:

```text
S / OUT -> GPIO23 / physical pin 16
+ / VCC -> 3.3 V  / physical pin 17
- / GND -> GND    / physical pin 20
```

Confirm:

```text
[ ] Button module uses 3.3 V
[ ] Signal is connected to GPIO23
[ ] Ground is common with Raspberry Pi
[ ] No Raspberry Pi GPIO receives 5 V
```

---

## 2. Metadata Validation

```bash
./setup-workspace.sh
./validation/validate-integration-metadata.sh
```

Confirm:

```text
[ ] Driver recipe is visible
[ ] Overlay recipe is visible
[ ] Test recipe is visible
[ ] Driver source uses fixed SRCREV
[ ] Makefile patch is included
[ ] Linux 6.6 callback patch is included
[ ] Overlay uses dtc-native
[ ] IMAGE_BOOT_FILES installs rpi-button.dtbo
[ ] RPI_EXTRA_CONFIG enables dtoverlay=rpi-button
[ ] Validation service is enabled
[ ] Boot service does not wait for a physical press
```

---

## 3. Source Fetch and Patch

```bash
./fetch-button-source.sh
```

Confirm:

```text
[ ] Driver fetch succeeds
[ ] Driver unpack succeeds
[ ] Driver patches apply
[ ] rpi_button_input.c exists
[ ] Makefile exists
[ ] rpi-button-overlay.dts exists
[ ] Makefile contains KERNEL_SRC
[ ] Makefile contains modules_install
[ ] Driver uses .remove_new
```

---

## 4. Independent Component Builds

```bash
./build-button-driver.sh
./build-device-tree-overlay.sh
./build-test-tools.sh
```

Confirm:

```text
[ ] rpi_button_input.ko builds
[ ] kernel-module-rpi-button-input is generated
[ ] rpi-button.dtbo builds
[ ] rpi-button.dtbo is deployed
[ ] rpi-button-test builds
[ ] rpi-button-validate builds
[ ] rpi-button-validation.service is packaged
```

---

## 5. Image Build

```bash
./build-image.sh
```

Confirm:

```text
[ ] WIC image exists
[ ] Manifest contains kernel-module-rpi-button-input
[ ] Manifest contains rpi-button-test
[ ] config.txt contains dtoverlay=rpi-button
[ ] Overlay is mapped into overlays/rpi-button.dtbo
[ ] Module autoload configuration exists
[ ] Validation service is installed and enabled
```

---

## 6. Boot Validation

After flashing and booting:

```bash
cat /proc/1/comm
tr -d '\0' \
    < /sys/firmware/devicetree/base/rpi-button/compatible
lsmod | grep rpi_button_input
ls -l /dev/input/event*
```

Expected compatible string:

```text
zale,rpi-button-input
```

---

## 7. systemd Validation

```bash
systemctl is-enabled rpi-button-validation.service
systemctl is-active rpi-button-validation.service
systemctl status rpi-button-validation.service --no-pager
journalctl -b -u rpi-button-validation.service --no-pager
```

Expected:

```text
enabled
active
```

The service is a non-interactive oneshot. It should complete without a button
press.

---

## 8. Interactive Event Test

```bash
rpi-button-test --discover
rpi-button-test --timeout 30
```

Press and release the button.

Expected:

```text
Event: KEY_ENTER pressed
Event: KEY_ENTER released
Status: PASS
```

---

## 9. Complete Target Script

Non-interactive:

```bash
./target-button-check.sh
```

With physical event test:

```bash
./target-button-check.sh --event-test --timeout 30
```

---

## 10. Evidence

Recommended reviewed text files:

```text
validation/output/
├── source-revisions.txt
├── integration-metadata-validation.txt
├── fetched-button-source.txt
├── artifact-validation.txt
├── build-summary.txt
├── resolved-integration-variables.txt
├── boot-config-entries.txt
├── overlay-info.txt
├── image-manifest-entries.txt
├── target-button-check.txt
└── target-button-event-check.txt
```

Do not commit WIC images, Build Directories, downloads, or sstate cache.
