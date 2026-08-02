# Yocto Raspberry Pi 5 Driver Integration Project

This repository is a progressive Yocto Project learning and implementation environment for **Raspberry Pi 5**.

It begins with build-host preparation and a clean Raspberry Pi 5 base image, then gradually introduces a custom layer, user-space application packaging, systemd integration, out-of-tree Linux kernel modules, Device Tree overlays, a real GPIO button driver, a custom product image, boot validation, GitHub Actions CI, and finally a reproducible **kas-based build configuration**.

The goal is not only to build a bootable image, but to understand how a Linux driver becomes part of a complete, reproducible embedded Linux product.

---

## 1. Repository Purpose

The purpose of this repository is to demonstrate a complete embedded Linux integration workflow using Yocto and Raspberry Pi 5.

The learning path connects several areas that are often studied separately:

```text
Linux Driver Development
        +
Yocto Metadata
        +
Device Tree
        +
systemd
        +
Image Composition
        +
Boot Validation
        +
Continuous Integration
        |
        v
Reproducible Raspberry Pi 5 Product Image
```

The repository covers:

- Yocto build-host preparation
- Poky and OpenEmbedded workflow
- `meta-raspberrypi`
- Raspberry Pi 5 machine configuration
- `core-image-base`
- Custom Yocto layers
- BitBake recipes
- Application packaging
- systemd service integration
- Out-of-tree Linux kernel modules
- Local-source and Git-sourced kernel modules
- Device Tree overlay packaging
- Raspberry Pi boot-partition integration
- GPIO button driver integration
- Linux input subsystem validation
- Custom packagegroups
- Custom image recipes
- Product identity metadata
- Boot-time validation
- Automated diagnostics
- GitHub Actions CI
- Manual CI workspace assembly
- kas-based reproducible configuration
- Source and build reproducibility

The projects are organized as a progression so that each stage introduces one additional product-integration concept.

---

## 2. Target Platform

The repository is built around the following environment:

| Item | Configuration |
|---|---|
| Target board | Raspberry Pi 5 |
| Target architecture | ARM64 |
| Yocto release | Scarthgap |
| Yocto version | 5.0.18 |
| Poky reference | `yocto-5.0.18` |
| Raspberry Pi BSP | `meta-raspberrypi` |
| BSP branch | `scarthgap` |
| Machine | `raspberrypi5` |
| Distribution | `poky` |
| Base image | `core-image-base` |
| Product image | `zale-rpi5-image` |
| Build host | x86-64 Ubuntu Linux / Linux VM |
| Build system | BitBake / OpenEmbedded |
| CI configuration | GitHub Actions |
| Reproducible build configuration | kas 5.4 |

The build host and target are intentionally separated:

```text
Build Host
Ubuntu Linux / x86-64
        |
        | BitBake cross compilation
        v
Target
Raspberry Pi 5 / ARM64
```

---

## 3. Repository Structure

The repository contains eleven progressive projects:

```text
yocto-rpi5-driver/
├── 00_yocto_host_environment/
├── 01_rpi5_base_image/
├── 02_custom_layer_hello/
├── 03_systemd_service/
├── 04_kernel_module_local_source/
├── 05_kernel_module_git_source/
├── 06_rpi_button_driver_integration/
├── 07_custom_rpi5_image/
├── 08_boot_validation/
├── 09_ci_manual_configuration/
└── 10_ci_kas_configuration/
```

The progression is:

```text
Host Environment
        |
        v
Base Raspberry Pi 5 Image
        |
        v
Custom Layer and Application
        |
        v
systemd Service
        |
        v
Local-Source Kernel Module
        |
        v
Git-Sourced Kernel Module
        |
        v
Real GPIO Driver + Device Tree
        |
        v
Custom Product Image
        |
        v
Boot Validation Framework
        |
        v
Manual GitHub Actions CI
        |
        v
kas-Based Reproducible CI
```

---

# 4. Recommended Learning Roadmap

## Stage 00: Yocto Build Host Environment

Directory:

```text
00_yocto_host_environment/
```

This stage prepares and validates the Linux build host before any Yocto source is downloaded or compiled.

It demonstrates:

- Build-host versus target-device separation
- Required Ubuntu host packages
- Host architecture validation
- Tool-version checks
- RAM and disk-space checks
- Locale validation
- Filesystem suitability checks
- Reusable environment reporting

Conceptually:

```text
Ubuntu Host
    |
    +-- Required Packages
    +-- Tool Versions
    +-- Locale
    +-- Disk Space
    +-- Memory
    '-- Filesystem Checks
            |
            v
      Ready for Yocto
```

### Why This Stage Matters

Yocto builds depend heavily on the host environment.

Validating the host first reduces build failures caused by missing packages, unsupported host settings, insufficient storage, or locale problems.

---

## Stage 01: Raspberry Pi 5 Base Image

Directory:

```text
01_rpi5_base_image/
```

This is the first real BitBake image build.

The stage combines:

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
WIC Image
        |
        v
SD Card
        |
        v
Raspberry Pi 5 Boot
```

It demonstrates:

- Poky setup
- `meta-raspberrypi`
- Independent Yocto Build Directory
- `MACHINE = "raspberrypi5"`
- Shared `DL_DIR`
- Shared `SSTATE_DIR`
- `core-image-base`
- Deploy artifacts
- WIC image generation
- Flashing with `bmaptool`
- First-boot validation

No custom layer or driver is added yet.

The purpose is to validate the BSP before adding product-specific software.

---

## Stage 02: Custom Layer and Hello Application

Directory:

```text
02_custom_layer_hello/
```

This stage introduces the custom layer:

```text
meta-zale-rpi5
```

and adds a small C application:

```text
zale-hello
```

Architecture:

```text
zale-hello.c
      |
      v
zale-hello_1.0.bb
      |
      v
BitBake Cross Compilation
      |
      v
Package
      |
      v
IMAGE_INSTALL
      |
      v
core-image-base
      |
      v
/usr/bin/zale-hello
```

It demonstrates:

- Custom layer structure
- `conf/layer.conf`
- BitBake application recipes
- `SRC_URI`
- `do_compile()`
- `do_install()`
- `${D}`
- `${bindir}`
- Package creation
- Image package installation
- Target-side validation

---

## Stage 03: systemd Service Integration

Directory:

```text
03_systemd_service/
```

This stage converts the hello application into a boot-managed service.

Architecture:

```text
zale-hello.c
      +
zale-hello.service
      |
      v
Yocto Recipe
      |
      +-- Build application
      +-- Install executable
      +-- Install service unit
      '-- Enable service
              |
              v
       Raspberry Pi Boot
              |
              v
           systemd
              |
              v
       zale-hello.service
```

It demonstrates:

- `INIT_MANAGER = "systemd"`
- Yocto `systemd` class
- Service packaging
- `SYSTEMD_SERVICE:${PN}`
- `SYSTEMD_AUTO_ENABLE`
- `WantedBy=multi-user.target`
- `journalctl`
- Boot-time application startup
- Service lifecycle validation

---

## Stage 04: Local-Source Out-of-Tree Kernel Module

Directory:

```text
04_kernel_module_local_source/
```

This is the first Yocto kernel-module project.

The module source is stored directly in the custom layer.

The example uses the `simple_misc_rw` driver.

Architecture:

```text
simple_misc_rw_drv.c
        +
      Makefile
        |
        v
simple-misc-rw_1.0.bb
        |
        v
   inherit module
        |
        v
Linux Kernel Build System
        |
        v
simple_misc_rw_drv.ko
        |
        v
kernel-module-simple-misc-rw-drv
        |
        +-- Auto-load at boot
        |
        '-- Install into image
```

A separate user-space test application validates:

```text
write()
   |
   v
/dev/simple_misc_rw
   |
   v
Kernel Driver
   |
   v
read()
   |
   v
Round-Trip Validation
```

This stage demonstrates:

- Out-of-tree kernel-module recipes
- `inherit module`
- `KERNEL_SRC`
- Local `file://` sources
- Kernel-module package naming
- `KERNEL_MODULE_AUTOLOAD`
- User-space driver validation
- Image integration

---

## Stage 05: Git-Sourced Out-of-Tree Kernel Module

Directory:

```text
05_kernel_module_git_source/
```

This stage keeps the Yocto integration metadata in the layer while fetching the actual driver source from Git.

Source flow:

```text
GitHub Driver Repository
        |
        | Fixed SRCREV
        v
BitBake Git Fetcher
        |
        v
DL_DIR Git Mirror
        |
        v
${WORKDIR}/git
        |
        v
Selected Driver Directory
        |
        v
Yocto Integration Patch
        |
        v
inherit module
        |
        v
Kernel Module Package
```

It demonstrates:

- Git source fetching
- `SRC_URI` with Git
- `SRCREV`
- Fixed source revisions
- BitBake download mirrors
- `${WORKDIR}/git`
- `${S}`
- Yocto-maintained integration patches
- Separation of upstream source and BSP integration metadata
- Source provenance

### Why Fixed `SRCREV` Matters

Using a fixed commit creates a reproducible relationship between:

```text
Yocto Metadata
        |
        v
Exact Driver Source Version
```

This is preferable to automatically following the latest source revision in product builds.

---

## Stage 06: Raspberry Pi Button Driver Integration

Directory:

```text
06_rpi_button_driver_integration/
```

This stage integrates a real Raspberry Pi GPIO button driver into the Yocto image.

Hardware:

```text
HW-483 Button Module        Raspberry Pi 5

S / OUT   ----------------> GPIO23 / Pin 16
+ / VCC   ----------------> 3.3 V  / Pin 17
- / GND   ----------------> GND    / Pin 20
```

The complete integration becomes:

```text
Git-Sourced Linux Driver
        |
        v
Kernel Module Recipe
        |
        +--------------------+
        |                    |
        v                    v
Kernel Module          Device Tree Overlay
        |                    |
        v                    v
Module Autoload       Boot Partition
        |                    |
        +---------+----------+
                  |
                  v
           Raspberry Pi 5
                  |
                  v
            GPIO23 Interrupt
                  |
                  v
        Linux Input Subsystem
                  |
                  v
          /dev/input/eventX
                  |
                  v
          Validation Tools
```

This stage demonstrates:

- Real hardware driver integration
- Platform-driver and Device Tree matching
- Custom `.dtbo` generation
- `IMAGE_BOOT_FILES`
- `RPI_EXTRA_CONFIG`
- GPIO descriptor API
- GPIO interrupt
- Linux input subsystem
- Kernel-version compatibility patches
- Module autoload
- Interactive hardware testing
- systemd-based non-interactive boot validation

This is the stage where the repository becomes a complete example of:

```text
Driver Source
    +
Yocto Recipe
    +
Device Tree
    +
Kernel
    +
Boot Configuration
    +
User-Space Validation
```

---

## Stage 07: Custom Raspberry Pi 5 Product Image

Directory:

```text
07_custom_rpi5_image/
```

The earlier projects extend `core-image-base` mainly through Build Directory configuration.

This stage moves product definition into version-controlled metadata.

Three product-level components are introduced:

```text
packagegroup-zale-rpi5
zale-rpi5-image
zale-image-release
```

The build target changes from:

```bash
bitbake core-image-base
```

to:

```bash
bitbake zale-rpi5-image
```

Architecture:

```text
Product Packages
      |
      v
packagegroup-zale-rpi5
      |
      v
zale-rpi5-image
      |
      +-- Driver
      +-- Device Tree Overlay
      +-- Test Tools
      +-- Validation Service
      '-- Product Identity
              |
              v
       Product WIC Image
```

This stage demonstrates:

- Custom image recipe
- Product packagegroups
- Runtime and validation package grouping
- Machine-specific package architecture
- Product identity
- Version-controlled image composition
- Separation between developer configuration and product metadata

---

## Stage 08: Boot Validation Framework

Directory:

```text
08_boot_validation/
```

This stage focuses on system-level validation rather than adding another device feature.

The validation architecture is:

```text
Build-Time Metadata Validation
        |
        v
Image Artifact Validation
        |
        v
Raspberry Pi Boot
        |
        v
Driver Validation
        |
        v
Whole-Image Boot Validation
        |
        +-- PASS -> Readiness Marker
        |
        '-- FAIL -> Diagnostic Collection
```

It demonstrates:

- Component validation versus image validation
- systemd oneshot validation services
- Service ordering
- `After=`
- `Wants=`
- `OnFailure=`
- Failure-diagnostic collection
- `systemd-tmpfiles`
- Persistent validation evidence
- Machine-readable PASS/FAIL results
- Runtime readiness markers
- Validation reruns without rebuilding the image

This stage turns the product image into something that can report whether the expected software stack actually became operational after boot.

---

## Stage 09: Manual GitHub Actions CI

Directory:

```text
09_ci_manual_configuration/
```

This stage moves the Yocto project into CI.

The workspace is intentionally assembled manually so every CI operation remains visible.

Typical CI flow:

```text
GitHub Event
    |
    v
GitHub Actions
    |
    +-- Install Host Packages
    +-- Clone Pinned Poky
    +-- Clone meta-raspberrypi
    +-- Initialize Build Directory
    +-- Add Layers
    +-- Configure local.conf
    +-- Parse Metadata
    +-- Build Components / Image
    +-- Collect Evidence
    '-- Upload Small Artifacts
```

It demonstrates:

- `push`
- `pull_request`
- `workflow_dispatch`
- Least-privilege workflow permissions
- CI concurrency control
- Metadata-only checks
- Full Yocto image builds
- Self-hosted runner strategy
- Shared `DL_DIR`
- Shared `SSTATE_DIR`
- Failure-log collection
- Reproducibility evidence

### Runner Strategy

A GitHub-hosted runner is suitable for lightweight metadata checks.

A full Raspberry Pi Yocto image build is much larger, so the repository uses a self-hosted runner strategy for dependable full builds.

---

## Stage 10: kas-Based Reproducible CI

Directory:

```text
10_ci_kas_configuration/
```

This final stage replaces manual workspace construction with version-controlled kas configuration.

Stage 09:

```text
Shell Scripts
    |
    +-- git clone
    +-- oe-init-build-env
    +-- bitbake-layers add-layer
    +-- local.conf edits
    '-- bitbake
```

Stage 10:

```text
kas YAML
    |
    +-- Repositories
    +-- Layers
    +-- Machine
    +-- Distribution
    +-- Configuration
    +-- Build Profiles
    '-- Lockfile
            |
            v
       Reproducible Build
```

The project uses:

```text
kas.yml
kas.lock.yml
metadata profile
components profile
full-image profile
```

It demonstrates:

- kas project configuration
- Repository definitions
- Layer definitions
- `machine`
- `distro`
- `local_conf_header`
- Configuration includes
- Build profiles
- Exact repository locking
- `kas checkout`
- `kas dump`
- `kas shell`
- `kas build`
- `kas lock`
- Shared developer and CI configuration

### Final Build Model

```text
Git Repository
      |
      v
kas.yml + kas.lock.yml
      |
      v
Pinned Poky + BSP + Product Layer
      |
      v
BitBake
      |
      v
zale-rpi5-image
      |
      v
Raspberry Pi 5
      |
      v
Boot Validation
```

This is the final repository objective:

> The same version-controlled configuration can reconstruct the product build in both a developer Ubuntu environment and CI.

---

# 5. Yocto Concepts Covered

| Area | Technologies / Concepts |
|---|---|
| Build host | Ubuntu host preparation and validation |
| Build system | BitBake, OpenEmbedded |
| Core metadata | Poky |
| Raspberry Pi BSP | `meta-raspberrypi` |
| Machine | `raspberrypi5` |
| Base image | `core-image-base` |
| Custom layer | `meta-zale-rpi5` |
| Recipes | Application, kernel module, overlay, test, image recipes |
| Package installation | `IMAGE_INSTALL` |
| Services | systemd integration |
| Kernel modules | `inherit module`, `KERNEL_MODULE_AUTOLOAD` |
| Source management | Local source, Git fetcher, fixed `SRCREV` |
| Patch management | Layer-maintained compatibility patches |
| Device Tree | Custom Raspberry Pi overlay |
| Boot integration | `IMAGE_BOOT_FILES`, `RPI_EXTRA_CONFIG` |
| Product definition | Packagegroup and custom image recipe |
| Validation | systemd boot validation and diagnostics |
| CI | GitHub Actions |
| Reproducibility | Shared caches, pinned revisions, kas lockfile |
| Product build | `zale-rpi5-image` |

---

# 6. Source-to-Image Integration Flow

A central concept in this repository is that a Linux driver is not complete when only the `.ko` file builds.

A product requires multiple integration layers:

```text
Driver Source
      |
      v
BitBake Recipe
      |
      v
Kernel Module Package
      |
      +----------------------+
      |                      |
      v                      v
Device Tree Overlay     Test Application
      |                      |
      v                      v
Boot Configuration      Validation Service
      |                      |
      +-----------+----------+
                  |
                  v
             Packagegroup
                  |
                  v
          Custom Image Recipe
                  |
                  v
             WIC Image
                  |
                  v
             SD Card
                  |
                  v
          Raspberry Pi 5 Boot
                  |
                  v
         Automated Validation
```

This flow connects Linux driver development with embedded Linux product integration.

---

# 7. Custom Layer Structure

The projects progressively build a custom Yocto layer named:

```text
meta-zale-rpi5
```

A representative final structure includes:

```text
meta-zale-rpi5/
├── conf/
│   └── layer.conf
├── recipes-apps/
├── recipes-bsp/
├── recipes-core/
│   ├── images/
│   └── packagegroups/
├── recipes-kernel/
├── recipes-test/
└── recipes-validation/
```

Responsibilities are separated by metadata type.

This follows the Yocto layer model:

```text
Hardware / BSP Integration
        +
Kernel Integration
        +
Applications
        +
Product Policy
        +
Validation
        |
        v
Embedded Linux Product
```

---

# 8. Local Source vs Git Source

Stages 04 and 05 intentionally implement the same kernel-module concept using two source strategies.

## Local Source

```text
Yocto Layer
    |
    +-- Driver C File
    +-- Makefile
    '-- Recipe
```

Advantages:

- Simple for learning
- Self-contained
- Easy to modify

## Git Source

```text
Driver Repository
        |
        | fixed commit
        v
Yocto Recipe
        |
        +-- Integration Metadata
        '-- Compatibility Patch
```

Advantages:

- Driver and Yocto integration remain separate
- Source revision can be pinned
- Driver can evolve independently
- Better suited to CI and product maintenance

The Git-sourced model is closer to a scalable product architecture.

---

# 9. Kernel Module Integration

The kernel-module recipes use the Yocto module class:

```bitbake
inherit module
```

Conceptually:

```text
Selected Yocto Kernel
        |
        v
Kernel Build Environment
        |
        v
Out-of-Tree Driver Source
        |
        v
.ko
        |
        v
kernel-module-* Package
        |
        v
Root Filesystem
```

The important point is that the driver is built against the same kernel selected for the image.

This reduces the mismatch risk that can occur when a `.ko` file is built separately from the target image.

---

# 10. Device Tree and Raspberry Pi Boot Integration

The GPIO button project requires both:

```text
Kernel Module
        +
Device Tree Overlay
```

The overlay is integrated into the Raspberry Pi boot partition using Yocto metadata.

The boot configuration also includes:

```text
dtoverlay=<overlay-name>
```

Conceptually:

```text
Device Tree Overlay Recipe
        |
        v
.dtbo
        |
        v
IMAGE_BOOT_FILES
        |
        v
Raspberry Pi Boot Partition
        |
        v
config.txt
        |
        v
dtoverlay=
        |
        v
Platform Device
        |
        v
Linux Driver probe()
```

This demonstrates how non-discoverable GPIO hardware is described and instantiated in an embedded Linux product.

---

# 11. Product Image Architecture

The custom image separates package selection from developer-local configuration.

```text
packagegroup-zale-rpi5
        |
        +-- Runtime Components
        |
        '-- Validation Components
                |
                v
         zale-rpi5-image
                |
                +-- Base Linux Image
                +-- Kernel Driver
                +-- Device Tree Overlay
                +-- Test Tools
                +-- Validation Services
                '-- Product Identity
```

The final build command is:

```bash
bitbake zale-rpi5-image
```

This is more maintainable than keeping product package selection only in `local.conf`.

---

# 12. Boot Validation Architecture

The repository treats successful image compilation and successful system boot as separate validation levels.

```text
BitBake Success
    !=
Product Runtime Success
```

Validation therefore continues after deployment:

```text
Build
  |
  v
Artifact Check
  |
  v
Boot
  |
  v
systemd
  |
  v
Driver Check
  |
  v
Device Check
  |
  v
Service Check
  |
  +-- PASS
  |
  '-- FAIL -> Collect Diagnostics
```

This provides evidence suitable for:

- Engineering review
- Regression testing
- CI
- Failure analysis
- Product-readiness checks

---

# 13. CI Evolution

The repository intentionally contains two CI approaches.

## Manual CI Configuration

```text
GitHub Actions YAML
        |
        v
Shell-Controlled Workspace Setup
        |
        v
BitBake
```

This approach is useful for learning exactly what is required to reconstruct a Yocto workspace.

## kas-Based CI

```text
GitHub Actions
        |
        v
kas Configuration
        |
        v
Locked Repositories
        |
        v
BitBake
```

This approach reduces procedural shell logic and moves the build definition into declarative, version-controlled YAML.

The two stages show the progression from:

```text
"How do I construct the build?"
```

to:

```text
"How do I describe the build reproducibly?"
```

---

# 14. Reproducibility Strategy

The repository uses several mechanisms to improve reproducibility:

- Pinned Yocto release
- Pinned Poky reference
- Matching `meta-raspberrypi` branch
- Fixed driver `SRCREV`
- Version-controlled layer metadata
- Version-controlled image recipe
- Shared download cache
- Shared sstate cache
- CI evidence collection
- kas project configuration
- kas lockfile

Conceptually:

```text
Source Revisions
      +
Layer Metadata
      +
Machine Configuration
      +
Product Policy
      +
Build Tool Configuration
      |
      v
Reconstructable Image Build
```

---

# 15. Common Build Workflow

The exact scripts differ by stage, but the common Yocto workflow is:

```text
Prepare Host
      |
      v
Fetch Poky and BSP Layers
      |
      v
Initialize Build Directory
      |
      v
Configure MACHINE / DISTRO
      |
      v
Add Custom Layer
      |
      v
BitBake Recipe or Image
      |
      v
Deploy Artifacts
      |
      v
Flash SD Card
      |
      v
Boot Raspberry Pi 5
      |
      v
Validate
```

Typical image build:

```bash
bitbake zale-rpi5-image
```

The base-image stage instead builds:

```bash
bitbake core-image-base
```

---

# 16. Engineering Deliverables

Each stage is prepared as an independently understandable engineering package.

Typical contents include:

- Stage-specific README
- Environment configuration
- Workspace setup scripts
- Build scripts
- BitBake configuration examples
- Custom Yocto layer
- Recipes
- Device Tree integration metadata
- Kernel-module metadata
- Validation scripts
- Validation checklists
- CI workflow configuration
- kas configuration
- Architecture documentation
- Workflow diagrams

This structure supports:

- Technical review
- Knowledge transfer
- New engineer onboarding
- Reproduction of previous builds
- CI integration
- Failure analysis
- Future product extension

---

# 17. Validation Strategy

The repository validates the project at multiple levels.

| Validation Level | Examples |
|---|---|
| Host | Packages, tools, locale, disk, memory |
| Metadata | Layer and recipe parsing |
| Component build | Application, module, overlay |
| Image artifact | WIC image and deploy outputs |
| Boot | Raspberry Pi reaches expected runtime state |
| Driver | Module loaded and device created |
| Device Tree | Overlay creates expected platform device |
| Input | GPIO button produces Linux input events |
| Service | systemd service active |
| Product | Product identity and required packages present |
| Boot framework | Machine-readable PASS/FAIL |
| Failure analysis | Automated diagnostic collection |
| CI | Metadata and full-image jobs |
| Reproducibility | kas lock and generated configuration evidence |

This layered validation model is one of the central themes of the repository.

---

# 18. Business and Engineering Value

Although this repository is a learning and integration project, the workflow reflects product-development practices.

## 18.1 Driver-to-Product Integration

The project demonstrates that Linux driver delivery requires more than driver source code.

A real product also needs:

- Build metadata
- Device description
- Boot configuration
- Package integration
- Validation
- Reproducibility

---

## 18.2 Reduced Manual Integration

Yocto metadata converts manual installation procedures into version-controlled build instructions.

Instead of:

```text
Build Driver
Copy Driver
Copy Overlay
Edit config.txt
Install Test Tool
Install Service
Configure Boot
```

the product is described as:

```text
Recipes
    +
Layer Metadata
    +
Image Recipe
    |
    v
BitBake
    |
    v
Deployable Image
```

---

## 18.3 Reproducible Product Builds

Pinned source versions and kas configuration make it easier to reconstruct the same software stack in:

- Developer environments
- Build servers
- CI
- Future maintenance environments

---

## 18.4 Automated Validation

The boot-validation framework provides machine-readable product health evidence rather than relying only on manual inspection.

---

## 18.5 Reusable Embedded Linux Architecture

The project structure can be adapted to future products that require:

- Custom Linux drivers
- Device Tree integration
- Product-specific packages
- Custom system services
- Hardware validation
- Automated image generation
- CI

---

# 19. Notes and Limitations

This repository is intended for learning, experimentation, and architecture demonstration.

A production Yocto project may additionally require:

- Secure Boot
- Signed artifacts
- OTA update integration
- Production package feeds
- SBOM generation
- CVE monitoring
- License-compliance review
- Long-term source mirrors
- Release signing
- Hardware test automation
- Manufacturing provisioning
- Production secrets management
- Formal release-management policy

The example GPIO button driver and validation applications are learning components rather than replacements for upstream Linux solutions where an existing standard driver already satisfies the product requirement.

---

# 20. Suggested Study Method

For each stage:

1. Read the stage README.
2. Study `docs/workflow.png`.
3. Review `environment.conf`.
4. Review the provided configuration fragments.
5. Inspect the custom layer and recipes.
6. Understand what changed compared with the previous stage.
7. Run metadata validation first.
8. Build individual components when possible.
9. Build the complete image.
10. Inspect deploy artifacts.
11. Flash the image.
12. Validate the Raspberry Pi 5 boot.
13. Collect evidence.
14. Compare the stage with the next stage.

The most important question at each stage is:

> What manual integration step has now been converted into version-controlled Yocto metadata?

---

# 21. Key Takeaways

- Yocto describes an embedded Linux product through metadata rather than manual installation steps.
- The build host and target device are separate environments.
- `meta-raspberrypi` provides the Raspberry Pi BSP integration.
- A custom layer provides a clean location for product-specific metadata.
- Applications, services, drivers, Device Tree overlays, validation tools, and image policy can all be represented as BitBake recipes.
- Out-of-tree kernel modules are built against the kernel selected by the Yocto image.
- Git-sourced recipes allow driver source and integration metadata to evolve independently.
- Fixed `SRCREV` values improve source reproducibility.
- Device Tree overlays can be packaged and installed into the Raspberry Pi boot partition during image construction.
- A custom packagegroup and image recipe provide a version-controlled product definition.
- Successful compilation does not guarantee successful runtime operation; boot validation is a separate engineering requirement.
- GitHub Actions can validate Yocto metadata and build complete images.
- kas replaces procedural workspace setup with declarative, version-controlled configuration.
- A kas lockfile helps pin the source graph used to reconstruct the product.
- The complete repository demonstrates a path from Linux driver source code to a reproducible, validated Raspberry Pi 5 product image.

---

# 22. Licensing

This repository contains components with different licensing requirements.

The original Yocto integration material, scripts, application examples, image recipes, packagegroups, validation tools, and custom layer metadata can be distributed under the **MIT License**.

Linux kernel module examples and driver-derived files should retain their original **GPL-2.0-only** licensing where applicable.

For example:

```text
Yocto metadata / scripts / application code
    -> MIT

Linux kernel driver source
    -> GPL-2.0-only
```

Do not remove or replace the license declarations already present in individual recipes or source files.

See the individual recipe `LICENSE` fields and source SPDX identifiers for component-specific licensing.
