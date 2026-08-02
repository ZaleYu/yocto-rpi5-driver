# Git-Sourced Kernel Module Flow

## 1. Local Source Versus Git Source

Stage 4:

```text
Yocto layer files/
    ├── Driver C source
    └── Makefile
```

Stage 5:

```text
Yocto layer
    ├── Recipe
    ├── Integration patch
    └── Test application

External Git repository
    └── Driver source and upstream Makefile
```

The functional Driver remains the same. Only source acquisition and
integration ownership change.

---

## 2. Git Fetcher Variables

```bitbake
SRC_URI = "git://github.com/ZaleYu/rpi-linux-device-driver.git;protocol=https;branch=main"
SRCREV = "f86f95d2aa062fc99313bbafa13b95e8312dc1f9"
S = "${WORKDIR}/git/simple_misc_rw"
```

### `protocol=https`

Uses HTTPS as the Git transport while retaining BitBake's `git://` fetcher
syntax.

### `branch=main`

Tells BitBake which branch should contain the selected revision. It does not
make the branch tip reproducible.

### `SRCREV`

Selects the exact commit.

### `${S}`

Selects the `simple_misc_rw` subdirectory from a repository containing many
independent Driver projects.

---

## 3. Fetch Pipeline

```text
do_fetch
    |
    v
DL_DIR/git2 bare mirror
    |
    v
do_unpack
    |
    v
${WORKDIR}/git repository checkout
    |
    v
S = ${WORKDIR}/git/simple_misc_rw
    |
    v
do_patch
    |
    v
Yocto-compatible Makefile
```

The shared `DL_DIR` mirror avoids downloading the full repository for every
independent Build Directory.

---

## 4. Why the Patch Belongs in the Yocto Layer

The original Makefile is appropriate for native development because it uses
the currently running kernel:

```makefile
/lib/modules/$(uname -r)/build
```

Yocto must build against its selected target kernel. The layer therefore owns
a narrowly scoped integration patch that:

```text
KDIR
    -> KERNEL_SRC

PWD
    -> MODULE_DIR

add
    -> modules_install target
```

The Driver source remains unchanged and can continue to evolve independently
in its Driver repository.

---

## 5. Reproducibility

```text
Yocto integration commit
        +
Fixed Driver SRCREV
        +
Fixed Poky revision
        +
Fixed BSP revision
        |
        v
Reconstructable source graph
```

Using only `branch=main` would permit the fetched source to change without any
change in the Yocto repository.

---

## 6. Final Build Flow

```text
Pinned Driver commit
        |
        v
Fetch + unpack + patch
        |
        v
inherit module
        |
        v
Target kernel build
        |
        v
kernel-module-simple-misc-rw-drv
        |
        +-- autoload configuration
        +-- simple-misc-rw-test dependency
        |
        v
core-image-base
        |
        v
Raspberry Pi 5 runtime validation
```
