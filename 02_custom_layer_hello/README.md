# Custom Yocto Layer and Hello Application

This project creates the first custom Yocto layer for the Raspberry Pi 5 learning repository.

It adds a small C application named `zale-hello`, builds the application as a BitBake package, installs the package into `core-image-base`, and validates the application after the generated image boots.

The project does not add a systemd service or kernel module yet. Those topics are introduced in later projects.

![workflow](docs/workflow.png)

---

## 1. Learning Goals

This project demonstrates:

- How a custom Yocto layer is structured
- How `conf/layer.conf` makes recipes visible to BitBake
- How to create a simple application recipe
- How `SRC_URI` brings local source files into a recipe
- How `do_compile()` cross-compiles a C application
- How `do_install()` installs files into the package staging directory
- How `${D}` and `${bindir}` map to the target root filesystem
- How `IMAGE_INSTALL:append` adds a package to an existing image
- The difference between building one recipe and building a complete image
- How to validate the package on the Raspberry Pi 5

---

## 2. Project Scope

```text
meta-zale-rpi5
    |
    +-- layer.conf
    |
    '-- zale-hello_1.0.bb
            |
            +-- Fetch local C source
            |
            +-- Cross-compile for ARM64
            |
            +-- Install /usr/bin/zale-hello
            |
            '-- Create zale-hello package
                        |
                        v
              IMAGE_INSTALL:append
                        |
                        v
                core-image-base
                        |
                        v
             Raspberry Pi 5 image
```

Not included yet:

- systemd service
- Out-of-tree kernel module
- Device Tree overlay
- GPIO hardware
- Custom image recipe
- CI build

---

## 3. Directory Structure

```text
02_custom_layer_hello/
├── README.md
├── environment.conf
├── setup-workspace.sh
├── build-application.sh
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
│           ├── zale-hello_1.0.bb
│           └── files/
│               └── zale-hello.c
│
├── docs/
│   └── custom-layer-hello-flow.md
│
└── validation/
    ├── validate-layer.sh
    ├── validate-artifacts.sh
    ├── collect-build-evidence.sh
    ├── target-hello-check.sh
    ├── hello-validation-checklist.md
    └── output/
        └── .gitkeep
```

---

## 4. External Workspace

The project reuses the external Yocto source and cache structure introduced by the previous project:

```text
~/yocto-workspace/
├── sources/
│   ├── poky/
│   └── meta-raspberrypi/
│
├── builds/
│   ├── 01_rpi5_base_image/
│   └── 02_custom_layer_hello/
│
├── downloads/
└── sstate-cache/
```

This project creates an independent Build Directory:

```text
~/yocto-workspace/builds/02_custom_layer_hello/
```

The source repositories, downloads, and shared-state cache remain reusable across projects.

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

Base image:
    core-image-base

Custom layer:
    meta-zale-rpi5

Application recipe:
    zale-hello

Installed target path:
    /usr/bin/zale-hello
```

The setup script records the exact Poky and `meta-raspberrypi` commits in:

```text
validation/output/source-revisions.txt
```

---

## 6. Prerequisites

Complete these projects first:

```text
00_yocto_host_environment
        |
        v
01_rpi5_base_image
```

The base image should already build and boot successfully.

Required host packages include the packages installed by `00_yocto_host_environment`, plus:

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
2. Creates or reuses the Poky source tree.
3. Creates or reuses the `meta-raspberrypi` source tree.
4. Creates the independent Stage 2 Build Directory.
5. Adds `meta-raspberrypi` to `bblayers.conf`.
6. Adds this project's `meta-zale-rpi5` layer.
7. Appends the project configuration to `local.conf`.
8. Verifies that BitBake can discover `zale-hello`.
9. Records the exact source revisions.

To fetch and move existing source trees to the configured refs:

```bash
./setup-workspace.sh --update-sources
```

By default, existing source trees remain at their current commits to avoid silently changing a previously validated baseline.

---

## 8. Inspect the Custom Layer

Show configured layers:

```bash
source ~/yocto-workspace/sources/poky/oe-init-build-env \
    ~/yocto-workspace/builds/02_custom_layer_hello

bitbake-layers show-layers
```

Expected custom layer:

```text
meta-zale-rpi5
```

Show the custom recipe:

```bash
bitbake-layers show-recipes zale-hello
```

Expected result contains:

```text
zale-hello:
  meta-zale-rpi5      1.0
```

Run the project validation:

```bash
./validation/validate-layer.sh
```

---

## 9. Understand the Recipe

The recipe is:

```text
meta-zale-rpi5/
└── recipes-example/
    └── zale-hello/
        └── zale-hello_1.0.bb
```

The filename means:

```text
Recipe name:
    zale-hello

Recipe version:
    1.0

File extension:
    .bb
```

Main recipe flow:

```text
SRC_URI
    file://zale-hello.c
        |
        v
do_compile()
    Cross-compile the C source
        |
        v
do_install()
    Install into ${D}${bindir}
        |
        v
Package content
    /usr/bin/zale-hello
```

`${D}` is a temporary destination root used while constructing packages. It is not the build host's real `/`.

`${bindir}` normally maps to:

```text
/usr/bin
```

Therefore:

```text
${D}${bindir}/zale-hello
```

becomes:

```text
/usr/bin/zale-hello
```

inside the target package and root filesystem.

---

## 10. Build Only the Application Recipe

Run:

```bash
./build-application.sh
```

Main command:

```bash
bitbake zale-hello
```

This proves that BitBake can:

- Find the custom layer
- Find the recipe
- Fetch the local source file
- Select the Raspberry Pi 5 cross compiler
- Compile the application
- Install it into the package staging area
- Generate package metadata

It does not rebuild the complete Raspberry Pi image unless required dependencies are missing.

---

## 11. Add the Package to the Image

The project-specific `local.conf` fragment contains:

```bitbake
IMAGE_INSTALL:append = " zale-hello"
```

The leading space before `zale-hello` is required because `:append` concatenates text directly.

This setting is used for learning and validation. A later project will replace this temporary integration method with a custom image recipe and packagegroup.

---

## 12. Build the Complete Image

Run:

```bash
./build-image.sh
```

Main command:

```bash
bitbake core-image-base
```

The image build uses the recipe package generated from `zale-hello` and installs it into the root filesystem.

Expected target path:

```text
/usr/bin/zale-hello
```

---

## 13. Validate the Build

Validate layer and recipe discovery:

```bash
./validation/validate-layer.sh
```

Validate image integration:

```bash
./validation/validate-artifacts.sh
```

Collect small text evidence:

```bash
./validation/collect-build-evidence.sh
```

Generated evidence includes:

```text
validation/output/
├── source-revisions.txt
├── layer-validation.txt
├── artifact-validation.txt
├── build-summary.txt
├── layers.txt
├── recipe-discovery.txt
├── image-manifest-entry.txt
├── deploy-artifacts.txt
└── sha256sums.txt
```

Review generated evidence before committing it because it can contain local absolute paths.

---

## 14. Flash and Boot

Use the validated Stage 1 flashing script or copy the same safety procedure:

```bash
../01_rpi5_base_image/flash-image.sh /dev/sdX \
    ~/yocto-workspace/builds/02_custom_layer_hello/tmp/deploy/images/raspberrypi5/<image>.wic.bz2
```

Replace `/dev/sdX` with the confirmed whole-disk device for the microSD card.

Never use the build host's system disk.

---

## 15. Validate on Raspberry Pi 5

After booting the generated image, run:

```bash
which zale-hello
ls -l /usr/bin/zale-hello
zale-hello
zale-hello --version
zale-hello --check
```

Expected default output:

```text
Hello from the Zale Yocto custom layer.
Application: zale-hello
Version: 1.0
```

Expected check output includes:

```text
Application: zale-hello
Version: 1.0
Machine: aarch64
Status: PASS
```

The target-side validation script is:

```text
validation/target-hello-check.sh
```

Copy it to the target and run:

```bash
chmod +x target-hello-check.sh
./target-hello-check.sh | tee target-hello-check.txt
```

---

## 16. Expected Result

```text
[PASS] meta-zale-rpi5 is configured
[PASS] layer.conf is compatible with Scarthgap
[PASS] BitBake discovers zale-hello
[PASS] zale-hello recipe builds
[PASS] core-image-base builds
[PASS] image manifest contains zale-hello
[PASS] image root filesystem contains /usr/bin/zale-hello
[PASS] Raspberry Pi 5 boots
[PASS] zale-hello executes on aarch64
[PASS] zale-hello --check returns zero
```

---

## 17. Common Problems

### Custom Layer Is Missing

Check:

```bash
bitbake-layers show-layers
```

Run again:

```bash
./setup-workspace.sh
```

### Recipe Is Not Found

Check:

```bash
bitbake-layers show-recipes zale-hello
```

Verify:

- Recipe ends with `.bb`
- Recipe is below a `recipes-*` directory
- `BBFILES` in `layer.conf` includes the recipe pattern
- Custom layer is present in `bblayers.conf`

### Layer Compatibility Error

Confirm:

```bitbake
LAYERSERIES_COMPAT_zale-rpi5 = "scarthgap"
```

### License Checksum Error

Confirm the recipe contains:

```bitbake
LICENSE = "MIT"

LIC_FILES_CHKSUM = \
    "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"
```

### Application Builds but Is Missing from the Image

Building:

```bash
bitbake zale-hello
```

creates the package but does not automatically place it into every image.

Confirm `local.conf` contains:

```bitbake
IMAGE_INSTALL:append = " zale-hello"
```

Then rebuild:

```bash
bitbake core-image-base
```

### Application Runs on the Host Instead of the Target

Do not run the ARM64 target binary directly from the x86-64 Ubuntu build host.

The recipe uses Yocto's cross compiler. Test the final application on the Raspberry Pi 5 image.

---

## 18. Key Takeaways

- A layer groups related Yocto metadata.
- `layer.conf` tells BitBake where recipes are stored and which Yocto series the layer supports.
- A recipe describes how one software component is fetched, compiled, installed, and packaged.
- `SRC_URI = "file://..."` uses source files stored beside the recipe.
- `do_compile()` builds the application with Yocto's target compiler.
- `do_install()` installs files into `${D}`, not into the build host.
- Building a recipe creates a package.
- Adding a package to `IMAGE_INSTALL` places that package into an image.
- An image build combines packages into a target root filesystem and deployable disk image.
- A custom image recipe is intentionally deferred to a later project.

---

## 19. Next Project

The next project is:

```text
03_systemd_service
```

It will extend the custom layer with a systemd unit that starts a packaged application automatically during boot.
