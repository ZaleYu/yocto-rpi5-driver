# Raspberry Pi 5 Base Yocto Image

This project builds and boots an unmodified Yocto `core-image-base` image for
Raspberry Pi 5.

It is the first project in this repository that performs a real BitBake build.
No custom layer, custom recipe, application, service, kernel module, or Device
Tree overlay is added yet.

The purpose is to validate the complete BSP workflow before introducing custom
software.

![workflow](docs/workflow.png)

---

## 1. Learning Goals

This project demonstrates:

- How Poky, BitBake, and `meta-raspberrypi` work together
- How to create an independent Yocto Build Directory
- How to configure `MACHINE = "raspberrypi5"`
- How to configure shared download and sstate caches
- How to build `core-image-base`
- Where Yocto deploys images, kernels, Device Trees, and manifests
- How to flash a compressed WIC image with `bmaptool`
- How to validate the first boot on a Raspberry Pi 5
- How to preserve small build evidence without committing large artifacts

---

## 2. Project Scope

Included:

```text
Poky
    +
meta-raspberrypi
    +
MACHINE = "raspberrypi5"
    |
    v
core-image-base
    |
    v
Compressed WIC image
    |
    v
SD card
    |
    v
Raspberry Pi 5 boot
```

Not included yet:

- Custom layer
- Custom BitBake recipe
- systemd service
- Out-of-tree kernel module
- Custom Device Tree overlay
- GPIO driver
- Custom image recipe
- Automated CI build

Those features are introduced by later projects.

---

## 3. Directory Structure

```text
01_rpi5_base_image/
├── README.md
├── environment.conf
├── setup-workspace.sh
├── build-image.sh
├── flash-image.sh
│
├── config/
│   ├── local.conf.fragment
│   └── bblayers.conf.example
│
├── docs/
│   └── rpi5-base-image-flow.md
│
└── validation/
    ├── validate-artifacts.sh
    ├── collect-build-evidence.sh
    ├── target-boot-check.sh
    ├── boot-validation-checklist.md
    └── output/
        └── .gitkeep
```

---

## 4. External Workspace Structure

Large source repositories and build output are stored outside this Git
learning project.

Default workspace:

```text
~/yocto-workspace/
├── sources/
│   ├── poky/
│   └── meta-raspberrypi/
│
├── builds/
│   └── 01_rpi5_base_image/
│
├── downloads/
└── sstate-cache/
```

Roles:

```text
sources/
    External Git repositories

builds/01_rpi5_base_image/
    local.conf, bblayers.conf, tmp, package, and deploy output

downloads/
    Shared downloaded source archives and Git mirrors

sstate-cache/
    Shared reusable build-task results
```

The next projects can create different Build Directories while reusing the
same `downloads` and `sstate-cache` directories.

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

Image recipe:
    core-image-base
```

The setup script records the exact Git commit used by each source repository
in:

```text
validation/output/source-revisions.txt
```

The Poky release is selected by a release tag. The Raspberry Pi BSP starts from
the matching `scarthgap` branch and its exact resolved commit is recorded.

---

## 6. Prerequisites

Complete the previous project first:

```text
00_yocto_host_environment
```

The host must provide the standard Yocto build dependencies.

For the current Scarthgap host package list, also ensure that `libcrypt-dev` is
installed:

```bash
sudo apt-get update
sudo apt-get install libcrypt-dev
```

Install `bmaptool` for SD-card deployment:

```bash
sudo apt-get install bmap-tools
```

Verify the host and future workspace:

```bash
../00_yocto_host_environment/check-host.sh ~/yocto-workspace
```

Hardware required for deployment:

- Raspberry Pi 5 Model B
- Suitable Raspberry Pi 5 power supply
- microSD card
- USB SD-card reader for the Ubuntu build host
- Display and keyboard, serial console, or another way to observe boot

---

## 7. Configuration Files

### `environment.conf`

Defines:

- Source repository URLs and refs
- Yocto release
- Target machine
- Image recipe
- External workspace paths
- Build and deploy paths

The default workspace can be overridden:

```bash
export YOCTO_WORKSPACE="$HOME/my-yocto-workspace"
```

Run all project scripts from the same shell after exporting the variable.

### `config/local.conf.fragment`

Adds only project-specific settings:

```bitbake
MACHINE = "raspberrypi5"
DISTRO ?= "poky"
LICENSE_FLAGS_ACCEPTED += "synaptics-killswitch"
```

The setup script also writes absolute `DL_DIR` and `SSTATE_DIR` values into the
actual Build Directory's `conf/local.conf`.

### `config/bblayers.conf.example`

Documents the required layer structure. The setup script creates the actual
configuration and calls:

```bash
bitbake-layers add-layer <meta-raspberrypi-path>
```

---

## 8. Prepare the Workspace

Run:

```bash
./setup-workspace.sh
```

The first run:

1. Creates the external workspace directories.
2. Clones Poky.
3. Checks out the configured Poky release.
4. Clones `meta-raspberrypi`.
5. Checks out the matching BSP branch.
6. Creates the independent Build Directory.
7. Adds `meta-raspberrypi` to `bblayers.conf`.
8. Appends the Raspberry Pi 5 settings to `local.conf`.
9. Records the exact source commits.

Expected important paths:

```text
~/yocto-workspace/sources/poky
~/yocto-workspace/sources/meta-raspberrypi
~/yocto-workspace/builds/01_rpi5_base_image/conf/local.conf
~/yocto-workspace/builds/01_rpi5_base_image/conf/bblayers.conf
```

### Existing Source Trees

By default, the script keeps existing source trees at their current commits.
This avoids silently changing a previously successful build baseline.

To fetch and move them to the currently configured refs:

```bash
./setup-workspace.sh --update-sources
```

Review the new commits before rebuilding.

---

## 9. Inspect the Generated Configuration

Check the machine setting:

```bash
grep -n 'MACHINE' \
    ~/yocto-workspace/builds/01_rpi5_base_image/conf/local.conf
```

Check accepted license flags:

```bash
grep -n 'LICENSE_FLAGS_ACCEPTED' \
    ~/yocto-workspace/builds/01_rpi5_base_image/conf/local.conf
```

Check configured layers:

```bash
source ~/yocto-workspace/sources/poky/oe-init-build-env \
    ~/yocto-workspace/builds/01_rpi5_base_image

bitbake-layers show-layers
```

Expected layers include:

```text
meta
meta-poky
meta-yocto-bsp
meta-raspberrypi
```

---

## 10. Build the Image

Return to the project directory and run:

```bash
./build-image.sh
```

The main BitBake command is:

```bash
bitbake core-image-base
```

The first build may download and compile a large software stack, including
native tools, the cross toolchain, kernel, libraries, utilities, packages, and
the root filesystem.

A later build can reuse data from:

```text
~/yocto-workspace/downloads
~/yocto-workspace/sstate-cache
```

---

## 11. Generated Outputs

The main deploy directory is:

```text
~/yocto-workspace/builds/01_rpi5_base_image/
└── tmp/deploy/images/raspberrypi5/
```

Important output types include:

```text
*.wic.bz2
    Compressed full-disk image for the SD card

*.wic.bmap
    Block map used by bmaptool

*.manifest
    List of packages installed in the image

Image*
    ARM64 Linux kernel image

*rpi-5*.dtb
    Raspberry Pi 5 Device Tree Blob

modules-*.tgz
    Optional separately deployed kernel-module archive
```

The exact filenames include machine, version, and build information.

Do not commit large deploy artifacts to Git.

---

## 12. Validate Build Artifacts

Run:

```bash
./validation/validate-artifacts.sh
```

The script checks:

- Deploy directory
- `.wic.bz2` image
- bzip2 integrity
- `.wic.bmap`
- package manifest
- ARM64 kernel image
- Raspberry Pi 5 Device Tree
- optional module archive

Generated report:

```text
validation/output/artifact-validation.txt
```

Collect small GitHub-friendly evidence:

```bash
./validation/collect-build-evidence.sh
```

Generated evidence can include:

```text
validation/output/build-summary.txt
validation/output/layers.txt
validation/output/deploy-artifacts.txt
validation/output/image-manifest.txt
validation/output/sha256sums.txt
validation/output/source-revisions.txt
```

Review these files before committing them because they contain local paths and
build metadata.

---

## 13. Identify the SD Card

Insert the microSD card into the Ubuntu build host.

List block devices:

```bash
lsblk -o NAME,MODEL,SIZE,TYPE,FSTYPE,MOUNTPOINTS
```

Example only:

```text
sda      Virtual Disk   200G disk
├─sda1                  1G part /boot
└─sda2                199G part /

sdb      SD Reader       32G disk
└─sdb1                   32G part /media/user/SD
```

In this example:

```text
/dev/sda
    Build-host system disk. Never overwrite it.

/dev/sdb
    Example SD-card device.
```

Your actual device name may be different.

Unmount all SD-card partitions before flashing:

```bash
sudo umount /dev/sdX1
sudo umount /dev/sdX2
```

Do not copy the example `/dev/sdX` literally.

---

## 14. Flash the SD Card

Run the safety-checked flashing script with the whole disk device:

```bash
./flash-image.sh /dev/sdX
```

Do not pass a partition such as:

```text
/dev/sdX1
```

The script:

1. Locates the newest generated `.wic.bz2` image.
2. Verifies the corresponding `.wic.bmap` exists.
3. Requires a whole-disk block device.
4. Refuses mounted devices.
5. Displays the device model and size.
6. Requires typing the complete device path again.
7. Runs `bmaptool copy`.
8. Synchronizes pending writes.

A specific image can be selected explicitly:

```bash
./flash-image.sh \
    /dev/sdX \
    /path/to/core-image-base-raspberrypi5.rootfs.wic.bz2
```

All data on the selected device will be destroyed.

---

## 15. Boot the Raspberry Pi 5

After flashing:

1. Remove the SD card safely.
2. Insert it into the Raspberry Pi 5.
3. Connect a display and keyboard or another boot-observation interface.
4. Apply power.
5. Observe firmware, kernel, init, and login output.

The first success criterion is a usable console or login prompt.

This project does not require a graphical desktop.

---

## 16. Target Validation

Follow:

```text
validation/boot-validation-checklist.md
```

The primary manual checks are:

```bash
cat /proc/device-tree/model
uname -a
uname -m
cat /etc/os-release
cat /proc/cmdline
cat /proc/1/comm
```

Optional runtime script:

```text
validation/target-boot-check.sh
```

Copy it to the target using any available transfer method, then run:

```bash
chmod +x target-boot-check.sh
./target-boot-check.sh | tee target-boot-check.txt
```

The script does not require systemd or SSH.

---

## 17. Expected Result

```text
[PASS] Poky source prepared
[PASS] meta-raspberrypi source prepared
[PASS] raspberrypi5 machine configured
[PASS] core-image-base built
[PASS] WIC image generated
[PASS] Image flashed to SD card
[PASS] Raspberry Pi 5 firmware started
[PASS] Linux kernel started
[PASS] Root filesystem mounted
[PASS] Init process started
[PASS] Console or login prompt available
```

---

## 18. Common Problems

### Missing `libcrypt-dev`

Install:

```bash
sudo apt-get install libcrypt-dev
```

### License Flag Error

Confirm that `local.conf` contains:

```bitbake
LICENSE_FLAGS_ACCEPTED += "synaptics-killswitch"
```

### Layer Compatibility Error

Confirm that Poky and `meta-raspberrypi` use matching Scarthgap-compatible
revisions.

Check:

```bash
cat validation/output/source-revisions.txt
```

### Fetch Failure

Check:

- Internet connection
- DNS
- Proxy configuration
- Firewall restrictions
- Repository availability

Retry only after identifying whether the failure is temporary or persistent.

### Disk Space Exhausted

Check:

```bash
df -h ~/yocto-workspace
```

Do not delete the shared downloads or sstate cache blindly. First inspect which
Build Directory or `tmp` tree is consuming space.

### SD Card Is Mounted

The flashing script intentionally refuses mounted media. Unmount every
partition and retry.

### Raspberry Pi Does Not Boot

Check:

- Correct image was flashed
- SD card was written successfully
- Raspberry Pi 5 power supply is adequate
- SD card is inserted correctly
- Display is connected to an appropriate HDMI output
- Boot partition exists on the SD card
- The target is actually a Raspberry Pi 5

Re-run artifact validation and re-flash the entire card rather than copying
individual files manually.

---

## 19. Key Takeaways

- Poky provides the reference Yocto distribution and OpenEmbedded build setup.
- `meta-raspberrypi` supplies Raspberry Pi BSP metadata and machine support.
- `MACHINE` selects the target hardware configuration.
- An Image recipe selects the root-filesystem content and image construction.
- The Build Directory contains local configuration and generated output.
- External source repositories should not be copied into this Git learning
  project.
- `downloads` and `sstate-cache` can be shared across independent exercises.
- `.wic.bz2` is the deployable disk image, while `.wic.bmap` accelerates and
  verifies flashing.
- A successful BitBake command is not enough; image deployment and target boot
  must also be validated.

---

## 20. Next Project

The next project is:

```text
02_custom_layer_hello
```

It will reuse the Raspberry Pi 5 BSP workflow and add the first custom Yocto
layer and application recipe.
