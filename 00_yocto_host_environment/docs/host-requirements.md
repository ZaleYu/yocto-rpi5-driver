# Yocto Build Host Requirements

## 1. Purpose

The Yocto Project builds a complete Embedded Linux distribution from source.

A build can include:

- Cross-compilation toolchain
- Bootloader
- Linux kernel
- Kernel modules
- Device Trees
- System libraries
- User-space applications
- Package repository
- Root filesystem
- Bootable disk image

Because the build generates an entire Linux software stack, it requires more
CPU time, memory, and disk space than compiling a single application or
out-of-tree kernel module.

---

## 2. Build Host Versus Target

The build host and target are different systems.

```text
Ubuntu Build Host
x86-64
    |
    | BitBake and OpenEmbedded
    | Cross compiler
    v
ARM64 output packages and image
    |
    v
Raspberry Pi 5 Target