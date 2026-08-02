# Yocto Build Host Environment

This project prepares and validates the Linux build host used by the later
Raspberry Pi 5 Yocto learning projects.

It does not build a Yocto image yet.

The purpose of this project is to establish a known and repeatable host
environment before downloading Poky, adding BSP layers, writing recipes, or
building a Raspberry Pi image.

![workflow](docs/workflow.png)

---

## 1. Learning Goals

This project demonstrates:

- The difference between a build host and a target device
- The Linux host requirements for a Yocto build
- Installation of required Ubuntu build packages
- Host tool and version validation
- RAM and disk-space validation
- Locale validation
- Filesystem suitability checks
- Generation of a reusable host environment report

---

## 2. Build Host and Target

```text
Build Host
Ubuntu Linux VM
x86-64
        |
        | Cross compilation
        v
Target Device
Raspberry Pi 5
ARM64
