# kas Configuration Model

## 1. Purpose

This document explains how Stage 10 represents the Yocto source graph, layer
graph, platform configuration, product target, CI settings, and source lock as
modular kas YAML files.

---

## 2. Configuration Layers

```text
kas/profiles/full-image.yml
        |
        +-- includes kas/kas.yml
        |       |
        |       +-- includes rpi5.yml
        |       +-- includes product.yml
        |       +-- declares repositories
        |       '-- declares layers
        |
        '-- includes ci.yml
```

The files are merged in include order. Later entries can override earlier
entries.

---

## 3. Repository Root Rule

String includes are written relative to the repository root:

```yaml
header:
  version: 19
  includes:
    - 10_ci_kas_configuration/kas/conf/rpi5.yml
    - 10_ci_kas_configuration/kas/conf/product.yml
```

This Project is designed to live at:

```text
yocto-rpi5-driver-demo/
└── 10_ci_kas_configuration/
```

Therefore the `10_ci_kas_configuration/` prefix is intentional.

---

## 4. Main Project File

`kas/kas.yml` declares three repositories:

```text
poky
    External repository
    Provides BitBake, OpenEmbedded Core, Poky distro, and reference BSP layer

meta-raspberrypi
    External repository
    Provides Raspberry Pi machine and BSP metadata

zale-rpi5-project
    Current Git repository
    Exposes 10_ci_kas_configuration/meta-zale-rpi5
```

Conceptually:

```text
Repository graph
        |
        v
Layer graph
        |
        +-- poky/meta
        +-- poky/meta-poky
        +-- poky/meta-yocto-bsp
        +-- meta-raspberrypi
        '-- meta-zale-rpi5
```

---

## 5. Platform Configuration

`kas/conf/rpi5.yml` defines:

```text
MACHINE = raspberrypi5
DISTRO = poky
INIT_MANAGER = systemd
RPI_EXTRA_CONFIG += dtoverlay=rpi-button
```

kas writes the machine and distro selections into the generated BitBake
configuration. The `local_conf_header` block adds project-specific values.

---

## 6. Product Configuration

`kas/conf/product.yml` defines:

```text
Target:
    zale-rpi5-image

Expected artifacts:
    Compressed WIC image
    WIC block map
    Image manifest
    Button Device Tree overlay
```

The artifact declarations document the expected deploy outputs and can also be
used by kas provenance or artifact-aware operations.

---

## 7. CI Configuration

`kas/conf/ci.yml` forwards two environment variables into BitBake:

```text
YOCTO_DOWNLOADS_DIR
YOCTO_SSTATE_DIR
```

The generated `local.conf` then maps them to:

```bitbake
DL_DIR = "${YOCTO_DOWNLOADS_DIR}"
SSTATE_DIR = "${YOCTO_SSTATE_DIR}"
```

The same file also applies conservative CI parallelism and disk monitoring.

---

## 8. Profiles

### Metadata Profile

```text
Includes base project + CI configuration
Target: zale-rpi5-image
Operation: checkout, dump, and metadata parsing
```

### Components Profile

```text
Targets:
    rpi-button-input
    rpi-button-overlay
    rpi-button-test
    zale-boot-validation
    packagegroup-zale-rpi5
```

### Full-Image Profile

```text
Target:
    zale-rpi5-image

Artifacts:
    WIC, block map, manifest, overlay
```

---

## 9. Lockfile

The main project file expresses update intent:

```text
Poky tag:
    yocto-5.0.18

Raspberry Pi BSP branch:
    scarthgap
```

The adjacent lockfile expresses the exact build input:

```text
kas/kas.yml
kas/kas.lock.yml
```

```text
Readable tag or branch
        +
Exact commit override
        |
        v
Reproducible checkout
```

A lockfile update is a source change and must be reviewed, built, and tested.

---

## 10. Generated BitBake Files

kas generates normal BitBake configuration files:

```text
KAS_BUILD_DIR/conf/
├── bblayers.conf
└── local.conf
```

kas does not replace OpenEmbedded or BitBake. It reproducibly prepares their
inputs and invokes them.
