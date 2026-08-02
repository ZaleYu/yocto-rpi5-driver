# Custom Layer and Hello Application Flow

## 1. Purpose

This document explains how a local C source file becomes a package and then becomes part of a Raspberry Pi 5 root filesystem.

The project introduces two new Yocto concepts:

```text
Custom layer
    Organizes project-owned metadata

Recipe
    Describes how one software component is built and packaged
```

---

## 2. Custom Layer Structure

```text
meta-zale-rpi5/
├── COPYING.MIT
├── conf/
│   └── layer.conf
└── recipes-example/
    └── zale-hello/
        ├── zale-hello_1.0.bb
        └── files/
            └── zale-hello.c
```

The layer is stored inside the Git learning project because it is project-owned source and metadata.

Poky and `meta-raspberrypi` remain external repositories.

---

## 3. How BitBake Finds the Recipe

```text
bblayers.conf
    |
    | includes meta-zale-rpi5
    v
conf/layer.conf
    |
    | BBFILES recipe patterns
    v
recipes-example/zale-hello/zale-hello_1.0.bb
```

Important `layer.conf` variables:

```text
BBPATH
    Adds the layer to BitBake's metadata search path

BBFILES
    Defines recipe and bbappend filename patterns

BBFILE_COLLECTIONS
    Gives the layer collection a unique internal name

BBFILE_PATTERN
    Associates matching files with that collection

BBFILE_PRIORITY
    Defines recipe priority when multiple layers provide alternatives

LAYERDEPENDS
    Declares required layer collections

LAYERSERIES_COMPAT
    Declares compatible Yocto release series
```

For this project:

```bitbake
LAYERSERIES_COMPAT_zale-rpi5 = "scarthgap"
```

---

## 4. Recipe Naming

```text
zale-hello_1.0.bb
│          │
│          └── Recipe version
└── Recipe name
```

BitBake identifies:

```text
PN = "zale-hello"
PV = "1.0"
```

The default output package is also named:

```text
zale-hello
```

---

## 5. Source Fetch Flow

The recipe contains:

```bitbake
SRC_URI = "file://zale-hello.c"
```

BitBake searches the recipe's file search path and finds:

```text
recipes-example/zale-hello/files/zale-hello.c
```

Conceptually:

```text
Git repository
└── files/zale-hello.c
          |
          | do_fetch / do_unpack
          v
Recipe work directory
└── zale-hello.c
```

No external source repository is needed for this first application recipe.

---

## 6. Compile Flow

The recipe uses:

```bitbake
do_compile() {
    ${CC} ${CFLAGS} ${LDFLAGS} \
        "${S}/zale-hello.c" \
        -o "${B}/zale-hello"
}
```

Important variables:

```text
${CC}
    Yocto-selected cross compiler for the target

${CFLAGS}
    Target compilation flags

${LDFLAGS}
    Target linker flags

${S}
    Source directory

${B}
    Build directory
```

The compiler runs on the x86-64 Ubuntu build host but produces an ARM64 executable for Raspberry Pi 5.

```text
Ubuntu x86-64 host
        |
        | cross compiler
        v
ARM64 zale-hello executable
```

---

## 7. Install and Package Flow

The recipe uses:

```bitbake
do_install() {
    install -d "${D}${bindir}"
    install -m 0755 \
        "${B}/zale-hello" \
        "${D}${bindir}/zale-hello"
}
```

Important variables:

```text
${D}
    Temporary package destination root

${bindir}
    Target /usr/bin directory
```

The build host does not receive:

```text
/usr/bin/zale-hello
```

Instead, BitBake stages:

```text
${D}/usr/bin/zale-hello
```

and packages it as:

```text
zale-hello package
└── /usr/bin/zale-hello
```

---

## 8. Recipe Build Versus Image Build

### Recipe Build

```bash
bitbake zale-hello
```

Flow:

```text
Recipe
    |
    v
Compile
    |
    v
Install staging
    |
    v
Package
```

This proves the software component can be built and packaged.

### Image Build

```bash
bitbake core-image-base
```

With:

```bitbake
IMAGE_INSTALL:append = " zale-hello"
```

Flow:

```text
zale-hello package
        |
        v
Image package resolver
        |
        v
Root filesystem
        |
        v
/usr/bin/zale-hello
        |
        v
WIC image
```

This proves the package is integrated into the deployable target image.

---

## 9. Validation Flow

```text
validate-layer.sh
    |
    +-- custom layer visible
    +-- recipe visible
    '-- metadata parses

build-application.sh
    |
    '-- recipe builds and packages

build-image.sh
    |
    +-- image builds
    +-- manifest contains zale-hello
    '-- rootfs contains /usr/bin/zale-hello

Raspberry Pi 5
    |
    +-- zale-hello runs
    +-- --version reports 1.0
    '-- --check reports aarch64 and PASS
```

---

## 10. Why `local.conf` Is Used Here

This project uses:

```bitbake
IMAGE_INSTALL:append = " zale-hello"
```

inside the Build Directory configuration because the learning goal is to demonstrate the shortest path from package to image.

This method is appropriate for:

- Initial experiments
- Local development
- Quick package-integration tests

It is not the final product structure.

A later project introduces:

```text
Custom image recipe
        +
Packagegroup
```

so the product's package list is stored as version-controlled layer metadata rather than only in a local Build Directory configuration.

---

## 11. Key Concept

```text
Source file
    is not yet a package

Recipe build
    produces a package

Image configuration
    selects the package

Image build
    installs the package into the root filesystem

Target validation
    proves the final executable works
```
