# Raspberry Pi 5 Boot Validation Checklist

## 1. Purpose

Use this checklist after flashing the generated `core-image-base` WIC image to
a microSD card.

Stage 1 validates the standard Raspberry Pi 5 BSP image. It does not require a
custom application, custom kernel module, SSH server, graphical desktop, or
systemd-specific service.

---

## 2. Pre-Boot Checks

Before applying power:

```text
[ ] Artifact validation passed
[ ] bmaptool completed without an error
[ ] Correct SD card was selected
[ ] SD card was removed safely from the build host
[ ] SD card is inserted into the Raspberry Pi 5
[ ] Raspberry Pi 5 has an appropriate power supply
[ ] Display/keyboard or another observation interface is connected
```

Host command:

```bash
./validation/validate-artifacts.sh
```

Expected result:

```text
Result: PASS
```

---

## 3. Boot Observation

Apply power and observe the target.

Confirm:

```text
[ ] Raspberry Pi firmware begins booting
[ ] Linux kernel messages appear
[ ] Root filesystem mounts successfully
[ ] PID 1 starts
[ ] Console, shell, or login prompt becomes available
[ ] The board does not reboot continuously
[ ] No kernel panic is displayed
```

Record the visible boot result in:

```text
validation/output/target-boot-notes.txt
```

A short evidence file is sufficient. Do not copy secrets, passwords, network
credentials, or unnecessary personal information into the repository.

---

## 4. Identify the Hardware

Run on the Raspberry Pi 5:

```bash
tr -d '\0' < /proc/device-tree/model
echo
```

Expected text contains:

```text
Raspberry Pi 5
```

Record:

```text
[ ] Device Tree identifies Raspberry Pi 5
```

---

## 5. Validate the Kernel and Architecture

Run:

```bash
uname -a
uname -m
uname -r
```

Expected architecture:

```text
aarch64
```

Record:

```text
[ ] Linux kernel is running
[ ] Architecture is aarch64
[ ] Kernel version was recorded
```

---

## 6. Validate the Root Filesystem

Run:

```bash
cat /etc/os-release
cat /proc/mounts | grep ' / '
```

Confirm:

```text
[ ] Operating-system identification is available
[ ] Poky is identified, or the expected Yocto distribution is shown
[ ] Root filesystem is mounted
```

---

## 7. Validate the Init Process

Run:

```bash
cat /proc/1/comm
```

This prints the program running as PID 1.

Stage 1 only requires a functioning init process. A specific init manager is
not required because systemd integration is introduced in a later project.

Record:

```text
[ ] PID 1 is running
[ ] Init process name was recorded
```

---

## 8. Inspect the Kernel Command Line

Run:

```bash
cat /proc/cmdline
```

Confirm that a root filesystem is specified and the system did not stop in an
emergency shell.

Record:

```text
[ ] Kernel command line is readable
[ ] Root device or root filesystem configuration is present
```

---

## 9. Check Kernel Messages

Run:

```bash
dmesg | tail -n 100
```

Search for fatal patterns:

```bash
dmesg | grep -Ei 'kernel panic|Oops:|BUG:|Unable to mount root'
```

No output from the second command is the expected result.

Record:

```text
[ ] No kernel panic
[ ] No Oops
[ ] No fatal BUG message
[ ] Root filesystem mounted successfully
```

Warnings that do not prevent boot should be recorded and investigated, but do
not automatically mean the entire stage failed.

---

## 10. Optional Automated Runtime Check

Copy `target-boot-check.sh` to the target using any available method.

Run:

```bash
chmod +x target-boot-check.sh
./target-boot-check.sh | tee target-boot-check.txt
```

Copy the resulting small text file to:

```text
validation/output/target-boot-check.txt
```

Review it before committing.

---

## 11. Final Stage Result

The stage passes when:

```text
[ ] Image built successfully
[ ] Required deploy artifacts exist
[ ] SD card flashed successfully
[ ] Raspberry Pi 5 boots from the SD card
[ ] Linux kernel runs as aarch64
[ ] Root filesystem mounts
[ ] Init process starts
[ ] Console, shell, or login is usable
[ ] No fatal kernel failure is observed
```

Final result template:

```text
Stage:
    01_rpi5_base_image

Build result:
    PASS / FAIL

Deployment result:
    PASS / FAIL

Boot result:
    PASS / FAIL

Machine model:
    <captured model>

Kernel version:
    <captured version>

Architecture:
    aarch64

Init process:
    <captured PID 1 name>

Notes:
    <warnings or observations>
```
